% [Alien pure view (erlang) | 68 fns, 0 structs | 2 effectful]
-module(alien_mod).
-export([xav_run_a64_selftest/4]).

%% Build a 5-element AArch64 MIR dump fixture (no jump-table metadata).
% local
% -spec xav_a64_dump(string(), list()) -> list().
xav_a64_dump(Fname, Insts) ->
    ['xa-air-a64-mir-dump', "a64-test", nil, nil, [[Fname, 0, 32, true, Insts]]].

%% Build a two-function AArch64 MIR dump fixture (a verified sibling entry `xfn_w6sib` for tail-guard / closure targets).
% local
% -spec xav_a64_dump2(string(), list()) -> list().
xav_a64_dump2(Fname, Insts) ->
    [
        'xa-air-a64-mir-dump',
        "a64-test",
        nil,
        nil,
        [[Fname, 0, 32, true, Insts], ["xfn_w6sib", 0, 32, true, [[lbl, "xfn_w6sib"], [ret]]]]
    ].

%% Build a 6-element AArch64 MIR dump fixture with explicit ordered jump-table metadata.
% local
% -spec xav_a64_jtbl_dump(string(), list(), list()) -> list().
xav_a64_jtbl_dump(Fname, Insts, Jtbls) ->
    ['xa-air-a64-mir-dump', "a64-test", nil, nil, [[Fname, 0, 32, true, Insts, Jtbls]]].

%% Drive the shared ACR policy through the AArch64 verifier's direct call path.
% local
% -spec xav_a64_acr_call(string()) -> list().
xav_a64_acr_call(Tgt) ->
    xav_a64_dump(
        "xfn_a64_acr_policy",
        ([[lbl, "xfn_a64_acr_policy"], ['stp-pre', 29, 30, 31, -2], ['mov-rr', 29, 31]] ++ al_cons([bl, Tgt], [['mov-rr', 31, 29], ['ldp-post', 29, 30, 31, 2], [ret]]))
    ).

%% Check AArch64 label admission only. The shared policy test asserts the arity table separately.
% local
% -spec xav_a64_acr_pos(list({string(), integer()}), list()) -> list().
xav_a64_acr_pos(Specs, Acc) ->
    case (Specs =:= nil orelse Specs =:= []) of
        true -> Acc;
        false ->
            Tgt = al_car(al_car(Specs)),
            xav_a64_acr_pos(
                al_cdr(Specs),
                al_cons([("a64-acr-public-" ++ Tgt), nil, xav_a64_acr_call(Tgt)], Acc)
            )
    end.

%% Check that AArch64 cannot call the same internal labels rejected on x86-64.
% local
% -spec xav_a64_acr_neg(list(string()), list()) -> list().
xav_a64_acr_neg(Targets, Acc) ->
    case (Targets =:= nil orelse Targets =:= []) of
        true -> Acc;
        false ->
            Tgt = al_car(Targets),
            xav_a64_acr_neg(
                al_cdr(Targets),
                al_cons([
                    ("a64-acr-internal-" ++ Tgt),
                    nil,
                    xav_a64_acr_call(Tgt),
                    ("non-user-callable runtime routine: " ++ Tgt)
                ], Acc)
            )
    end.

%% Positive AArch64 MIR fixtures `(name strict-also-p dump)`.
% local
% -spec xav_a64_pos_cases() -> list().
xav_a64_pos_cases() ->
    [
        [
            "a64-pos-frameless-leaf",
            true,
            xav_a64_dump("xfn_a64p1", [[lbl, "xfn_a64p1"], ['add-i', 0, 0, 8], ['dmb-ish'], [ret]])
        ],
        [
            "a64-pos-framed-cs-call",
            true,
            xav_a64_dump(
                "xfn_a64p2",
                [
                    [lbl, "xfn_a64p2"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    ['stp-off', 20, 19, 29, -3],
                    ['mov-rr', 19, 0],
                    ['mov-rr', 20, 1],
                    [bl, "rt_b_cons"],
                    ['ldp-off', 20, 19, 29, -3],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            )
        ],
        [
            "a64-pos-jtbl-cmp-cs",
            true,
            xav_a64_jtbl_dump(
                "xfn_a64p3",
                [
                    [lbl, "xfn_a64p3"],
                    ['cmp-i', 0, 2],
                    [bcond, "cs", "xjtd_p3"],
                    ['adr-lbl', 16, "xjtbl_p3"],
                    ['ldr-rx', 16, 16, 0, 1],
                    [br, 16],
                    [lbl, "xjta_p3"],
                    [movz, 0, 7, 0],
                    [ret],
                    [lbl, "xjtd_p3"],
                    [movz, 0, 15, 0],
                    [ret]
                ],
                [["xjtbl_p3", "xjta_p3", "xjtd_p3"]]
            )
        ],
        [
            "a64-pos-jtbl-and-bm",
            true,
            xav_a64_jtbl_dump(
                "xfn_a64p4",
                [
                    [lbl, "xfn_a64p4"],
                    ['and-bm', 1, 0, 0, 1],
                    ['adr-lbl', 16, "xjtbl_p4"],
                    ['ldr-rx', 16, 16, 1, 1],
                    [br, 16],
                    [lbl, "xjta_p4"],
                    [movz, 0, 7, 0],
                    [ret],
                    [lbl, "xjtd_p4"],
                    [movz, 0, 15, 0],
                    [ret]
                ],
                [["xjtbl_p4", "xjta_p4", "xjtd_p4", "xjtd_p4", "xjtd_p4"]]
            )
        ],
        [
            "a64-pos-heap-bump-alloc",
            true,
            xav_a64_dump(
                "xfn_a64p5",
                [
                    [lbl, "xfn_a64p5"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 16],
                    ['add-i', 16, 27, 24],
                    ['cmp-r', 16, 26],
                    [bcond, "hi", ".Lslow"],
                    ['mov-rr', 0, 27],
                    ['mov-rr', 27, 16],
                    [b, ".Ldone"],
                    [lbl, ".Lslow"],
                    [movz, 0, 24, 0],
                    [bl, "rt_alloc"],
                    [lbl, ".Ldone"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            )
        ],
        [
            "a64-pos-verified-clo-blr",
            true,
            xav_a64_dump(
                "xfn_a64p6",
                [
                    [lbl, "xfn_a64p6"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 16],
                    ['and-bm', 17, 0, 0, 2],
                    ['cmp-i', 17, 4],
                    [bcond, "ne", ".Lslow"],
                    ['mov-rr', 9, 0],
                    ['ldur-x', 16, 9, 4],
                    [blr, 16],
                    [b, ".Ldone"],
                    [lbl, ".Lslow"],
                    [movz, 0, 7, 0],
                    [lbl, ".Ldone"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            )
        ],
        [
            "a64-pos-strict-pure-clo",
            true,
            xav_a64_dump("xfn_a64p7", [[lbl, "xfn_a64p7"], ['adr-lbl-add', 0, "rt_clo_car", 4], [ret]])
        ],
        [
            "a64-pos-tierA-ffi",
            nil,
            xav_a64_dump(
                "xfn_a64p8",
                [
                    [lbl, "xfn_a64p8"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    [bl, "rt_ffi_read_u8"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            )
        ],
        [
            "a64-pos-strict-u64-helpers",
            true,
            xav_a64_dump(
                "xfn_a64p9",
                [
                    [lbl, "xfn_a64p9"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    [bl, "rt_w1d_val_to_low_u64"],
                    [bl, "rt_w1d_u64_to_val"],
                    ['adr-lbl-add', 0, "rt_clo_u64_add", 4],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            )
        ]
    ].

%% Negative AArch64 MIR fixtures group 1: privileged/system ops, standalone brk, x18, and unvalidated br/blr.
% local
% -spec xav_a64_neg_priv_cases() -> list().
xav_a64_neg_priv_cases() ->
    [
        [
            "a64-neg-priv-svc",
            nil,
            xav_a64_dump("xfn_a64n1", [[lbl, "xfn_a64n1"], [movz, 8, 93, 0], [svc, 0], [ret]]),
            "forbidden privileged/system instruction: svc"
        ],
        [
            "a64-neg-priv-hvc",
            true,
            xav_a64_dump("xfn_a64n2", [[lbl, "xfn_a64n2"], [hvc, 0], [ret]]),
            "forbidden privileged/system instruction under --strict-unpriv: hvc"
        ],
        [
            "a64-neg-priv-smc",
            true,
            xav_a64_dump("xfn_a64n3", [[lbl, "xfn_a64n3"], [smc, 0], [ret]]),
            "forbidden privileged/system instruction under --strict-unpriv: smc"
        ],
        [
            "a64-neg-priv-msr-tpidr",
            nil,
            xav_a64_dump("xfn_a64n4", [[lbl, "xfn_a64n4"], ['msr-tpidr', 0], [ret]]),
            "forbidden privileged/system instruction: msr-tpidr"
        ],
        [
            "a64-neg-priv-mrs-tpidr",
            nil,
            xav_a64_dump("xfn_a64n5", [[lbl, "xfn_a64n5"], ['mrs-tpidr', 0], [ret]]),
            "forbidden privileged/system instruction: mrs-tpidr"
        ],
        [
            "a64-neg-priv-dc-cvau",
            nil,
            xav_a64_dump("xfn_a64n6", [[lbl, "xfn_a64n6"], ['dc-cvau', 0], [ret]]),
            "forbidden privileged/system instruction: dc-cvau"
        ],
        [
            "a64-neg-standalone-brk",
            nil,
            xav_a64_dump("xfn_a64n7", [[lbl, "xfn_a64n7"], [brk, 0], [ret]]),
            "forbidden standalone brk"
        ],
        [
            "a64-neg-write-x18",
            nil,
            xav_a64_dump("xfn_a64n8", [[lbl, "xfn_a64n8"], [movz, 18, 1, 0], [ret]]),
            "forbidden write to platform register x18"
        ],
        [
            "a64-neg-unvalidated-br",
            nil,
            xav_a64_dump("xfn_a64n9", [[lbl, "xfn_a64n9"], [br, 0]]),
            "unvalidated indirect branch br x0"
        ],
        [
            "a64-neg-unvalidated-blr",
            nil,
            xav_a64_dump(
                "xfn_a64n10",
                [
                    [lbl, "xfn_a64n10"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    [blr, 0],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "unvalidated indirect call blr x0"
        ],
        [
            "a64-neg-d4a-mrs-disallowed-sysreg",
            nil,
            xav_a64_dump("xfn_a64n11", [[lbl, "xfn_a64n11"], ['mrs-sysreg', 0, 16512], [ret]]),
            "disallowed mrs-sysreg encoding: 16512"
        ],
        [
            "a64-neg-d4a-msr-readonly-sysreg",
            nil,
            xav_a64_dump("xfn_a64n12", [[lbl, "xfn_a64n12"], ['msr-sysreg', 0, 22816], [ret]]),
            "disallowed msr-sysreg encoding: 22816"
        ],
        [
            "a64-neg-d4a-msr-from-x28",
            nil,
            xav_a64_dump("xfn_a64n13", [[lbl, "xfn_a64n13"], ['msr-sysreg', 28, 24345], [ret]]),
            "forbidden msr-sysreg from x28"
        ]
    ].

%% Negative AArch64 MIR fixtures group 2: stack alignment, frame pairing, below-SP writes, x29/x30 & callee-saved.
% local
% -spec xav_a64_neg_frame_cases() -> list().
xav_a64_neg_frame_cases() ->
    [
        [
            "a64-neg-unaligned-sp",
            nil,
            xav_a64_dump(
                "xfn_a64n11",
                [
                    [lbl, "xfn_a64n11"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 8],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "unaligned stack pointer sp"
        ],
        [
            "a64-neg-write-below-sp",
            nil,
            xav_a64_dump("xfn_a64n12", [[lbl, "xfn_a64n12"], ['stur-x', 0, 31, -8], [ret]]),
            "write below stack pointer sp"
        ],
        [
            "a64-neg-x29-clobber-saved-lr",
            nil,
            xav_a64_dump(
                "xfn_a64n13",
                [
                    [lbl, "xfn_a64n13"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 16],
                    ['stur-x', 0, 29, 8],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "overwrites saved x29/x30"
        ],
        [
            "a64-neg-x29-below-sp",
            nil,
            xav_a64_dump(
                "xfn_a64n14",
                [
                    [lbl, "xfn_a64n14"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 16],
                    ['stur-x', 0, 29, -32],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "write below stack pointer sp"
        ],
        [
            "a64-neg-corrupt-x29",
            nil,
            xav_a64_dump("xfn_a64n15", [[lbl, "xfn_a64n15"], [movz, 29, 0, 0], [ret]]),
            "corrupted frame pointer x29"
        ],
        [
            "a64-neg-corrupt-x30",
            nil,
            xav_a64_dump("xfn_a64n16", [[lbl, "xfn_a64n16"], [movz, 30, 0, 0], [ret]]),
            "corrupted link register x30"
        ],
        [
            "a64-neg-unbalanced-ret",
            nil,
            xav_a64_dump(
                "xfn_a64n17",
                [[lbl, "xfn_a64n17"], ['stp-pre', 29, 30, 31, -2], ['mov-rr', 29, 31], [ret]]
            ),
            "unbalanced x29/x30 frame"
        ],
        [
            "a64-neg-call-unsaved-x30",
            nil,
            xav_a64_dump("xfn_a64n18", [[lbl, "xfn_a64n18"], [bl, "rt_b_cons"], [ret]]),
            "clobbers unsaved link register x30"
        ],
        [
            "a64-neg-unrestored-x19",
            nil,
            xav_a64_dump(
                "xfn_a64n19",
                [
                    [lbl, "xfn_a64n19"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 16],
                    [movz, 19, 42, 0],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "unrestored callee-saved register"
        ]
    ].

%% Negative AArch64 MIR fixtures group 3: heap/TC integrity (x26/x27/x28), Tier A/B call policy, and branches/jtbls.
% local
% -spec xav_a64_neg_policy_cases() -> list().
xav_a64_neg_policy_cases() ->
    [
        [
            "a64-neg-clobber-x28",
            nil,
            xav_a64_dump("xfn_a64n20", [[lbl, "xfn_a64n20"], [movz, 28, 0, 0], [ret]]),
            "forbidden modification of TC register x28"
        ],
        [
            "a64-neg-private-tc-store",
            nil,
            xav_a64_dump("xfn_a64n21", [[lbl, "xfn_a64n21"], ['str-x', 0, 28, 504], [ret]]),
            "forbidden write to private TC slot [x28 + 504]"
        ],
        [
            "a64-neg-clobber-x26",
            nil,
            xav_a64_dump("xfn_a64n22", [[lbl, "xfn_a64n22"], [movz, 26, 0, 0], [ret]]),
            "forbidden modification of heap-limit register x26"
        ],
        [
            "a64-neg-corrupt-x27",
            nil,
            xav_a64_dump("xfn_a64n23", [[lbl, "xfn_a64n23"], [movz, 27, 0, 0], [ret]]),
            "corrupted heap pointer x27"
        ],
        [
            "a64-neg-unaligned-x27",
            nil,
            xav_a64_dump("xfn_a64n24", [[lbl, "xfn_a64n24"], ['add-i', 27, 27, 3], [ret]]),
            "unaligned or non-positive heap pointer bump on x27"
        ],
        [
            "a64-neg-unguarded-x27-mov",
            nil,
            xav_a64_dump("xfn_a64n25", [[lbl, "xfn_a64n25"], ['add-i', 16, 27, 24], ['mov-rr', 27, 16], [ret]]),
            "corrupted heap pointer x27"
        ],
        [
            "a64-neg-call-rt-pal",
            nil,
            xav_a64_dump(
                "xfn_a64n26",
                [
                    [lbl, "xfn_a64n26"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    [bl, "rt_pal_mprotect"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "non-user-callable runtime routine: rt_pal_mprotect"
        ],
        [
            "a64-neg-call-rt-gc-run",
            nil,
            xav_a64_dump(
                "xfn_a64n27",
                [
                    [lbl, "xfn_a64n27"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    [bl, "rt_gc_run"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "non-user-callable runtime routine: rt_gc_run"
        ],
        [
            "a64-neg-strict-write-file",
            true,
            xav_a64_dump(
                "xfn_a64n28",
                [
                    [lbl, "xfn_a64n28"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    [bl, "rt_b_write_file"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "forbidden effectful runtime routine under --strict-unpriv: rt_b_write_file"
        ],
        [
            "a64-neg-strict-ffi",
            true,
            xav_a64_dump(
                "xfn_a64n29",
                [
                    [lbl, "xfn_a64n29"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    [bl, "rt_ffi_read_u8"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "forbidden effectful runtime routine under --strict-unpriv: rt_ffi_read_u8"
        ],
        [
            "a64-neg-strict-clo-write",
            true,
            xav_a64_dump("xfn_a64n30", [[lbl, "xfn_a64n30"], ['adr-lbl-add', 0, "rt_clo_write_file", 4], [ret]]),
            "forbidden adr-lbl of effectful builtin closure under --strict-unpriv: rt_clo_write_file"
        ],
        [
            "a64-neg-strict-cross-unit",
            true,
            xav_a64_dump(
                "xfn_a64n31",
                [
                    [lbl, "xfn_a64n31"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    [bl, "xfn_external_unverified"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "forbidden cross-unit call/jump under --strict-unpriv: xfn_external_unverified"
        ],
        [
            "a64-neg-undef-local-br",
            nil,
            xav_a64_dump("xfn_a64n32", [[lbl, "xfn_a64n32"], [b, ".Lmissing_target"]]),
            "branch to undefined local label: .Lmissing_target"
        ],
        [
            "a64-neg-jtbl-oob",
            nil,
            xav_a64_jtbl_dump(
                "xfn_a64n33",
                [
                    [lbl, "xfn_a64n33"],
                    ['cmp-i', 0, 3],
                    [bcond, "cs", "xjtd_n33"],
                    ['adr-lbl', 16, "xjtbl_n33"],
                    ['ldr-rx', 16, 16, 0, 1],
                    [br, 16],
                    [lbl, "xjta_n33"],
                    [movz, 0, 7, 0],
                    [ret],
                    [lbl, "xjtd_n33"],
                    [movz, 0, 15, 0],
                    [ret]
                ],
                [["xjtbl_n33", "xjta_n33", "xjtd_n33"]]
            ),
            "exceeds table span 2"
        ],
        [
            "a64-neg-jtbl-signed-ge",
            nil,
            xav_a64_jtbl_dump(
                "xfn_a64n34",
                [
                    [lbl, "xfn_a64n34"],
                    ['cmp-i', 0, 2],
                    [bcond, "ge", "xjtd_n34"],
                    ['adr-lbl', 16, "xjtbl_n34"],
                    ['ldr-rx', 16, 16, 0, 1],
                    [br, 16],
                    [lbl, "xjta_n34"],
                    [movz, 0, 7, 0],
                    [ret],
                    [lbl, "xjtd_n34"],
                    [movz, 0, 15, 0],
                    [ret]
                ],
                [["xjtbl_n34", "xjta_n34", "xjtd_n34"]]
            ),
            "not proven in [0, 2)"
        ],
        [
            "a64-neg-jtbl-nometa",
            nil,
            xav_a64_dump(
                "xfn_a64n35",
                [
                    [lbl, "xfn_a64n35"],
                    [movz, 0, 0, 0],
                    ['adr-lbl', 16, "xjtbl_n35"],
                    ['ldr-rx', 16, 16, 0, 1],
                    [br, 16],
                    [lbl, "xjta_n35"],
                    [ret]
                ]
            ),
            "missing jump-table metadata for xjtbl_n35"
        ],
        [
            "a64-neg-fp-copy-clobber-lr",
            nil,
            xav_a64_dump(
                "xfn_a64n36",
                [
                    [lbl, "xfn_a64n36"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 16],
                    ['add-i', 17, 29, 8],
                    ['str-x', 0, 17, 0],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "overwrites saved x29/x30"
        ],
        [
            "a64-neg-fp-copy-below-sp",
            nil,
            xav_a64_dump(
                "xfn_a64n37",
                [
                    [lbl, "xfn_a64n37"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 16],
                    ['sub-i', 17, 29, 512],
                    ['str-x', 0, 17, 0],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "write below stack pointer sp"
        ],
        [
            "a64-neg-tc-copy-private-store",
            nil,
            xav_a64_dump(
                "xfn_a64n38",
                [[lbl, "xfn_a64n38"], ['add-i', 17, 28, 504], ['str-x', 0, 17, 0], [ret]]
            ),
            "forbidden write to private TC slot [x28 + 504]"
        ],
        [
            "a64-neg-adr-str-rt-global",
            nil,
            xav_a64_dump("xfn_a64n39", [[lbl, "xfn_a64n39"], ['adr-str-x', 0, 17, "rt_sa_main_tc"], [ret]]),
            "forbidden adr-str-x to non-global/counter label: rt_sa_main_tc"
        ]
    ].

%% Negative AArch64 MIR fixtures group 4: adversarial red-team hardening (C1-C4, H1-H3, M1-M4).
% local
% -spec xav_a64_neg_hardening_cases() -> list().
xav_a64_neg_hardening_cases() ->
    [
        [
            "a64-neg-c1-stp-pre-x28",
            nil,
            xav_a64_dump("xfn_a64c1a", [[lbl, "xfn_a64c1a"], ['stp-pre', 0, 1, 28, 8], [ret]]),
            "forbidden stp-pre writeback on non-sp base x28"
        ],
        [
            "a64-neg-c1-ldp-post-x28",
            nil,
            xav_a64_dump("xfn_a64c1b", [[lbl, "xfn_a64c1b"], ['ldp-post', 0, 1, 28, 2], [ret]]),
            "forbidden ldp-post writeback on non-sp base x28"
        ],
        [
            "a64-neg-c2-launder-orr-x28",
            nil,
            xav_a64_dump("xfn_a64c2a", [[lbl, "xfn_a64c2a"], ['orr-r', 0, 31, 28], ['str-x', 1, 0, 504], [ret]]),
            "store through unknown-offset frame/TC pointer x0"
        ],
        [
            "a64-neg-c2-launder-add-lsl-x28",
            nil,
            xav_a64_dump(
                "xfn_a64c2b",
                [[lbl, "xfn_a64c2b"], [movz, 1, 0, 0], ['add-r-lsl', 0, 28, 1, 0], ['str-x', 1, 0, 504], [ret]]
            ),
            "store through unknown-offset frame/TC pointer x0"
        ],
        [
            "a64-neg-c2-launder-csel-x29",
            nil,
            xav_a64_dump(
                "xfn_a64c2c",
                [
                    [lbl, "xfn_a64c2c"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    [csel, 0, 29, 1, "eq"],
                    ['str-x', 2, 0, 8],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "store through unknown-offset frame/TC pointer x0"
        ],
        [
            "a64-neg-c2-launder-fmov-x28",
            nil,
            xav_a64_dump(
                "xfn_a64c2d",
                [[lbl, "xfn_a64c2d"], ['fmov-dx', 0, 28], ['fmov-xd', 1, 0], ['str-x', 2, 1, 504], [ret]]
            ),
            "forbidden move of TC/frame/stack pointer into FP/SIMD"
        ],
        [
            "a64-neg-c2-escape-x28-mem",
            nil,
            xav_a64_dump("xfn_a64c2e", [[lbl, "xfn_a64c2e"], ['str-x', 28, 0, 0], [ret]]),
            "forbidden store escaping TC/frame/stack pointer to memory"
        ],
        [
            "a64-neg-c2-tc-base-reload",
            nil,
            xav_a64_dump("xfn_a64c2f", [[lbl, "xfn_a64c2f"], ['ldr-x', 0, 28, 0], ['str-x', 1, 0, 504], [ret]]),
            "store through unknown-offset frame/TC pointer x0"
        ],
        [
            "a64-neg-c3-unframed-sp-alias",
            nil,
            xav_a64_dump("xfn_a64c3", [[lbl, "xfn_a64c3"], ['mov-rr', 0, 31], ['stur-x', 1, 0, -16], [ret]]),
            "write below stack pointer sp"
        ],
        [
            "a64-neg-c4-onesided-ptr-merge",
            nil,
            xav_a64_dump(
                "xfn_a64c4",
                [
                    [lbl, "xfn_a64c4"],
                    [cbz, 1, ".Lc4_b"],
                    [movz, 0, 0, 0],
                    [b, ".Lc4_m"],
                    [lbl, ".Lc4_b"],
                    ['mov-rr', 0, 28],
                    [lbl, ".Lc4_m"],
                    ['str-x', 2, 0, 504],
                    [ret]
                ]
            ),
            "store through unknown-offset frame/TC pointer x0"
        ],
        [
            "a64-neg-h1-sp-clobber-saved-fp",
            nil,
            xav_a64_dump(
                "xfn_a64h1a",
                [
                    [lbl, "xfn_a64h1a"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['str-x', 0, 31, 0],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "overwrites saved x29/x30 or caller frame"
        ],
        [
            "a64-neg-h1-sp-clobber-cs-save",
            nil,
            xav_a64_dump(
                "xfn_a64h1b",
                [
                    [lbl, "xfn_a64h1b"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 16],
                    ['stur-x', 19, 29, -16],
                    [movz, 19, 99, 0],
                    ['str-x', 0, 31, 0],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "unrestored callee-saved register"
        ],
        [
            "a64-neg-h2-unk-x2-store",
            nil,
            xav_a64_dump("xfn_a64h2", [[lbl, "xfn_a64h2"], ['orr-r', 2, 31, 28], ['str-x', 0, 2, 0], [ret]]),
            "store through unknown-offset frame/TC pointer x2"
        ],
        [
            "a64-neg-h3-flag-sp-escape",
            nil,
            xav_a64_dump(
                "xfn_a64h3a",
                [
                    [lbl, "xfn_a64h3a"],
                    ['ldr-x', 9, 28, 208],
                    [cbz, 9, ".Lh3a"],
                    ['ldr-x', 29, 9, 8],
                    ['mov-rr', 31, 16],
                    [ret],
                    [lbl, ".Lh3a"],
                    [ret]
                ]
            ),
            "corrupted frame pointer x29"
        ],
        [
            "a64-neg-h3-fake-unwind-tail",
            nil,
            xav_a64_dump(
                "xfn_a64h3b",
                [
                    [lbl, "xfn_a64h3b"],
                    ['ldr-x', 29, 9, 8],
                    ['ldr-x', 16, 9, 16],
                    ['mov-rr', 31, 16],
                    ['ldr-x', 16, 9, 24],
                    [br, 16]
                ]
            ),
            "catch unwind tail without verified non-null catch-top in x9"
        ],
        [
            "a64-neg-m1-unchecked-x27-bump",
            nil,
            xav_a64_dump("xfn_a64m1", [[lbl, "xfn_a64m1"], ['add-i', 27, 27, 16], [ret]]),
            "unchecked heap pointer bump on x27 without x26 limit proof"
        ],
        [
            "a64-neg-m3-paciasp",
            nil,
            xav_a64_dump("xfn_a64m3a", [[lbl, "xfn_a64m3a"], [paciasp], [ret]]),
            "forbidden privileged/system instruction: paciasp"
        ],
        [
            "a64-neg-m3-autiasp",
            nil,
            xav_a64_dump("xfn_a64m3b", [[lbl, "xfn_a64m3b"], [autiasp], [ret]]),
            "forbidden privileged/system instruction: autiasp"
        ],
        [
            "a64-neg-m3-bti",
            nil,
            xav_a64_dump("xfn_a64m3c", [[lbl, "xfn_a64m3c"], [bti], [ret]]),
            "forbidden privileged/system instruction: bti"
        ],
        [
            "a64-neg-m3-retaa",
            nil,
            xav_a64_dump("xfn_a64m3d", [[lbl, "xfn_a64m3d"], [retaa]]),
            "forbidden privileged/system instruction: retaa"
        ],
        [
            "a64-neg-m3-braa",
            nil,
            xav_a64_dump("xfn_a64m3e", [[lbl, "xfn_a64m3e"], [braa, 0, 1]]),
            "forbidden privileged/system instruction: braa"
        ],
        [
            "a64-neg-m3-dc-zva",
            nil,
            xav_a64_dump("xfn_a64m3f", [[lbl, "xfn_a64m3f"], ['dc-zva', 0], [ret]]),
            "forbidden privileged/system instruction: dc-zva"
        ],
        [
            "a64-neg-m3-dc-civac",
            true,
            xav_a64_dump("xfn_a64m3g", [[lbl, "xfn_a64m3g"], ['dc-civac', 0], [ret]]),
            "forbidden privileged/system instruction under --strict-unpriv: dc-civac"
        ],
        [
            "a64-neg-m3-mrs-cntvct",
            nil,
            xav_a64_dump("xfn_a64m3h", [[lbl, "xfn_a64m3h"], ['mrs-cntvct', 0], [ret]]),
            "forbidden privileged/system instruction: mrs-cntvct"
        ],
        [
            "a64-neg-m3-sys",
            nil,
            xav_a64_dump("xfn_a64m3i", [[lbl, "xfn_a64m3i"], [sys, 0, 0, 0, 0], [ret]]),
            "forbidden privileged/system instruction: sys"
        ],
        [
            "a64-neg-m4-and-bm-sp",
            nil,
            xav_a64_dump("xfn_a64m4", [[lbl, "xfn_a64m4"], ['and-bm', 31, 0, 0, 3], [ret]]),
            "invalid logical bitmask operand (rd=31 writes sp)"
        ],
        [
            "a64-neg-tc-wide-stp-spill",
            nil,
            xav_a64_dump("xfn_a64tw", [[lbl, "xfn_a64tw"], ['stp-q-off', 0, 1, 28, 16], [ret]]),
            "forbidden write to private TC slot [x28 + 256]"
        ],
        [
            "a64-neg-clo-self-clobber-and",
            nil,
            xav_a64_dump(
                "xfn_a64csc",
                [
                    [lbl, "xfn_a64csc"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['and-bm', 0, 0, 0, 2],
                    ['cmp-i', 0, 4],
                    [bcond, "ne", ".Lbad"],
                    ['ldur-x', 16, 0, 4],
                    [blr, 16],
                    [lbl, ".Lbad"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "unvalidated indirect call blr x16"
        ]
    ].

%% Negative AArch64 MIR fixtures group 5: Round-2 adversarial fixes (A-1..A-3, B-H1, B-H2).
% local
% -spec xav_a64_neg_round2_cases() -> list().
xav_a64_neg_round2_cases() ->
    [
        [
            "a64-neg-a1-crec-merge-launder",
            nil,
            xav_a64_dump(
                "xfn_a64a1",
                [
                    [lbl, "xfn_a64a1"],
                    [cbz, 1, ".La1_b"],
                    [movz, 17, 8704, 0],
                    ['add-r', 2, 28, 17],
                    [b, ".La1_m"],
                    [lbl, ".La1_b"],
                    [movz, 2, 0, 0],
                    [lbl, ".La1_m"],
                    ['str-x', 0, 2, 0],
                    [ret]
                ]
            ),
            "unverified catch record field store at [x28 + 8704]"
        ],
        [
            "a64-neg-a2-adr-str-escape-x28",
            nil,
            xav_a64_dump("xfn_a64a2", [[lbl, "xfn_a64a2"], ['adr-str-x', 28, 17, "xglb_leak"], [ret]]),
            "forbidden adr-str-x escaping TC/frame/stack pointer"
        ],
        [
            "a64-neg-a3-casal-clobber-x28",
            nil,
            xav_a64_dump("xfn_a64a3a", [[lbl, "xfn_a64a3a"], ['casal-x', 28, 0, 1], [ret]]),
            "forbidden modification of TC register x28"
        ],
        [
            "a64-neg-a3-casal-clobber-x19",
            nil,
            xav_a64_dump("xfn_a64a3c", [[lbl, "xfn_a64a3c"], ['casal-x', 19, 0, 1], [ret]]),
            "unrestored callee-saved register"
        ],
        [
            "a64-neg-a3-casal-escape-x28",
            nil,
            xav_a64_dump("xfn_a64a3b", [[lbl, "xfn_a64a3b"], ['casal-x', 0, 28, 1], [ret]]),
            "forbidden store escaping TC/frame/stack pointer to memory"
        ],
        [
            "a64-neg-bh1-stale-hp-pre",
            nil,
            xav_a64_dump(
                "xfn_a64bh1",
                [
                    [lbl, "xfn_a64bh1"],
                    ['add-i', 16, 27, 2048],
                    ['cmp-r', 16, 26],
                    [bcond, "hi", ".Lbh1_s"],
                    ['add-i', 27, 27, 2048],
                    ['cmp-r', 16, 26],
                    [bcond, "hi", ".Lbh1_s"],
                    ['add-i', 27, 27, 2048],
                    [ret],
                    [lbl, ".Lbh1_s"],
                    [ret]
                ]
            ),
            "unchecked heap pointer bump on x27 without x26 limit proof"
        ],
        [
            "a64-neg-bh2-clobber-saved-x9",
            nil,
            xav_a64_dump(
                "xfn_a64bh2",
                [
                    [lbl, "xfn_a64bh2"],
                    ['ldr-x', 9, 28, 208],
                    [cbz, 9, ".Lbh2_z"],
                    ['stp-pre', 9, 30, 31, -2],
                    ['str-x', 0, 31, 0],
                    ['ldp-post', 9, 30, 31, 2],
                    ['ldr-x', 29, 9, 8],
                    ['ldr-x', 16, 9, 16],
                    ['mov-rr', 31, 16],
                    ['ldr-x', 16, 9, 24],
                    [br, 16],
                    [lbl, ".Lbh2_z"],
                    [ret]
                ]
            ),
            "ldp-post reloads x29/x30 from an unverified stack slot"
        ]
    ].

%% Negative AArch64 MIR fixtures group 6 (B4 red-team, part 1): the B4-1 ldp-post x29/x30 reload and B4-3 catch
%% record head fixes, then LSE/exclusive/indexed stores, TC span edges, sp arithmetic and frame pairing shapes.
% local
% -spec xav_a64_neg_b4_cases_a() -> list().
xav_a64_neg_b4_cases_a() ->
    [
        [
            "a64-neg-b4-ldp-post-x30",
            nil,
            xav_a64_dump(
                "xfn_b4n1",
                [[lbl, "xfn_b4n1"], ['stp-pre', 0, 1, 31, -2], ['ldp-post', 1, 30, 31, 2], [ret]]
            ),
            "ldp-post reloads x29/x30 from an unverified stack slot"
        ],
        [
            "a64-neg-b4-ldp-post-x29",
            nil,
            xav_a64_dump(
                "xfn_b4n2",
                [[lbl, "xfn_b4n2"], ['stp-pre', 0, 1, 31, -2], ['ldp-post', 29, 2, 31, 2], [ret]]
            ),
            "ldp-post reloads x29/x30 from an unverified stack slot"
        ],
        [
            "a64-neg-b4-ldp-post-9-30-unverified",
            nil,
            xav_a64_dump(
                "xfn_b4n3",
                [[lbl, "xfn_b4n3"], ['stp-pre', 9, 0, 31, -2], ['ldp-post', 9, 30, 31, 2], [ret]]
            ),
            "ldp-post reloads x29/x30 from an unverified stack slot"
        ],
        [
            "a64-neg-b4-fps-unframed-clobber-lr",
            true,
            xav_a64_dump(
                "xfn_b4r1",
                [
                    [lbl, "xfn_b4r1"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['str-x', 0, 31, 8],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "store overwrites saved x29/x30 or caller frame"
        ],
        [
            "a64-neg-b4-forge-initial-frame-handler",
            true,
            xav_a64_dump(
                "xfn_b4r2",
                [
                    [lbl, "xfn_b4r2"],
                    ['add-i12', 1, 28, 2],
                    ['add-i', 1, 1, 512],
                    ['str-x', 0, 1, 24],
                    ['str-x', 1, 28, 208],
                    ['ldr-x', 9, 28, 208],
                    [cbz, 9, ".Lb4r2"],
                    ['ldr-x', 29, 9, 8],
                    ['ldr-x', 16, 9, 16],
                    ['mov-rr', 31, 16],
                    ['ldr-x', 16, 9, 24],
                    [br, 16],
                    [lbl, ".Lb4r2"],
                    [ret]
                ]
            ),
            "unverified catch record field store at [x28 + 8728]"
        ],
        [
            "a64-neg-b4-catch-top-integer",
            true,
            xav_a64_dump("xfn_b4r3", [[lbl, "xfn_b4r3"], [movz, 0, 4660, 0], ['str-x', 0, 28, 208], [ret]]),
            "catch top [x28 + 208] set to an unverified catch record"
        ],
        [
            "a64-neg-b4-catch-top-str-w-212",
            true,
            xav_a64_dump("xfn_b4r6", [[lbl, "xfn_b4r6"], [movz, 0, 4660, 0], ['str-w', 0, 28, 212], [ret]]),
            "forbidden write to private TC slot [x28 + 212]"
        ],
        [
            "a64-neg-b4-catch-top-str-b-209",
            true,
            xav_a64_dump("xfn_b4r7", [[lbl, "xfn_b4r7"], [movz, 0, 52, 0], ['str-b', 0, 28, 209], [ret]]),
            "forbidden write to private TC slot [x28 + 209]"
        ],
        [
            "a64-neg-b4-catch-top-stur-204",
            true,
            xav_a64_dump("xfn_b4r8", [[lbl, "xfn_b4r8"], [movz, 0, 52, 0], ['stur-x', 0, 28, 204], [ret]]),
            "forbidden write to private TC slot [x28 + 204]"
        ],
        [
            "a64-neg-b4-crec-handler-integer",
            true,
            xav_a64_dump(
                "xfn_b4r4",
                [
                    [lbl, "xfn_b4r4"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 16],
                    ['ldr-x', 9, 28, 208],
                    ['add-i', 10, 9, 32],
                    [movz, 12, 63392, 0],
                    ['add-r', 11, 28, 12],
                    ['cmp-r', 10, 11],
                    [bcond, "cs", ".Lb4r4"],
                    [movz, 0, 4660, 0],
                    ['str-x', 9, 10, 0],
                    ['str-x', 29, 10, 8],
                    ['mov-rr', 12, 31],
                    ['str-x', 12, 10, 16],
                    ['str-x', 0, 10, 24],
                    ['str-x', 10, 28, 208],
                    [lbl, ".Lb4r4"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "catch record field store outside the verified catch-enter sequence"
        ],
        [
            "a64-neg-b4-stp-head-wrong-field",
            true,
            xav_a64_dump(
                "xfn_b4r5",
                [
                    [lbl, "xfn_b4r5"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['ldr-x', 1, 28, 208],
                    ['add-i12', 2, 28, 2],
                    ['add-i', 2, 2, 528],
                    ['stp-off', 1, 29, 2, 0],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "unverified catch record field store at [x28 + 8720]"
        ],
        [
            "a64-neg-b4-crec-stp-head-plain",
            true,
            xav_a64_dump(
                "xfn_b4n4",
                [
                    [lbl, "xfn_b4n4"],
                    ['ldr-x', 1, 28, 208],
                    ['add-i', 2, 1, 32],
                    [movz, 12, 63392, 0],
                    ['add-r', 11, 28, 12],
                    ['cmp-r', 2, 11],
                    [bcond, "cs", ".Lf"],
                    [movz, 0, 5, 0],
                    ['stp-off', 0, 29, 2, 0],
                    [lbl, ".Lf"],
                    [ret]
                ]
            ),
            "forbidden store escaping TC/frame/stack pointer to memory"
        ],
        [
            "a64-neg-b4-crec-stp-head-not-fp",
            true,
            xav_a64_dump(
                "xfn_b4n5",
                [
                    [lbl, "xfn_b4n5"],
                    ['ldr-x', 1, 28, 208],
                    ['add-i', 2, 1, 32],
                    [movz, 12, 63392, 0],
                    ['add-r', 11, 28, 12],
                    ['cmp-r', 2, 11],
                    [bcond, "cs", ".Lf"],
                    ['stp-off', 1, 29, 2, 1],
                    [lbl, ".Lf"],
                    [ret]
                ]
            ),
            "forbidden store escaping TC/frame/stack pointer to memory"
        ],
        [
            "a64-neg-b4-stlxr-x28",
            nil,
            xav_a64_dump("xfn_b4n6", [[lbl, "xfn_b4n6"], ['stlxr-x', 1, 0, 28], [ret]]),
            "forbidden indexed/atomic store through frame/stack/TC base x28"
        ],
        [
            "a64-neg-b4-ldaddal-sp",
            nil,
            xav_a64_dump("xfn_b4n7", [[lbl, "xfn_b4n7"], ['ldaddal-x', 0, 1, 31], [ret]]),
            "forbidden indexed/atomic store through frame/stack/TC base x31"
        ],
        [
            "a64-neg-b4-swpal-x29",
            nil,
            xav_a64_dump(
                "xfn_b4n8",
                [
                    [lbl, "xfn_b4n8"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['swpal-x', 0, 1, 29],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "forbidden indexed/atomic store through frame/stack/TC base x29"
        ],
        [
            "a64-neg-b4-str-rx-sp",
            nil,
            xav_a64_dump("xfn_b4n9", [[lbl, "xfn_b4n9"], ['str-rx', 0, 31, 1, 0], [ret]]),
            "forbidden indexed/atomic store through frame/stack/TC base x31"
        ],
        [
            "a64-neg-b4-stur-neg-tc",
            nil,
            xav_a64_dump("xfn_b4n10", [[lbl, "xfn_b4n10"], ['stur-x', 0, 28, -8], [ret]]),
            "forbidden write to private TC slot [x28 + -8]"
        ],
        [
            "a64-neg-b4-tc-pair-span",
            nil,
            xav_a64_dump("xfn_b4n11", [[lbl, "xfn_b4n11"], ['stp-off', 0, 1, 28, 32], [ret]]),
            "forbidden write to private TC slot [x28 + 256]"
        ],
        [
            "a64-neg-b4-sp-add-ext-dyn",
            nil,
            xav_a64_dump("xfn_b4n12", [[lbl, "xfn_b4n12"], ['add-ext', 31, 31, 0], [ret]]),
            "unknown dynamic sp adjustment"
        ],
        [
            "a64-neg-b4-sp-mov-rr",
            nil,
            xav_a64_dump("xfn_b4n13", [[lbl, "xfn_b4n13"], ['mov-rr', 31, 0], [ret]]),
            "untracked modification of sp"
        ],
        [
            "a64-neg-b4-sp-from-gpr",
            nil,
            xav_a64_dump("xfn_b4n14", [[lbl, "xfn_b4n14"], ['add-i', 31, 0, 16], [ret]]),
            "sp set from non-sp base register"
        ],
        [
            "a64-neg-b4-sp-unaligned-sub12",
            nil,
            xav_a64_dump("xfn_b4n15", [[lbl, "xfn_b4n15"], ['sub-i', 31, 31, 24], [ret]]),
            "unaligned stack pointer sp (-24)"
        ],
        [
            "a64-neg-b4-sp-raise-unframed",
            nil,
            xav_a64_dump("xfn_b4n16", [[lbl, "xfn_b4n16"], ['add-i', 31, 31, 16], [ret]]),
            "stack pointer sp raised above frame base"
        ],
        [
            "a64-neg-b4-stp-pre-positive",
            nil,
            xav_a64_dump("xfn_b4n17", [[lbl, "xfn_b4n17"], ['stp-pre', 0, 1, 31, 2], [ret]]),
            "unbalanced or out-of-frame stp-pre on sp"
        ],
        [
            "a64-neg-b4-ldp-post-above-entry",
            nil,
            xav_a64_dump("xfn_b4n18", [[lbl, "xfn_b4n18"], ['ldp-post', 0, 1, 31, 2], [ret]]),
            "unbalanced ldp-post on sp"
        ],
        [
            "a64-neg-b4-x30-adr",
            nil,
            xav_a64_dump("xfn_b4n19", [[lbl, "xfn_b4n19"], ['adr-lbl', 30, ".Lx"], [lbl, ".Lx"], [ret]]),
            "corrupted link register x30"
        ],
        [
            "a64-neg-b4-x29-ldp-off",
            nil,
            xav_a64_dump(
                "xfn_b4n20",
                [
                    [lbl, "xfn_b4n20"],
                    ['stp-pre', 0, 1, 31, -2],
                    ['ldp-off', 29, 0, 31, 0],
                    ['ldp-post', 2, 3, 31, 2],
                    [ret]
                ]
            ),
            "corrupted frame pointer x29"
        ],
        [
            "a64-neg-b4-x25-ldp-post",
            nil,
            xav_a64_dump(
                "xfn_b4n21",
                [[lbl, "xfn_b4n21"], ['stp-pre', 0, 1, 31, -2], ['ldp-post', 25, 0, 31, 2], [ret]]
            ),
            "unrestored callee-saved register"
        ],
        [
            "a64-neg-b4-cs-wrong-slot",
            nil,
            xav_a64_dump(
                "xfn_b4n22",
                [
                    [lbl, "xfn_b4n22"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 16],
                    ['stur-x', 19, 29, -16],
                    ['stur-x', 0, 29, -8],
                    [movz, 19, 1, 0],
                    ['ldur-x', 19, 29, -8],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "unrestored callee-saved register"
        ],
        [
            "a64-neg-b4-blr-frameless",
            nil,
            xav_a64_dump(
                "xfn_b4n23",
                [
                    [lbl, "xfn_b4n23"],
                    ['and-bm', 17, 0, 0, 2],
                    ['cmp-i', 17, 4],
                    [bcond, "ne", ".Lx"],
                    ['mov-rr', 9, 0],
                    ['ldur-x', 16, 0, 4],
                    [blr, 16],
                    [lbl, ".Lx"],
                    [ret]
                ]
            ),
            "call clobbers unsaved link register x30"
        ],
        [
            "a64-neg-b4-x18-ldp-off",
            nil,
            xav_a64_dump(
                "xfn_b4n24",
                [
                    [lbl, "xfn_b4n24"],
                    ['stp-pre', 0, 1, 31, -2],
                    ['ldp-off', 18, 0, 31, 0],
                    ['ldp-post', 2, 3, 31, 2],
                    [ret]
                ]
            ),
            "forbidden write to platform register x18"
        ]
    ].

%% Negative AArch64 MIR fixtures group 7 (B4 red-team, part 2): reserved registers, provenance laundering into FP and
%% global stores, call/branch policy, operand shapes, and the B4-2 and-bm0 jump-table bound fix with table edges.
% local
% -spec xav_a64_neg_b4_cases_b() -> list().
xav_a64_neg_b4_cases_b() ->
    [
        [
            "a64-neg-b4-x28-ldaddal-rt",
            nil,
            xav_a64_dump("xfn_b4n25", [[lbl, "xfn_b4n25"], ['ldaddal-x', 0, 28, 1], [ret]]),
            "forbidden modification of TC register x28"
        ],
        [
            "a64-neg-b4-x26-csel",
            nil,
            xav_a64_dump("xfn_b4n26", [[lbl, "xfn_b4n26"], [csel, 26, 0, 1, "eq"], [ret]]),
            "forbidden modification of heap-limit register x26"
        ],
        [
            "a64-neg-b4-x27-bump-12",
            nil,
            xav_a64_dump("xfn_b4n27", [[lbl, "xfn_b4n27"], [movz, 1, 12, 0], ['add-r', 27, 27, 1], [ret]]),
            "unchecked heap pointer bump on x27 without x26 limit proof"
        ],
        [
            "a64-neg-b4-x27-ld-wrong-tc",
            nil,
            xav_a64_dump("xfn_b4n28", [[lbl, "xfn_b4n28"], ['ldr-x', 27, 28, 8], [ret]]),
            "corrupted heap pointer x27"
        ],
        [
            "a64-neg-b4-adr-str-code",
            nil,
            xav_a64_dump("xfn_b4n29", [[lbl, "xfn_b4n29"], ['adr-str-x', 0, 17, "xfn_b4n29"], [ret]]),
            "forbidden adr-str-x to non-global/counter label: xfn_b4n"
        ],
        [
            "a64-neg-b4-tc-add-r-unk",
            nil,
            xav_a64_dump("xfn_b4n30", [[lbl, "xfn_b4n30"], ['add-r', 0, 28, 1], ['str-x', 2, 0, 504], [ret]]),
            "store through unknown-offset frame/TC pointer x0"
        ],
        [
            "a64-neg-b4-fmov-sx-x28",
            nil,
            xav_a64_dump("xfn_b4n31", [[lbl, "xfn_b4n31"], ['fmov-sx', 0, 28], [ret]]),
            "forbidden move of TC/frame/stack pointer into FP/SIMD register"
        ],
        [
            "a64-neg-b4-scvtf-x29",
            nil,
            xav_a64_dump(
                "xfn_b4n32",
                [
                    [lbl, "xfn_b4n32"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['scvtf-dx', 0, 29],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "forbidden move of TC/frame/stack pointer into FP/SIMD register"
        ],
        [
            "a64-neg-b4-vdup-x28",
            nil,
            xav_a64_dump("xfn_b4n33", [[lbl, "xfn_b4n33"], ['v-dup-gpr', d2, 0, 28], [ret]]),
            "forbidden move of TC/frame/stack pointer into FP/SIMD register"
        ],
        [
            "a64-neg-b4-bl-data",
            nil,
            xav_a64_dump(
                "xfn_b4n34",
                [
                    [lbl, "xfn_b4n34"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    [bl, "xstr_1"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "forbidden transfer to data/closure label: xstr_1"
        ],
        [
            "a64-neg-b4-b-rt-gc",
            nil,
            xav_a64_dump("xfn_b4n35", [[lbl, "xfn_b4n35"], [b, "rt_gc_run"]]),
            "non-user-callable runtime routine: rt_gc_run"
        ],
        [
            "a64-neg-b4-tail-framed",
            nil,
            xav_a64_dump(
                "xfn_b4n36",
                [[lbl, "xfn_b4n36"], ['stp-pre', 29, 30, 31, -2], ['mov-rr', 29, 31], [b, "xfn:other"]]
            ),
            "tail branch to xfn:other with unbalanced x29/x30 frame still active"
        ],
        [
            "a64-neg-b4-nested-frame",
            nil,
            xav_a64_dump(
                "xfn_b4n37",
                [
                    [lbl, "xfn_b4n37"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['stp-pre', 29, 30, 31, -2],
                    [ret]
                ]
            ),
            "nested stp-pre x29/x30 while frame is active"
        ],
        [
            "a64-neg-b4-cond-fall-off",
            nil,
            xav_a64_dump("xfn_b4n38", [[lbl, "xfn_b4n38"], [cbz, 0, ".Lx"], [lbl, ".Lx"], [cbz, 1, ".Lx"]]),
            "conditional branch falls off end of function"
        ],
        [
            "a64-neg-b4-unknown-op",
            nil,
            xav_a64_dump("xfn_b4n39", [[lbl, "xfn_b4n39"], [frobnicate, 1, 2], [ret]]),
            "unknown or disallowed AArch64 opcode: frobnicate"
        ],
        [
            "a64-neg-b4-ldp-post-same-reg",
            nil,
            xav_a64_dump(
                "xfn_b4n40",
                [[lbl, "xfn_b4n40"], ['stp-pre', 0, 1, 31, -2], ['ldp-post', 0, 0, 31, 2], [ret]]
            ),
            "invalid ldp-post operand"
        ],
        [
            "a64-neg-b4-stlxr-status-alias",
            nil,
            xav_a64_dump("xfn_b4n41", [[lbl, "xfn_b4n41"], ['stlxr-x', 1, 1, 0], [ret]]),
            "invalid stlxr operand"
        ],
        [
            "a64-neg-b4-orr-bm0-sp",
            nil,
            xav_a64_dump("xfn_b4n42", [[lbl, "xfn_b4n42"], ['orr-bm0', 31, 0, 0, 3], [ret]]),
            "invalid logical bitmask operand (rd=31 writes sp)"
        ],
        [
            "a64-neg-b4-cbz-xzr",
            nil,
            xav_a64_dump("xfn_b4n43", [[lbl, "xfn_b4n43"], [cbz, 31, ".Lx"], [lbl, ".Lx"], [ret]]),
            "invalid cbz/cbnz operand"
        ],
        [
            "a64-neg-b4-no-entry-label",
            nil,
            xav_a64_dump("xfn_b4n44", [[lbl, "xfn_other"], [ret]]),
            "AArch64 function must start with (lbl"
        ],
        [
            "a64-neg-b4-add-ext-sp-unaligned",
            nil,
            xav_a64_dump("xfn_b4n45", [[lbl, "xfn_b4n45"], [movz, 1, 24, 0], ['sub-ext', 31, 31, 1], [ret]]),
            "unaligned or out-of-range sp ext adjustment"
        ],
        [
            "a64-neg-b4-stp-pre-out-of-frame",
            nil,
            xav_a64_dump(
                "xfn_b4n46",
                [
                    [lbl, "xfn_b4n46"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['stp-pre', 0, 1, 31, 0],
                    [ret]
                ]
            ),
            "unbalanced or out-of-frame stp-pre on sp"
        ],
        [
            "a64-neg-b4-tc-ffi-slot-strict",
            true,
            xav_a64_dump(
                "xfn_b4n47",
                [[lbl, "xfn_b4n47"], ['add-i12', 17, 28, 17], ['str-x', 0, 17, 384], [ret]]
            ),
            "forbidden write to private TC slot [x28 + 70016]"
        ],
        [
            "a64-neg-b4-x27-ld-ffi-strict",
            true,
            xav_a64_dump(
                "xfn_b4n48",
                [[lbl, "xfn_b4n48"], ['add-i12', 17, 28, 17], ['ldr-x', 27, 17, 384], [ret]]
            ),
            "corrupted heap pointer x27"
        ],
        [
            "a64-neg-b4-jtbl-and-bm0",
            nil,
            xav_a64_jtbl_dump(
                "xfn_b4j1",
                [
                    [lbl, "xfn_b4j1"],
                    ['and-bm0', 1, 0, 0, 1],
                    ['adr-lbl', 16, "xjtbl_b4j1"],
                    ['ldr-rx', 16, 16, 1, 1],
                    [br, 16],
                    [lbl, "xjta_b4j1"],
                    [movz, 0, 7, 0],
                    [ret],
                    [lbl, "xjtd_b4j1"],
                    [movz, 0, 15, 0],
                    [ret]
                ],
                [["xjtbl_b4j1", "xjta_b4j1", "xjtd_b4j1", "xjtd_b4j1", "xjtd_b4j1"]]
            ),
            "index x1 not proven in [0, 4)"
        ],
        [
            "a64-neg-b4-jtbl-hi-span",
            nil,
            xav_a64_jtbl_dump(
                "xfn_b4j2",
                [
                    [lbl, "xfn_b4j2"],
                    ['cmp-i', 0, 3],
                    [bcond, "hi", "xjtd_b4j2"],
                    ['adr-lbl', 16, "xjtbl_b4j2"],
                    ['ldr-rx', 16, 16, 0, 1],
                    [br, 16],
                    [lbl, "xjta_b4j2"],
                    [movz, 0, 7, 0],
                    [ret],
                    [lbl, "xjtd_b4j2"],
                    [movz, 0, 15, 0],
                    [ret]
                ],
                [["xjtbl_b4j2", "xjta_b4j2", "xjtd_b4j2", "xjtd_b4j2"]]
            ),
            "bound 4 exceeds table span 3"
        ],
        [
            "a64-neg-b4-jtbl-idx-is-base",
            nil,
            xav_a64_jtbl_dump(
                "xfn_b4j3",
                [
                    [lbl, "xfn_b4j3"],
                    ['and-bm', 16, 0, 0, 1],
                    ['adr-lbl', 16, "xjtbl_b4j3"],
                    ['ldr-rx', 16, 16, 16, 1],
                    [br, 16],
                    [lbl, "xjta_b4j3"],
                    [ret]
                ],
                [["xjtbl_b4j3", "xjta_b4j3", "xjta_b4j3", "xjta_b4j3", "xjta_b4j3"]]
            ),
            "unvalidated indirect branch br x16"
        ],
        [
            "a64-neg-b4-jtbl-unscaled",
            nil,
            xav_a64_jtbl_dump(
                "xfn_b4j4",
                [
                    [lbl, "xfn_b4j4"],
                    ['and-bm', 1, 0, 0, 1],
                    ['adr-lbl', 16, "xjtbl_b4j4"],
                    ['ldr-rx', 16, 16, 1, 0],
                    [br, 16],
                    [lbl, "xjta_b4j4"],
                    [ret]
                ],
                [["xjtbl_b4j4", "xjta_b4j4", "xjta_b4j4", "xjta_b4j4", "xjta_b4j4"]]
            ),
            "unvalidated indirect branch br x16"
        ],
        [
            "a64-neg-b4-jtbl-nonlocal-slot",
            nil,
            xav_a64_jtbl_dump(
                "xfn_b4j5",
                [
                    [lbl, "xfn_b4j5"],
                    ['and-bm', 1, 0, 0, 0],
                    ['adr-lbl', 16, "xjtbl_b4j5"],
                    ['ldr-rx', 16, 16, 1, 1],
                    [br, 16],
                    [lbl, "xjta_b4j5"],
                    [ret]
                ],
                [["xjtbl_b4j5", "xjta_b4j5", "xfn_other"]]
            ),
            "target xfn_other is not a local label"
        ],
        [
            "a64-neg-b4-jtbl-cbz-other-reg",
            nil,
            xav_a64_jtbl_dump(
                "xfn_b4j6",
                [
                    [lbl, "xfn_b4j6"],
                    [cbz, 1, ".Lb4j6"],
                    [ret],
                    [lbl, ".Lb4j6"],
                    ['adr-lbl', 16, "xjtbl_b4j6"],
                    ['ldr-rx', 16, 16, 0, 1],
                    [br, 16],
                    [lbl, "xjta_b4j6"],
                    [ret]
                ],
                [["xjtbl_b4j6", "xjta_b4j6"]]
            ),
            "index x0 not proven in [0, 1)"
        ]
    ].

%% B4 positive fixtures: the real h.catch.enter record head written as one {previous top, x29} pair (rejected as a
%% pointer escape before B4-3; it returns nil, as a TC address left in x0 is a refused result) and the verified
%% catch-top spill `stp-pre 9 30` / `ldp-post 9 30` around a call.
% local
% -spec xav_a64_b4_pos_cases() -> list().
xav_a64_b4_pos_cases() ->
    [
        [
            "a64-pos-b4-catch-enter-pair",
            true,
            xav_a64_dump(
                "xfn_b4p1",
                [
                    [lbl, "xfn_b4p1"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 16],
                    ['ldr-x', 1, 28, 208],
                    [cbz, 1, ".Lb4p1i"],
                    ['add-i', 2, 1, 32],
                    ['add-i12', 0, 28, 15],
                    ['add-i', 0, 0, 1952],
                    ['cmp-r', 2, 0],
                    [bcond, "cs", ".Lb4p1f"],
                    [b, ".Lb4p1g"],
                    [lbl, ".Lb4p1i"],
                    ['add-i12', 2, 28, 2],
                    ['add-i', 2, 2, 512],
                    [lbl, ".Lb4p1g"],
                    ['stp-off', 1, 29, 2, 0],
                    ['mov-rr', 0, 31],
                    ['str-x', 0, 2, 16],
                    ['adr-lbl', 0, ".Lb4p1h"],
                    ['str-x', 0, 2, 24],
                    ['str-x', 2, 28, 208],
                    ['ldr-x', 16, 28, 208],
                    ['ldr-x', 16, 16, 0],
                    ['str-x', 16, 28, 208],
                    [lbl, ".Lb4p1h"],
                    [lbl, ".Lb4p1f"],
                    [movz, 0, 7, 0],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            )
        ],
        [
            "a64-pos-b4-catch-top-spill",
            true,
            xav_a64_dump(
                "xfn_b4p2",
                [
                    [lbl, "xfn_b4p2"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['ldr-x', 9, 28, 208],
                    [cbz, 9, "rt_unwind_return"],
                    ['stp-pre', 9, 30, 31, -2],
                    [bl, "rt_b_cons"],
                    ['ldp-post', 9, 30, 31, 2],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            )
        ]
    ].

%% Build a framed function that runs `pre`, tag-4 guards x0, copies it into x9 and calls its code word with `blr`
%% (the W6 closure-provenance fixtures vary only how x0 is produced).
% local
% -spec xav_a64_w6_clo_call(string(), list()) -> list().
xav_a64_w6_clo_call(Fname, Pre) ->
    xav_a64_dump(
        Fname,
        ([[lbl, Fname], ['stp-pre', 29, 30, 31, -2], ['mov-rr', 29, 31], ['sub-i', 31, 31, 32]] ++ (Pre ++ [
            ['and-bm', 17, 0, 0, 2],
            ['cmp-i', 17, 4],
            [bcond, "ne", ".Lx"],
            ['ldur-x', 17, 0, 12],
            ['cmp-i', 17, 1],
            [bcond, "ne", ".Lx"],
            ['mov-rr', 9, 0],
            ['ldur-x', 16, 0, 4],
            [blr, 16],
            [lbl, ".Lx"],
            ['mov-rr', 31, 29],
            ['ldp-post', 29, 30, 31, 2],
            [ret]
        ]))
    ).

%% Build a frameless function that runs `pre`, then tail-calls rt_tail_guard (guard code 1 in x11).
% local
% -spec xav_a64_w6_tail_guard(string(), list()) -> list().
xav_a64_w6_tail_guard(Fname, Pre) ->
    xav_a64_dump2(Fname, ([[lbl, Fname]] ++ (Pre ++ [[movz, 11, 1, 0], [b, "rt_tail_guard"]]))).

%% Negative W6 fixtures (A7 closure provenance, part 1): forged values reaching the tag-4 guard through constants,
%% label addresses, ALU results, merges, FP moves, own stack slots, thread-context words and static data loads.
% local
% -spec xav_a64_neg_w6_a7_cases_a() -> list().
xav_a64_neg_w6_a7_cases_a() ->
    [
        [
            "a64-neg-w6-a7-data-label-blr",
            true,
            xav_a64_dump(
                "xfn_t",
                [
                    [lbl, "xfn_t"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['adr-lbl-add', 0, "xstr_7", 4],
                    ['and-bm', 17, 0, 0, 2],
                    ['cmp-i', 17, 4],
                    [bcond, "ne", ".Lx"],
                    ['ldur-x', 16, 0, 4],
                    [blr, 16],
                    [lbl, ".Lx"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "unvalidated indirect call blr x16"
        ],
        [
            "a64-neg-w6-a7-movz-movk-blr",
            true,
            xav_a64_w6_clo_call("xfn_w6a2", [[movz, 0, 4, 0], [movk, 0, 4096, 1]]),
            "unvalidated indirect call blr x16"
        ],
        [
            "a64-neg-w6-a7-data-label-br",
            true,
            xav_a64_dump(
                "xfn_w6a3",
                [
                    [lbl, "xfn_w6a3"],
                    ['adr-lbl-add', 0, "xstr_7", 4],
                    ['and-bm', 17, 0, 0, 2],
                    ['cmp-i', 17, 4],
                    [bcond, "ne", ".Lx"],
                    ['mov-rr', 9, 0],
                    ['ldur-x', 16, 0, 4],
                    [br, 16],
                    [lbl, ".Lx"],
                    [ret]
                ]
            ),
            "unvalidated indirect branch br x16"
        ],
        [
            "a64-neg-w6-a7-movz-movk-br",
            true,
            xav_a64_dump(
                "xfn_w6a4",
                [
                    [lbl, "xfn_w6a4"],
                    [movz, 0, 4, 0],
                    [movk, 0, 4096, 1],
                    ['and-bm', 17, 0, 0, 2],
                    ['cmp-i', 17, 4],
                    [bcond, "ne", ".Lx"],
                    ['mov-rr', 9, 0],
                    ['ldur-x', 16, 0, 4],
                    [br, 16],
                    [lbl, ".Lx"],
                    [ret]
                ]
            ),
            "unvalidated indirect branch br x16"
        ],
        [
            "a64-neg-w6-a7-alu-param",
            true,
            xav_a64_w6_clo_call("xfn_w6a5", [['add-i', 0, 0, 4]]),
            "unvalidated indirect call blr x16"
        ],
        [
            "a64-neg-w6-a7-local-label",
            nil,
            xav_a64_w6_clo_call("xfn_w6a6", [['adr-lbl-add', 0, ".Lx", 4]]),
            "unvalidated indirect call blr x16"
        ],
        [
            "a64-neg-w6-a7-fn-entry",
            true,
            xav_a64_w6_clo_call("xfn_w6a7", [['adr-lbl-add', 0, "xfn_w6a7", 4]]),
            "unvalidated indirect call blr x16"
        ],
        [
            "a64-neg-w6-a7-stack-launder",
            true,
            xav_a64_w6_clo_call(
                "xfn_w6a8",
                [[movz, 0, 4, 0], [movk, 0, 4096, 1], ['stur-x', 0, 29, -16], ['ldur-x', 0, 29, -16]]
            ),
            "unvalidated indirect call blr x16"
        ],
        [
            "a64-neg-w6-a7-stack-uninit",
            true,
            xav_a64_w6_clo_call("xfn_w6a9", [['ldur-x', 0, 29, -16]]),
            "read of unwritten stack bytes"
        ],
        [
            "a64-neg-w6-a7-stack-partial",
            true,
            xav_a64_w6_clo_call(
                "xfn_w6a10",
                [['stur-x', 0, 29, -16], ['stur-w', 1, 29, -12], ['ldur-x', 0, 29, -16]]
            ),
            "unvalidated indirect call blr x16"
        ],
        [
            "a64-neg-w6-a7-stack-released",
            true,
            xav_a64_w6_clo_call(
                "xfn_w6a11",
                [['stp-pre', 0, 1, 31, -2], ['ldp-post', 2, 3, 31, 2], ['ldur-x', 0, 31, -16]]
            ),
            "unvalidated indirect call blr x16"
        ],
        [
            "a64-neg-w6-a7-tc-extra-arg",
            true,
            xav_a64_w6_clo_call(
                "xfn_w6a12",
                [[movz, 1, 4, 0], [movk, 1, 4096, 1], ['str-x', 1, 28, 512], ['ldr-x', 0, 28, 512]]
            ),
            "unvalidated indirect call blr x16"
        ],
        [
            "a64-neg-w6-a7-tc-mv-root",
            true,
            xav_a64_w6_clo_call(
                "xfn_w6a13",
                [[movz, 1, 4, 0], [movk, 1, 4096, 1], ['str-x', 1, 28, 240], ['ldr-x', 0, 28, 240]]
            ),
            "unvalidated indirect call blr x16"
        ],
        [
            "a64-neg-w6-a7-tc-partial",
            true,
            xav_a64_w6_clo_call("xfn_w6a14", [['str-w', 1, 28, 512], ['ldr-x', 0, 28, 512]]),
            "unvalidated indirect call blr x16"
        ],
        [
            "a64-neg-w6-a7-merge",
            true,
            xav_a64_w6_clo_call(
                "xfn_w6a15",
                [[cbz, 1, ".La"], [movz, 0, 4, 0], [movk, 0, 4096, 1], [lbl, ".La"]]
            ),
            "unvalidated indirect call blr x16"
        ],
        [
            "a64-neg-w6-a7-csel",
            true,
            xav_a64_w6_clo_call("xfn_w6a16", [[movz, 2, 4, 0], [movk, 2, 4096, 1], [csel, 0, 0, 2, "eq"]]),
            "unvalidated indirect call blr x16"
        ],
        [
            "a64-neg-w6-a7-fmov-launder",
            true,
            xav_a64_w6_clo_call(
                "xfn_w6a17",
                [[movz, 1, 4, 0], [movk, 1, 4096, 1], ['fmov-dx', 0, 1], ['fmov-xd', 0, 0]]
            ),
            "unvalidated indirect call blr x16"
        ],
        [
            "a64-neg-w6-a7-static-str-load",
            true,
            xav_a64_w6_clo_call("xfn_w6a18", [['adr-lbl-add', 1, "xstr_7", 2], ['ldur-x', 0, 1, 6]]),
            "unvalidated indirect call blr x16"
        ],
        [
            "a64-neg-w6-a7-static-pool-load",
            true,
            xav_a64_w6_clo_call(
                "xfn_w6a19",
                [['adr-lbl', 1, "xba_dfk_1"], ['add-i', 1, 1, 0], ['ldr-x', 0, 1, 0]]
            ),
            "unvalidated indirect call blr x16"
        ],
        [
            "a64-neg-w6-a7-partial-load",
            true,
            xav_a64_w6_clo_call("xfn_w6a20", [['ldr-w', 0, 1, 0]]),
            "unvalidated indirect call blr x16"
        ],
        [
            "a64-neg-w6-a7-x27-launder",
            true,
            xav_a64_w6_clo_call(
                "xfn_w6a21",
                [[movz, 1, 4, 0], [movk, 1, 4096, 1], ['str-x', 1, 27, 0], ['ldr-x', 0, 27, 0]]
            ),
            "unvalidated indirect call blr x16"
        ],
        [
            "a64-neg-w6-a7-unk-ptr-load",
            true,
            xav_a64_w6_clo_call("xfn_w6a22", [['orr-r', 2, 31, 28], ['ldr-x', 0, 2, 512]]),
            "unvalidated indirect call blr x16"
        ],
        [
            "a64-neg-w6-a7-movz-tag4",
            true,
            xav_a64_w6_clo_call("xfn_w6a23", [[movz, 0, 4100, 0]]),
            "unvalidated indirect call blr x16"
        ]
    ].

%% Negative W6 fixtures (A7 closure provenance, part 2): the closure environment x9 and the runtime sinks that call a
%% register-supplied closure or code address (rt_call_clo*, rt_b_funcall / rt_b_apply argv[0], rt_tail_guard x10,
%% rt_alloc_clo code pointer).
% local
% -spec xav_a64_neg_w6_a7_cases_b() -> list().
xav_a64_neg_w6_a7_cases_b() ->
    [
        [
            "a64-neg-w6-a7-x9-env-blr",
            true,
            xav_a64_dump(
                "xfn_w6b1",
                [
                    [lbl, "xfn_w6b1"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['and-bm', 17, 0, 0, 2],
                    ['cmp-i', 17, 4],
                    [bcond, "ne", ".Lx"],
                    ['adr-lbl-add', 9, "xstr_7", 4],
                    ['ldur-x', 16, 0, 4],
                    [blr, 16],
                    [lbl, ".Lx"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "closure call blr x16 without a guarded closure environment in x9"
        ],
        [
            "a64-neg-w6-a7-x9-env-br",
            true,
            xav_a64_dump(
                "xfn_w6b2",
                [
                    [lbl, "xfn_w6b2"],
                    ['and-bm', 17, 0, 0, 2],
                    ['cmp-i', 17, 4],
                    [bcond, "ne", ".Lx"],
                    [movz, 9, 4, 0],
                    ['ldur-x', 16, 0, 4],
                    [br, 16],
                    [lbl, ".Lx"],
                    [ret]
                ]
            ),
            "closure tail br x16 without a guarded closure environment in x9"
        ],
        [
            "a64-neg-w6-a7-x9-env-clobbered",
            true,
            xav_a64_dump(
                "xfn_w6b3",
                [
                    [lbl, "xfn_w6b3"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['and-bm', 17, 0, 0, 2],
                    ['cmp-i', 17, 4],
                    [bcond, "ne", ".Lx"],
                    ['mov-rr', 9, 0],
                    ['add-i', 9, 9, 0],
                    ['ldur-x', 16, 0, 4],
                    [blr, 16],
                    [lbl, ".Lx"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "closure call blr x16 without a guarded closure environment in x9"
        ],
        [
            "a64-neg-w6-a7-call-clo-forged",
            true,
            xav_a64_dump(
                "xfn_w6b4",
                [
                    [lbl, "xfn_w6b4"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    [movz, 0, 4, 0],
                    [movk, 0, 4096, 1],
                    [movz, 1, 0, 0],
                    [bl, "rt_call_clo"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "closure dispatcher rt_call_clo called with an unverified closure value in x0"
        ],
        [
            "a64-neg-w6-a7-call-clo-data-label",
            nil,
            xav_a64_dump(
                "xfn_w6b5",
                [
                    [lbl, "xfn_w6b5"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['adr-lbl-add', 0, "xstr_7", 4],
                    [bl, "rt_call_clo"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "closure dispatcher rt_call_clo called with an unverified closure value in x0"
        ],
        [
            "a64-neg-w6-a7-funcall-argv-forged",
            true,
            xav_a64_dump(
                "xfn_w6b6",
                [
                    [lbl, "xfn_w6b6"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 16],
                    [movz, 2, 4, 0],
                    [movk, 2, 4096, 1],
                    ['stur-x', 2, 29, -16],
                    [movz, 0, 1, 0],
                    ['sub-i', 1, 29, 16],
                    [bl, "rt_b_funcall"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "closure dispatcher rt_b_funcall called with an unverified closure value in argv[0]"
        ],
        [
            "a64-neg-w6-a7-apply-argv-unknown",
            true,
            xav_a64_dump(
                "xfn_w6b7",
                [
                    [lbl, "xfn_w6b7"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    [movz, 0, 2, 0],
                    [bl, "rt_b_apply"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "closure dispatcher rt_b_apply called with an unverified closure value in argv[0]"
        ],
        [
            "a64-neg-w6-a7-tail-guard-int",
            true,
            xav_a64_w6_tail_guard("xfn_w6b8", [[movz, 10, 4096, 0]]),
            "rt_tail_guard target x10 is not a verified closure code word or function entry"
        ],
        [
            "a64-neg-w6-a7-tail-guard-cond",
            true,
            xav_a64_dump(
                "xfn_w6b9",
                [[lbl, "xfn_w6b9"], [movz, 10, 4096, 0], [movz, 11, 1, 0], [cbz, 0, "rt_tail_guard"], [ret]]
            ),
            "rt_tail_guard target x10 is not a verified closure code word or function entry"
        ],
        [
            "a64-neg-w6-a7-tail-guard-disp",
            true,
            xav_a64_w6_tail_guard(
                "xfn_w6b10",
                [['adr-lbl', 10, "rt_call_clo"], [movz, 0, 4, 0], [movk, 0, 4096, 1]]
            ),
            "rt_tail_guard target x10 is not a verified closure code word or function entry"
        ],
        [
            "a64-neg-w6-a7-tail-guard-trap",
            nil,
            xav_a64_w6_tail_guard("xfn_w6b11", [['adr-lbl', 10, "rt_unwind_return"]]),
            "rt_tail_guard target x10 is not a verified closure code word or function entry"
        ],
        [
            "a64-neg-w6-a7-tail-guard-self",
            nil,
            xav_a64_w6_tail_guard("xfn_w6b12", [['adr-lbl', 10, "rt_tail_guard"]]),
            "rt_tail_guard target x10 is not a verified closure code word or function entry"
        ],
        [
            "a64-neg-w6-a7-tail-guard-no-env",
            true,
            xav_a64_w6_tail_guard(
                "xfn_w6b13",
                [['and-bm', 17, 0, 0, 2], ['cmp-i', 17, 4], [bcond, "ne", "rt_err_notfn"], ['ldur-x', 10, 0, 4]]
            ),
            "rt_tail_guard target x10 is not a verified closure code word or function entry"
        ],
        [
            "a64-neg-w6-a7-alloc-clo-int",
            true,
            xav_a64_dump(
                "xfn_w6b14",
                [
                    [lbl, "xfn_w6b14"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    [movz, 0, 4096, 0],
                    [movz, 1, 1, 0],
                    [movz, 2, 1, 0],
                    [movz, 3, 7, 0],
                    [bl, "rt_alloc_clo"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "rt_alloc_clo code pointer x0 is not a verified function entry"
        ],
        [
            "a64-neg-w6-a7-alloc-clo-disp",
            true,
            xav_a64_dump(
                "xfn_w6b15",
                [
                    [lbl, "xfn_w6b15"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['adr-lbl', 0, "rt_b_funcall"],
                    [bl, "rt_alloc_clo"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "rt_alloc_clo code pointer x0 is not a verified function entry"
        ],
        [
            "a64-neg-w6-a7-alloc-clo-data",
            true,
            xav_a64_dump(
                "xfn_w6b16",
                [
                    [lbl, "xfn_w6b16"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['adr-lbl', 0, "xstr_7"],
                    [bl, "rt_alloc_clo"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "rt_alloc_clo code pointer x0 is not a verified function entry"
        ],
        [
            "a64-neg-w6-a7-alloc-clo-entry-plus",
            true,
            xav_a64_dump2(
                "xfn_w6b17",
                [
                    [lbl, "xfn_w6b17"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['adr-lbl', 0, "xfn_w6sib"],
                    ['add-i', 0, 0, 4],
                    [bl, "rt_alloc_clo"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "rt_alloc_clo code pointer x0 is not a verified function entry"
        ]
    ].

%% Negative W6 fixtures (A6): unsaved writes of the callee-saved FP/SIMD registers d8..d15 (scalar, load, NEON lane and
%% vector destinations), wrong-slot / partial / overwritten restores, and tail exits with a dirty register.
% local
% -spec xav_a64_neg_w6_a6_cases() -> list().
xav_a64_neg_w6_a6_cases() ->
    [
        [
            "a64-neg-w6-a6-fmov-dx-d8",
            true,
            xav_a64_dump("xfn_t", [[lbl, "xfn_t"], ['fmov-dx', 8, 0], [ret]]),
            "unrestored callee-saved register(s) mask=128"
        ],
        [
            "a64-neg-w6-a6-fadd-d8",
            true,
            xav_a64_dump("xfn_t", [[lbl, "xfn_t"], ['fadd-d', 8, 0, 1], [ret]]),
            "unrestored callee-saved register(s) mask=128"
        ],
        [
            "a64-neg-w6-a6-ldr-q8",
            true,
            xav_a64_dump("xfn_t", [[lbl, "xfn_t"], ['ldr-q', 8, 0, 0], [ret]]),
            "unrestored callee-saved register(s) mask=128"
        ],
        [
            "a64-neg-w6-a6-movi0-d8",
            true,
            xav_a64_dump("xfn_t", [[lbl, "xfn_t"], ['v-movi0', 8], [ret]]),
            "unrestored callee-saved register(s) mask=128"
        ],
        [
            "a64-neg-w6-a6-dup-elt-d15",
            true,
            xav_a64_dump("xfn_w6c5", [[lbl, "xfn_w6c5"], ['v-dup-elt', s4, 15, 0, 1], [ret]]),
            "unrestored callee-saved register(s) mask=16384"
        ],
        [
            "a64-neg-w6-a6-v-add-d9",
            true,
            xav_a64_dump("xfn_w6c6", [[lbl, "xfn_w6c6"], ['v-add', s4, 9, 0, 1], [ret]]),
            "unrestored callee-saved register(s) mask=256"
        ],
        [
            "a64-neg-w6-a6-scvtf-d12",
            true,
            xav_a64_dump("xfn_w6c7", [[lbl, "xfn_w6c7"], ['scvtf-dx', 12, 0], [ret]]),
            "unrestored callee-saved register(s) mask=2048"
        ],
        [
            "a64-neg-w6-a6-fmadd-d13",
            true,
            xav_a64_dump("xfn_w6c8", [[lbl, "xfn_w6c8"], ['fmadd-d', 13, 0, 1, 2], [ret]]),
            "unrestored callee-saved register(s) mask=4096"
        ],
        [
            "a64-neg-w6-a6-ldp-d-unsaved",
            true,
            xav_a64_dump(
                "xfn_w6c9",
                [
                    [lbl, "xfn_w6c9"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 16],
                    ['stp-off', 0, 1, 29, -2],
                    ['ldp-d-off', 10, 11, 29, -2],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "unrestored callee-saved register(s) mask=1536"
        ],
        [
            "a64-neg-w6-a6-wrong-slot",
            true,
            xav_a64_dump(
                "xfn_w6c10",
                [
                    [lbl, "xfn_w6c10"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 16],
                    ['stur-d', 8, 29, -16],
                    ['stur-x', 0, 29, -8],
                    ['fmov-dx', 8, 0],
                    ['ldur-d', 8, 29, -8],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "unrestored callee-saved register(s) mask=128"
        ],
        [
            "a64-neg-w6-a6-partial-restore",
            true,
            xav_a64_dump(
                "xfn_w6c11",
                [
                    [lbl, "xfn_w6c11"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 16],
                    ['stur-d', 8, 29, -16],
                    ['fmov-dx', 8, 0],
                    ['ldur-s', 8, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "unrestored callee-saved register(s) mask=128"
        ],
        [
            "a64-neg-w6-a6-save-overwritten",
            true,
            xav_a64_dump(
                "xfn_w6c12",
                [
                    [lbl, "xfn_w6c12"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 16],
                    ['stur-d', 8, 29, -16],
                    ['fmov-dx', 8, 0],
                    ['stur-x', 0, 29, -16],
                    ['ldur-d', 8, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "unrestored callee-saved register(s) mask=128"
        ],
        [
            "a64-neg-w6-a6-dirty-save",
            true,
            xav_a64_dump(
                "xfn_w6c13",
                [
                    [lbl, "xfn_w6c13"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 16],
                    ['fmov-dx', 8, 0],
                    ['stur-d', 8, 29, -16],
                    ['ldur-d', 8, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "unrestored callee-saved register(s) mask=128"
        ],
        [
            "a64-neg-w6-a6-gpr-restore-keeps-fp",
            true,
            xav_a64_dump(
                "xfn_w6c14",
                [
                    [lbl, "xfn_w6c14"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 16],
                    ['stur-x', 19, 29, -16],
                    [movz, 19, 1, 0],
                    ['fmov-dx', 8, 0],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "unrestored callee-saved register(s) mask=128"
        ],
        [
            "a64-neg-w6-a6-q-save-clobbered",
            true,
            xav_a64_dump(
                "xfn_w6c15",
                [
                    [lbl, "xfn_w6c15"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    ['stur-q', 8, 29, -32],
                    ['v-add', s4, 8, 0, 1],
                    ['stur-x', 0, 29, -32],
                    ['ldur-q', 8, 29, -32],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "unrestored callee-saved register(s) mask=128"
        ],
        [
            "a64-neg-w6-a6-tail-dirty",
            nil,
            xav_a64_dump("xfn_w6c16", [[lbl, "xfn_w6c16"], ['fmov-dd', 8, 0], [b, "xfn:other"]]),
            "tail branch to xfn:other with unrestored callee-saved register(s) mask=128"
        ],
        [
            "a64-neg-w6-a6-cond-tail-dirty",
            nil,
            xav_a64_dump(
                "xfn_w6c17",
                [[lbl, "xfn_w6c17"], ['fsqrt-d', 14, 0], [cbz, 0, "xfn:other"], ['fmov-dd', 14, 0], [ret]]
            ),
            "conditional tail branch to xfn:other with unrestored callee-saved register(s) mask=8192"
        ]
    ].

%% Negative W6 fixtures (A8 fused unwind tail, bonus red team): the fused `ldp-off 29 16 9 1` tail needs a verified
%% catch top, runtime cells and code labels are not loadable by `adr-ldr-x`, and nothing may be stored through a static
%% label address (jump tables, static closures, code and literals live in the writable image).
% local
% -spec xav_a64_neg_w6_b_cases() -> list().
xav_a64_neg_w6_b_cases() ->
    [
        [
            "a64-neg-w6-a8-fused-tail-unverified",
            true,
            xav_a64_dump(
                "xfn_w6d1",
                [[lbl, "xfn_w6d1"], ['ldp-off', 29, 16, 9, 1], ['mov-rr', 31, 16], ['ldr-x', 16, 9, 24], [br, 16]]
            ),
            "catch unwind tail without verified non-null catch-top in x9"
        ],
        [
            "a64-neg-w6-a8-fused-not-tail",
            true,
            xav_a64_dump(
                "xfn_w6d2",
                [
                    [lbl, "xfn_w6d2"],
                    ['ldr-x', 9, 28, 208],
                    [cbz, 9, "rt_unwind_return"],
                    ['ldp-off', 29, 16, 9, 1],
                    ['mov-rr', 31, 16],
                    [ret]
                ]
            ),
            "corrupted frame pointer x29"
        ],
        [
            "a64-neg-w6-adr-ldr-main-tc",
            true,
            xav_a64_dump(
                "xfn_w6d3",
                [[lbl, "xfn_w6d3"], ['adr-ldr-x', 0, "rt_sa_main_tc"], ['str-x', 1, 0, 504], [ret]]
            ),
            "forbidden adr-ldr-x of runtime cell: rt_sa_main_tc"
        ],
        [
            "a64-neg-w6-adr-lbl-main-tc",
            nil,
            xav_a64_dump(
                "xfn_w6d4",
                [
                    [lbl, "xfn_w6d4"],
                    ['adr-lbl', 0, "rt_sa_main_tc"],
                    ['ldr-x', 0, 0, 0],
                    ['str-x', 1, 0, 504],
                    [ret]
                ]
            ),
            "forbidden adr-lbl of runtime data or internal label: rt_sa_main_tc"
        ],
        [
            "a64-neg-w6-adr-lbl-rt-internal",
            nil,
            xav_a64_dump("xfn_w6d5", [[lbl, "xfn_w6d5"], ['adr-lbl', 0, "rt_gc_run"], [ret]]),
            "forbidden adr-lbl of runtime data or internal label: rt_gc_run"
        ],
        [
            "a64-neg-w6-adr-ldr-jtbl",
            nil,
            xav_a64_dump("xfn_w6d6", [[lbl, "xfn_w6d6"], ['adr-ldr-x', 0, "xjtbl_w6"], [ret]]),
            "forbidden adr-ldr-x of code or jump-table label: xjtbl_w6"
        ],
        [
            "a64-neg-w6-adr-ldr-fn-entry",
            nil,
            xav_a64_dump("xfn_w6d7", [[lbl, "xfn_w6d7"], ['adr-ldr-x', 0, "xfn_w6d7"], [ret]]),
            "forbidden adr-ldr-x of code or jump-table label: xfn_w6d7"
        ],
        [
            "a64-neg-w6-adr-ldr-local",
            nil,
            xav_a64_dump("xfn_w6d8", [[lbl, "xfn_w6d8"], ['adr-ldr-x', 0, ".Lx"], [lbl, ".Lx"], [ret]]),
            "forbidden adr-ldr-x of code or jump-table label: .Lx"
        ],
        [
            "a64-neg-w6-jtbl-overwrite",
            true,
            xav_a64_jtbl_dump(
                "xfn_w6d9",
                [
                    [lbl, "xfn_w6d9"],
                    ['adr-lbl', 1, "xjtbl_w6d9"],
                    [movz, 2, 4096, 0],
                    ['str-x', 2, 1, 0],
                    [movz, 0, 0, 0],
                    ['adr-lbl', 16, "xjtbl_w6d9"],
                    ['ldr-rx', 16, 16, 0, 1],
                    [br, 16],
                    [lbl, "xjta_w6d9"],
                    [ret]
                ],
                [["xjtbl_w6d9", "xjta_w6d9"]]
            ),
            "forbidden store through static code/data label address x1"
        ],
        [
            "a64-neg-w6-static-clo-overwrite",
            true,
            xav_a64_w6_clo_call(
                "xfn_w6d10",
                [
                    ['adr-lbl', 1, "xclo_w6"],
                    [movz, 2, 4096, 0],
                    ['str-x', 2, 1, 8],
                    ['adr-lbl-add', 0, "xclo_w6", 4]
                ]
            ),
            "forbidden store through static code/data label address x1"
        ],
        [
            "a64-neg-w6-code-overwrite",
            true,
            xav_a64_dump(
                "xfn_w6d11",
                [[lbl, "xfn_w6d11"], ['adr-lbl', 0, "xfn_w6d11"], ['str-x', 1, 0, 0], [ret]]
            ),
            "forbidden store through static code/data label address x0"
        ],
        [
            "a64-neg-w6-static-derived-store",
            true,
            xav_a64_dump(
                "xfn_w6d12",
                [
                    [lbl, "xfn_w6d12"],
                    ['adr-lbl-add', 1, "xclo_w6", 4],
                    ['add-i', 2, 1, 4],
                    ['stp-off', 3, 4, 2, 0],
                    [ret]
                ]
            ),
            "forbidden store through static code/data label address x2"
        ],
        [
            "a64-neg-w6-literal-store",
            true,
            xav_a64_dump(
                "xfn_w6d13",
                [[lbl, "xfn_w6d13"], ['adr-lbl-add', 1, "xstr_7", 2], ['str-b', 0, 1, 14], [ret]]
            ),
            "forbidden store through static code/data label address x1"
        ],
        [
            "a64-neg-w6-static-atomic",
            true,
            xav_a64_dump(
                "xfn_w6d14",
                [[lbl, "xfn_w6d14"], ['adr-lbl', 2, "xjtbl_w6"], ['ldaddal-x', 0, 1, 2], [ret]]
            ),
            "forbidden store through static code/data label address x2"
        ],
        [
            "a64-neg-w6-static-loaded-base",
            true,
            xav_a64_dump(
                "xfn_w6d15",
                [[lbl, "xfn_w6d15"], ['adr-lbl', 1, "xjtbl_w6"], ['ldr-x', 2, 1, 0], ['str-x', 0, 2, 0], [ret]]
            ),
            "forbidden store through static code/data label address x2"
        ]
    ].

%% Build a real-shaped catch function: a 144-byte frame saving x19..x25 and d8..d15, the compiler catch-enter sequence
%% installing handler `.Lh`, the protected code `mid`, the record pop, and a handler running `hnd` before restoring every
%% callee-saved register and joining the epilogue.
% local
% -spec xav_a64_w6_catch_fn(string(), list(), list()) -> list().
xav_a64_w6_catch_fn(Fname, Mid, Hnd) ->
    xav_a64_dump(
        Fname,
        ([[lbl, Fname]] ++ ([
            ['stp-pre', 29, 30, 31, -2],
            ['mov-rr', 29, 31],
            ['sub-i', 31, 31, 144],
            ['stp-off', 20, 19, 29, -3],
            ['stp-off', 22, 21, 29, -5],
            ['stp-off', 24, 23, 29, -7],
            ['stur-x', 25, 29, -72],
            ['stp-d-off', 9, 8, 29, -11],
            ['stp-d-off', 11, 10, 29, -13],
            ['stp-d-off', 13, 12, 29, -15],
            ['stp-d-off', 15, 14, 29, -17],
            ['ldr-x', 1, 28, 208],
            [cbz, 1, ".Li"],
            ['add-i', 2, 1, 32],
            ['add-i12', 0, 28, 15],
            ['add-i', 0, 0, 1952],
            ['cmp-r', 2, 0],
            [bcond, "cs", ".Lf"],
            [b, ".Lg"],
            [lbl, ".Li"],
            ['add-i12', 2, 28, 2],
            ['add-i', 2, 2, 512],
            [lbl, ".Lg"],
            ['stp-off', 1, 29, 2, 0],
            ['mov-rr', 0, 31],
            ['str-x', 0, 2, 16],
            ['adr-lbl', 0, ".Lh"],
            ['str-x', 0, 2, 24],
            ['str-x', 2, 28, 208]
        ] ++ (Mid ++ ([['ldr-x', 16, 28, 208], ['ldr-x', 16, 16, 0], ['str-x', 16, 28, 208], [b, ".Lj"], [lbl, ".Lh"]] ++ (Hnd ++ [
            ['ldp-off', 20, 19, 29, -3],
            ['ldp-off', 22, 21, 29, -5],
            ['ldp-off', 24, 23, 29, -7],
            ['ldur-x', 25, 29, -72],
            ['ldp-d-off', 9, 8, 29, -11],
            ['ldp-d-off', 11, 10, 29, -13],
            ['ldp-d-off', 13, 12, 29, -15],
            ['ldp-d-off', 15, 14, 29, -17],
            [lbl, ".Lj"],
            ['mov-rr', 31, 29],
            ['ldp-post', 29, 30, 31, 2],
            [ret],
            [lbl, ".Lf"],
            [bl, "rt_err_catch_depth"],
            [brk, 0]
        ])))))
    ).

%% Build a small framed function that installs a catch record with handler `.Lh` and then runs `tail-insts`.
% local
% -spec xav_a64_w6_install_then(string(), list()) -> list().
xav_a64_w6_install_then(Fname, TailInsts) ->
    xav_a64_dump(
        Fname,
        ([[lbl, Fname]] ++ ([
            ['stp-pre', 29, 30, 31, -2],
            ['mov-rr', 29, 31],
            ['sub-i', 31, 31, 16],
            ['ldr-x', 1, 28, 208],
            ['add-i', 2, 1, 32],
            ['add-i12', 0, 28, 15],
            ['add-i', 0, 0, 1952],
            ['cmp-r', 2, 0],
            [bcond, "cs", ".Lh"],
            ['stp-off', 1, 29, 2, 0],
            ['mov-rr', 0, 31],
            ['str-x', 0, 2, 16],
            ['adr-lbl', 0, ".Lh"],
            ['str-x', 0, 2, 24],
            ['str-x', 2, 28, 208]
        ] ++ (TailInsts ++ [[lbl, ".Lh"], ['mov-rr', 31, 29], ['ldp-post', 29, 30, 31, 2], [ret]])))
    ).

%% Negative W6 fixtures (catch handlers, bonus red team): a handler block entered only by the unwinder is verified with
%% the unwind-entry state, record fields change only through the exact catch-enter sequence, an installed record pins
%% the frame (no ret, tail exit or inline unwind tail), and every potential throw needs a known handler stack.
% local
% -spec xav_a64_neg_w6_catch_cases() -> list().
xav_a64_neg_w6_catch_cases() ->
    [
        [
            "a64-neg-w6-handler-x18",
            true,
            xav_a64_w6_catch_fn("xfn_w6e1", [[bl, "rt_b_car"]], [[movz, 18, 0, 0]]),
            "forbidden write to platform register x18"
        ],
        [
            "a64-neg-w6-handler-private-tc",
            true,
            xav_a64_w6_catch_fn("xfn_w6e2", [[bl, "rt_b_car"]], [['str-x', 0, 28, 504]]),
            "forbidden write to private TC slot [x28 + 504]"
        ],
        [
            "a64-neg-w6-handler-below-sp",
            true,
            xav_a64_w6_catch_fn("xfn_w6e3", [[bl, "rt_b_car"]], [['stur-x', 0, 31, -16]]),
            "write below stack pointer sp"
        ],
        [
            "a64-neg-w6-handler-save-overwritten",
            true,
            xav_a64_w6_catch_fn("xfn_w6e4", [['stur-x', 0, 29, -16], [bl, "rt_b_car"]], nil),
            "ret with unrestored callee-saved register(s) mask=1"
        ],
        [
            "a64-neg-w6-handler-rewritten",
            true,
            xav_a64_w6_catch_fn(
                "xfn_w6e5",
                [
                    ['add-i12', 3, 28, 2],
                    ['add-i', 3, 3, 512],
                    ['adr-lbl', 0, ".Lj"],
                    ['str-x', 0, 3, 24],
                    [bl, "rt_b_car"]
                ],
                nil
            ),
            "catch record field store outside the verified catch-enter sequence"
        ],
        [
            "a64-neg-w6-record-sp-rewritten",
            true,
            xav_a64_w6_catch_fn("xfn_w6e6", [['sub-i', 0, 31, 16], ['str-x', 0, 2, 16], [bl, "rt_b_car"]], nil),
            "forbidden store escaping TC/frame/stack pointer to memory"
        ],
        [
            "a64-neg-w6-throw-above-record-sp",
            true,
            xav_a64_w6_catch_fn(
                "xfn_w6e7",
                [['add-i', 31, 31, 16], [bl, "rt_b_car"], ['sub-i', 31, 31, 16]],
                nil
            ),
            "potential throw outside the frame of its installed catch record"
        ],
        [
            "a64-neg-w6-handler-stack-unknown",
            true,
            xav_a64_w6_catch_fn(
                "xfn_w6e8",
                [['ldr-x', 5, 28, 208], ['str-x', 5, 28, 208], [bl, "rt_b_car"]],
                nil
            ),
            "potential throw with an unknown catch handler stack"
        ],
        [
            "a64-neg-w6-ret-record-installed",
            true,
            xav_a64_w6_install_then("xfn_w6e9", [['mov-rr', 31, 29], ['ldp-post', 29, 30, 31, 2], [ret]]),
            "ret with own catch record still installed"
        ],
        [
            "a64-neg-w6-tail-record-installed",
            nil,
            xav_a64_w6_install_then(
                "xfn_w6e10",
                [['mov-rr', 31, 29], ['ldp-post', 29, 30, 31, 2], [b, "xfn:other"]]
            ),
            "tail branch to xfn:other with own catch record still installed"
        ],
        [
            "a64-neg-w6-unwind-tail-record-installed",
            true,
            xav_a64_w6_install_then(
                "xfn_w6e11",
                [
                    ['ldr-x', 9, 28, 208],
                    [cbz, 9, "rt_unwind_return"],
                    ['ldr-x', 29, 9, 8],
                    ['ldr-x', 16, 9, 16],
                    ['mov-rr', 31, 16],
                    ['ldr-x', 16, 9, 24],
                    [br, 16]
                ]
            ),
            "catch unwind tail with own catch record still installed"
        ],
        [
            "a64-neg-w6-handler-stack-merge",
            true,
            xav_a64_w6_install_then(
                "xfn_w6e12",
                [
                    [cbz, 3, ".Lm"],
                    ['ldr-x', 16, 28, 208],
                    ['ldr-x', 16, 16, 0],
                    ['str-x', 16, 28, 208],
                    [lbl, ".Lm"],
                    [nop]
                ]
            ),
            "catch handler stack mismatch at CFG merge"
        ],
        [
            "a64-neg-w6-catch-enter-reordered",
            true,
            xav_a64_dump(
                "xfn_w6e13",
                [
                    [lbl, "xfn_w6e13"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['ldr-x', 1, 28, 208],
                    ['add-i', 2, 1, 32],
                    ['add-i12', 0, 28, 15],
                    ['add-i', 0, 0, 1952],
                    ['cmp-r', 2, 0],
                    [bcond, "cs", ".Lh"],
                    ['stp-off', 1, 29, 2, 0],
                    ['mov-rr', 0, 31],
                    ['adr-lbl', 3, ".Lh"],
                    ['str-x', 0, 2, 16],
                    ['str-x', 3, 2, 24],
                    ['str-x', 2, 28, 208],
                    [lbl, ".Lh"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "catch record field store outside the verified catch-enter sequence"
        ],
        [
            "a64-neg-w6-catch-enter-frameless",
            true,
            xav_a64_dump(
                "xfn_w6e14",
                [
                    [lbl, "xfn_w6e14"],
                    ['ldr-x', 1, 28, 208],
                    ['add-i', 2, 1, 32],
                    ['add-i12', 0, 28, 15],
                    ['add-i', 0, 0, 1952],
                    ['cmp-r', 2, 0],
                    [bcond, "cs", ".Lh"],
                    ['stp-off', 1, 29, 2, 0],
                    ['mov-rr', 0, 31],
                    ['str-x', 0, 2, 16],
                    ['adr-lbl', 0, ".Lh"],
                    ['str-x', 0, 2, 24],
                    ['str-x', 2, 28, 208],
                    ['ldr-x', 16, 28, 208],
                    ['ldr-x', 16, 16, 0],
                    ['str-x', 16, 28, 208],
                    [lbl, ".Lh"],
                    [ret]
                ]
            ),
            "catch record installed outside an active x29 frame"
        ],
        [
            "a64-neg-w6-paired-catch-enter-alias",
            true,
            xav_a64_dump(
                "xfn_w6e15",
                [
                    [lbl, "xfn_w6e15"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['ldr-x', 1, 28, 208],
                    ['add-i', 2, 1, 32],
                    ['add-i12', 0, 28, 15],
                    ['add-i', 0, 0, 1952],
                    ['cmp-r', 2, 0],
                    [bcond, "cs", ".Lh"],
                    ['stp-off', 1, 29, 2, 0],
                    ['mov-rr', 0, 31],
                    ['adr-lbl', 0, ".Lh"],
                    ['stp-off', 0, 0, 2, 2],
                    ['str-x', 2, 28, 208],
                    [lbl, ".Lh"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "catch record field store outside the verified catch-enter sequence"
        ]
    ].

%% Build a framed function (32-byte locals) running `body`; used by the review fixtures.
% local
% -spec xav_a64_w6_framed(string(), list()) -> list().
xav_a64_w6_framed(Fname, Body) ->
    xav_a64_dump(
        Fname,
        ([[lbl, Fname], ['stp-pre', 29, 30, 31, -2], ['mov-rr', 29, 31], ['sub-i', 31, 31, 32]] ++ (Body ++ [['mov-rr', 31, 29], ['ldp-post', 29, 30, 31, 2], [ret]]))
    ).

%% Negative W6 fixtures (independent review of the W6 hardening): register-offset index operands, static-address taint
%% laundered through stack/TC words or FP registers, and catch records re-installed while live or built from a stale top.
% local
% -spec xav_a64_neg_w6_review_cases() -> list().
xav_a64_neg_w6_review_cases() ->
    [
        [
            "a64-neg-w6-rv-ldr-rx-frame-index",
            true,
            xav_a64_w6_clo_call(
                "xfn_w6f1",
                [
                    [movz, 2, 4, 0],
                    [movk, 2, 4096, 1],
                    ['stur-x', 2, 29, -16],
                    [movz, 1, 65520, 0],
                    [movk, 1, 65535, 1],
                    [movk, 1, 65535, 2],
                    [movk, 1, 65535, 3],
                    ['ldr-rx', 0, 1, 29, 0]
                ]
            ),
            "unvalidated indirect call blr x16"
        ],
        [
            "a64-neg-w6-rv-ldr-rx-tc-index",
            true,
            xav_a64_w6_clo_call(
                "xfn_w6f2",
                [
                    [movz, 2, 4, 0],
                    [movk, 2, 4096, 1],
                    ['str-x', 2, 28, 512],
                    [movz, 1, 512, 0],
                    ['ldr-rx', 0, 1, 28, 0]
                ]
            ),
            "unvalidated indirect call blr x16"
        ],
        [
            "a64-neg-w6-rv-ldr-rx-static-index",
            true,
            xav_a64_w6_clo_call(
                "xfn_w6f3",
                [['adr-lbl-add', 1, "xstr_7", 2], [movz, 2, 6, 0], ['ldr-rx', 0, 2, 1, 0]]
            ),
            "unvalidated indirect call blr x16"
        ],
        [
            "a64-neg-w6-rv-str-rx-frame-index",
            true,
            xav_a64_w6_framed("xfn_w6f4", [[movz, 1, 40, 0], ['str-rx', 0, 1, 29, 0]]),
            "forbidden indexed store with frame/stack/TC index x29"
        ],
        [
            "a64-neg-w6-rv-str-rx-tc-index",
            true,
            xav_a64_dump("xfn_w6f5", [[lbl, "xfn_w6f5"], [movz, 1, 504, 0], ['str-rx', 0, 1, 28, 0], [ret]]),
            "forbidden indexed store with frame/stack/TC index x28"
        ],
        [
            "a64-neg-w6-rv-str-rx-stack-index",
            true,
            xav_a64_w6_framed("xfn_w6f6", [['mov-rr', 2, 31], [movz, 1, 48, 0], ['str-rw', 0, 1, 2, 0]]),
            "forbidden indexed store with frame/stack/TC index x2"
        ],
        [
            "a64-neg-w6-rv-str-rx-static-index",
            true,
            xav_a64_dump(
                "xfn_w6f7",
                [[lbl, "xfn_w6f7"], ['adr-lbl', 1, "xjtbl_w6"], [movz, 2, 0, 0], ['str-rx', 0, 2, 1, 0], [ret]]
            ),
            "forbidden store through static code/data label address x1"
        ],
        [
            "a64-neg-w6-rv-sa-stack-spill",
            true,
            xav_a64_w6_framed(
                "xfn_w6f8",
                [['adr-lbl', 1, "xjtbl_w6"], ['stur-x', 1, 29, -16], ['ldur-x', 2, 29, -16], ['str-x', 0, 2, 0]]
            ),
            "forbidden store through static code/data label address x2"
        ],
        [
            "a64-neg-w6-rv-sa-tc-spill",
            true,
            xav_a64_dump(
                "xfn_w6f9",
                [
                    [lbl, "xfn_w6f9"],
                    ['adr-lbl', 1, "xjtbl_w6"],
                    ['str-x', 1, 28, 512],
                    ['ldr-x', 2, 28, 512],
                    ['str-x', 0, 2, 0],
                    [ret]
                ]
            ),
            "forbidden store through static code/data label address x2"
        ],
        [
            "a64-neg-w6-rv-sa-partial-spill",
            true,
            xav_a64_w6_framed(
                "xfn_w6f10",
                [
                    ['adr-lbl', 1, "xjtbl_w6"],
                    ['stur-x', 1, 29, -16],
                    ['stur-w', 3, 29, -16],
                    ['ldur-x', 2, 29, -16],
                    ['str-x', 0, 2, 0]
                ]
            ),
            "forbidden store through static code/data label address x2"
        ],
        [
            "a64-neg-w6-rv-sa-below-sp",
            true,
            xav_a64_w6_framed(
                "xfn_w6f11",
                [['stp-pre', 3, 4, 31, -2], ['ldp-post', 3, 4, 31, 2], ['ldur-x', 2, 31, -16], ['str-x', 0, 2, 0]]
            ),
            "forbidden store through static code/data label address x2"
        ],
        [
            "a64-neg-w6-rv-sa-fmov",
            true,
            xav_a64_dump(
                "xfn_w6f12",
                [
                    [lbl, "xfn_w6f12"],
                    ['adr-lbl', 1, "xjtbl_w6"],
                    ['fmov-dx', 0, 1],
                    ['fmov-xd', 2, 0],
                    ['str-x', 0, 2, 0],
                    [ret]
                ]
            ),
            "forbidden store through static code/data label address x2"
        ],
        [
            "a64-neg-w6-rv-sa-scvtf",
            true,
            xav_a64_dump(
                "xfn_w6f13",
                [
                    [lbl, "xfn_w6f13"],
                    ['adr-lbl', 1, "xclo_w6"],
                    ['scvtf-dx', 0, 1],
                    ['fadd-d', 3, 0, 4],
                    ['fcvtzs-xd', 2, 3],
                    ['str-x', 0, 2, 0],
                    [ret]
                ]
            ),
            "forbidden store through static code/data label address x2"
        ],
        [
            "a64-neg-w6-rv-sa-fp-reload",
            true,
            xav_a64_w6_framed(
                "xfn_w6f14",
                [
                    ['adr-lbl', 1, "xjtbl_w6"],
                    ['stur-x', 1, 29, -16],
                    ['ldur-d', 0, 29, -16],
                    ['fmov-xd', 2, 0],
                    ['str-x', 0, 2, 0]
                ]
            ),
            "forbidden store through static code/data label address x2"
        ],
        [
            "a64-neg-w6-rv-sa-fp-spill",
            true,
            xav_a64_w6_framed(
                "xfn_w6f21",
                [
                    ['adr-lbl', 1, "xjtbl_w6"],
                    ['fmov-dx', 0, 1],
                    ['stur-d', 0, 29, -16],
                    ['ldur-x', 2, 29, -16],
                    ['str-x', 0, 2, 0]
                ]
            ),
            "forbidden store through static code/data label address x2"
        ],
        [
            "a64-neg-w6-rv-sa-neon-lane",
            true,
            xav_a64_dump(
                "xfn_w6f22",
                [
                    [lbl, "xfn_w6f22"],
                    ['adr-lbl', 1, "xjtbl_w6"],
                    ['v-dup-gpr', d2, 0, 1],
                    ['v-umov-d', 2, 0, 1],
                    ['str-x', 0, 2, 0],
                    [ret]
                ]
            ),
            "forbidden store through static code/data label address x2"
        ],
        [
            "a64-neg-w6-rv-sa-spill-static-load",
            true,
            xav_a64_w6_clo_call(
                "xfn_w6f15",
                [
                    ['adr-lbl-add', 1, "xstr_7", 2],
                    ['stur-x', 1, 29, -16],
                    ['ldur-x', 2, 29, -16],
                    ['ldur-x', 0, 2, 6]
                ]
            ),
            "unvalidated indirect call blr x16"
        ],
        [
            "a64-neg-w6-rv-reinstall-initial-frame",
            true,
            xav_a64_w6_framed(
                "xfn_w6f16",
                [
                    ['ldr-x', 1, 28, 208],
                    [cbz, 1, ".Li"],
                    [b, ".Lo"],
                    [lbl, ".Li"],
                    ['add-i12', 2, 28, 2],
                    ['add-i', 2, 2, 512],
                    ['stp-off', 1, 29, 2, 0],
                    ['mov-rr', 0, 31],
                    ['str-x', 0, 2, 16],
                    ['adr-lbl', 0, ".Lo"],
                    ['str-x', 0, 2, 24],
                    ['str-x', 2, 28, 208],
                    ['ldr-x', 5, 28, 208],
                    ['add-i12', 3, 28, 2],
                    ['add-i', 3, 3, 512],
                    ['stp-off', 5, 29, 3, 0],
                    ['mov-rr', 0, 31],
                    ['str-x', 0, 3, 16],
                    ['adr-lbl', 0, ".Lo"],
                    ['str-x', 0, 3, 24],
                    ['str-x', 3, 28, 208],
                    [lbl, ".Lo"]
                ]
            ),
            "TC initial catch frame installed while the catch top may be non-null"
        ],
        [
            "a64-neg-w6-rv-reinstall-record",
            true,
            xav_a64_w6_install_then(
                "xfn_w6f17",
                [
                    ['ldr-x', 5, 28, 208],
                    ['stp-off', 5, 29, 2, 0],
                    ['mov-rr', 0, 31],
                    ['str-x', 0, 2, 16],
                    ['adr-lbl', 0, ".Lh"],
                    ['str-x', 0, 2, 24],
                    ['str-x', 2, 28, 208]
                ]
            ),
            "forbidden store escaping TC/frame/stack pointer to memory"
        ],
        [
            "a64-neg-w6-rv-record-stale-top",
            true,
            xav_a64_w6_install_then(
                "xfn_w6f18",
                [
                    ['add-i', 3, 1, 32],
                    [movz, 12, 63392, 0],
                    ['add-r', 11, 28, 12],
                    ['cmp-r', 3, 11],
                    [bcond, "cs", "rt_err_catch_depth"],
                    ['stp-off', 1, 29, 3, 0],
                    ['mov-rr', 0, 31],
                    ['str-x', 0, 3, 16],
                    ['adr-lbl', 0, ".Lh"],
                    ['str-x', 0, 3, 24],
                    ['str-x', 3, 28, 208]
                ]
            ),
            "forbidden store escaping TC/frame/stack pointer to memory"
        ],
        [
            "a64-neg-w6-rv-record-from-link",
            true,
            xav_a64_w6_framed(
                "xfn_w6f19",
                [
                    ['ldr-x', 1, 28, 208],
                    ['ldr-x', 4, 1, 0],
                    ['add-i', 2, 4, 32],
                    [movz, 12, 63392, 0],
                    ['add-r', 11, 28, 12],
                    ['cmp-r', 2, 11],
                    [bcond, "cs", ".Lo"],
                    ['stp-off', 1, 29, 2, 0],
                    ['mov-rr', 0, 31],
                    ['str-x', 0, 2, 16],
                    ['adr-lbl', 0, ".Lo"],
                    ['str-x', 0, 2, 24],
                    ['str-x', 2, 28, 208],
                    [lbl, ".Lo"]
                ]
            ),
            "forbidden store escaping TC/frame/stack pointer to memory"
        ],
        [
            "a64-neg-w6-rv-initial-frame-after-call",
            true,
            xav_a64_w6_framed(
                "xfn_w6f20",
                [
                    ['ldr-x', 1, 28, 208],
                    [cbz, 1, ".Li"],
                    [b, ".Lo"],
                    [lbl, ".Li"],
                    [bl, "rt_b_car"],
                    ['ldr-x', 1, 28, 208],
                    ['add-i12', 2, 28, 2],
                    ['add-i', 2, 2, 512],
                    ['stp-off', 1, 29, 2, 0],
                    ['mov-rr', 0, 31],
                    ['str-x', 0, 2, 16],
                    ['adr-lbl', 0, ".Lo"],
                    ['str-x', 0, 2, 24],
                    ['str-x', 2, 28, 208],
                    [lbl, ".Lo"]
                ]
            ),
            "TC initial catch frame installed while the catch top may be non-null"
        ],
        [
            "a64-neg-w6-rv-unwind-sa-gpr",
            true,
            xav_a64_w6_catch_fn(
                "xfn_w6f21",
                [['adr-lbl', 19, "xjtbl_w6"], [movz, 0, 0, 0], ['mov-rr', 1, 31], [bl, "rt_b_error"]],
                [['str-x', 0, 19, 0]]
            ),
            "forbidden store through static code/data label address x19"
        ],
        [
            "a64-neg-w6-rv-unwind-sa-fp",
            true,
            xav_a64_w6_catch_fn(
                "xfn_w6f22",
                [
                    ['adr-lbl', 0, "xjtbl_w6"],
                    ['fmov-dx', 8, 0],
                    [movz, 0, 0, 0],
                    ['mov-rr', 1, 31],
                    [bl, "rt_b_error"]
                ],
                [['fmov-xd', 1, 8], ['str-x', 0, 1, 0]]
            ),
            "forbidden store through static code/data label address x1"
        ]
    ].

%% Positive W6 fixtures: real closure provenance shapes (spill/reload across a call, static closure, csel with nil,
%% TC extra argument, verified rt_tail_guard / rt_alloc_clo / rt_b_funcall uses), d8..d15 save/restore, and the
%% fused multi-value catch-return unwind tail (A8).
% local
% -spec xav_a64_w6_pos_cases() -> list().
xav_a64_w6_pos_cases() ->
    [
        [
            "a64-pos-w6-a7-spill-reload",
            true,
            xav_a64_w6_clo_call("xfn_w6p1", [['stur-x', 0, 29, -16], [bl, "rt_b_cons"], ['ldur-x', 0, 29, -16]])
        ],
        [
            "a64-pos-w6-a7-static-clo",
            true,
            xav_a64_w6_clo_call("xfn_w6p2", [['adr-lbl-add', 0, "xclo_w6p2", 4]])
        ],
        [
            "a64-pos-w6-a7-csel-nil",
            true,
            xav_a64_w6_clo_call("xfn_w6p3", [[movz, 16, 7, 0], [csel, 0, 0, 16, "gt"]])
        ],
        ["a64-pos-w6-a7-tc-extra-arg", true, xav_a64_w6_clo_call("xfn_w6p4", [['ldr-x', 0, 28, 512]])],
        ["a64-pos-w6-a7-call-result", true, xav_a64_w6_clo_call("xfn_w6p5", [[bl, "rt_b_car"]])],
        [
            "a64-pos-w6-a7-tail-guard-entry",
            true,
            xav_a64_w6_tail_guard("xfn_w6p6", [['adr-lbl', 10, "xfn_w6sib"]])
        ],
        [
            "a64-pos-w6-a7-tail-guard-clo",
            true,
            xav_a64_w6_tail_guard(
                "xfn_w6p7",
                [
                    ['and-bm', 17, 0, 0, 2],
                    ['cmp-i', 17, 4],
                    [bcond, "ne", "rt_err_notfn"],
                    ['mov-rr', 9, 0],
                    ['ldur-x', 10, 9, 4]
                ]
            )
        ],
        [
            "a64-pos-w6-a7-alloc-clo",
            true,
            xav_a64_dump2(
                "xfn_w6p8",
                [
                    [lbl, "xfn_w6p8"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['adr-lbl', 0, "xfn_w6sib"],
                    [movz, 1, 1, 0],
                    [movz, 2, 1, 0],
                    [movz, 3, 7, 0],
                    [bl, "rt_alloc_clo"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            )
        ],
        [
            "a64-pos-w6-a7-funcall-argv",
            true,
            xav_a64_dump(
                "xfn_w6p9",
                [
                    [lbl, "xfn_w6p9"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 16],
                    ['stur-x', 0, 29, -16],
                    [movz, 0, 1, 0],
                    ['sub-i', 1, 29, 16],
                    [bl, "rt_b_funcall"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            )
        ],
        [
            "a64-pos-w6-a6-pair-save-restore",
            true,
            xav_a64_dump(
                "xfn_w6p10",
                [
                    [lbl, "xfn_w6p10"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 16],
                    ['stp-d-off', 9, 8, 29, -2],
                    ['fmov-dx', 8, 0],
                    ['fadd-d', 9, 8, 8],
                    [bl, "rt_b_cons"],
                    ['ldp-d-off', 9, 8, 29, -2],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            )
        ],
        [
            "a64-pos-w6-a6-q-save-restore",
            true,
            xav_a64_dump(
                "xfn_w6p11",
                [
                    [lbl, "xfn_w6p11"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 16],
                    ['str-q', 8, 31, 0],
                    ['v-add', s4, 8, 0, 1],
                    ['v-dup-elt', s4, 8, 8, 0],
                    ['ldr-q', 8, 31, 0],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            )
        ],
        [
            "a64-pos-w6-rv-literal-spill-across-call",
            true,
            xav_a64_w6_framed(
                "xfn_w6p15",
                [
                    ['adr-lbl-add', 0, "xstr_7", 2],
                    ['stur-x', 0, 29, -16],
                    [bl, "rt_b_car"],
                    ['ldur-x', 0, 29, -16],
                    [movz, 1, 7, 0],
                    [bl, "rt_b_cons"]
                ]
            )
        ],
        ["a64-pos-w6-rv-ldr-rx-heap", true, xav_a64_w6_clo_call("xfn_w6p16", [['ldr-rx', 0, 1, 2, 1]])],
        [
            "a64-pos-w6-rv-static-f64-scvtf",
            true,
            xav_a64_w6_framed(
                "xfn_w6p18",
                [
                    ['adr-lbl-add', 0, "xba_df64_1", 5],
                    ['tst-bm', 0, 0, 2],
                    [bcond, "ne", ".Lz"],
                    [sbfm, 0, 0, 3, 63],
                    ['scvtf-dx', 0, 0],
                    ['fmov-dd', 1, 0],
                    [lbl, ".Lz"]
                ]
            )
        ],
        [
            "a64-pos-w6-rv-str-rx-heap",
            true,
            xav_a64_dump("xfn_w6p17", [[lbl, "xfn_w6p17"], ['str-rx', 3, 1, 2, 1], [ret]])
        ],
        ["a64-pos-w6-catch-fn-call", true, xav_a64_w6_catch_fn("xfn_w6p13", [[bl, "rt_b_car"]], nil)],
        [
            "a64-pos-w6-catch-fn-throw",
            true,
            xav_a64_w6_catch_fn("xfn_w6p14", [[movz, 0, 0, 0], ['mov-rr', 1, 31], [bl, "rt_b_error"]], nil)
        ],
        [
            "a64-pos-w6-a8-fused-mv-catch-ret",
            true,
            xav_a64_dump(
                "xfn_w6p12",
                [
                    [lbl, "xfn_w6p12"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['ldr-x', 9, 28, 208],
                    [cbz, 9, "rt_unwind_return"],
                    [movz, 16, 2, 0],
                    ['str-x', 16, 28, 216],
                    ['ldr-x', 16, 9, 8],
                    ['str-x', 16, 28, 224],
                    ['ldr-x', 16, 9, 0],
                    ['str-x', 16, 28, 208],
                    ['ldp-off', 29, 16, 9, 1],
                    ['mov-rr', 31, 16],
                    ['ldr-x', 16, 9, 24],
                    [br, 16]
                ]
            )
        ],
        [
            "a64-pos-w6-catch-enter-paired-5",
            true,
            xav_a64_dump(
                "xfn_w6p19",
                [
                    [lbl, "xfn_w6p19"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 144],
                    ['stp-off', 20, 19, 29, -3],
                    ['stp-off', 22, 21, 29, -5],
                    ['stp-off', 24, 23, 29, -7],
                    ['stur-x', 25, 29, -72],
                    ['stp-d-off', 9, 8, 29, -11],
                    ['stp-d-off', 11, 10, 29, -13],
                    ['stp-d-off', 13, 12, 29, -15],
                    ['stp-d-off', 15, 14, 29, -17],
                    ['ldr-x', 1, 28, 208],
                    [cbz, 1, ".Lz"],
                    ['add-i', 2, 1, 32],
                    ['add-i12', 0, 28, 15],
                    ['add-i', 0, 0, 1952],
                    ['cmp-r', 2, 0],
                    [bcond, "cs", "rt_err_catch_depth"],
                    [b, ".Lg"],
                    [lbl, ".Lz"],
                    ['add-i12', 2, 28, 2],
                    ['add-i', 2, 2, 512],
                    [lbl, ".Lg"],
                    ['stp-off', 1, 29, 2, 0],
                    ['mov-rr', 0, 31],
                    ['adr-lbl', 16, ".Lh"],
                    ['stp-off', 0, 16, 2, 2],
                    ['str-x', 2, 28, 208],
                    [movz, 0, 7, 0],
                    [bl, "rt_b_car"],
                    ['ldr-x', 16, 28, 208],
                    ['ldr-x', 16, 16, 0],
                    ['str-x', 16, 28, 208],
                    [b, ".Ld"],
                    [lbl, ".Lh"],
                    ['ldp-off', 20, 19, 29, -3],
                    ['ldp-off', 22, 21, 29, -5],
                    ['ldp-off', 24, 23, 29, -7],
                    ['ldur-x', 25, 29, -72],
                    ['ldp-d-off', 9, 8, 29, -11],
                    ['ldp-d-off', 11, 10, 29, -13],
                    ['ldp-d-off', 13, 12, 29, -15],
                    ['ldp-d-off', 15, 14, 29, -17],
                    [lbl, ".Ld"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            )
        ],
        [
            "a64-pos-vec-sub-bitwise-ishld",
            true,
            xav_a64_dump(
                "xfn_w7p1",
                [
                    [lbl, "xfn_w7p1"],
                    ['v-sub', d2, 0, 1, 2],
                    ['v-fsub', d2, 3, 0, 1],
                    ['v-fsub', s4, 4, 2, 3],
                    ['v-and', b16, 5, 0, 1],
                    ['v-eor', b16, 6, 5, 2],
                    ['v-eor', 7, 6, 3],
                    ['dmb-ishld'],
                    [ret]
                ]
            )
        ],
        [
            "a64-pos-vec-sub-d8-save-restore",
            true,
            xav_a64_dump(
                "xfn_w7p2",
                [
                    [lbl, "xfn_w7p2"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 16],
                    ['str-q', 8, 31, 0],
                    ['v-fsub', d2, 8, 0, 1],
                    ['v-eor', 8, 8, 2],
                    ['ldr-q', 8, 31, 0],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            )
        ]
    ].

%% Negative AArch64 MIR fixtures for v-sub/v-fsub/v-and/v-eor operand validation, d8..d15 saves, and fsa-m taint.
% local
% -spec xav_a64_neg_vec_cases() -> list().
xav_a64_neg_vec_cases() ->
    [
        [
            "a64-neg-v-fsub-bad-arr",
            nil,
            xav_a64_dump("xfn_w7n1", [[lbl, "xfn_w7n1"], ['v-fsub', b16, 0, 1, 2], [ret]]),
            "invalid NEON 3-reg"
        ],
        [
            "a64-neg-v-and-bad-arr",
            nil,
            xav_a64_dump("xfn_w7n2", [[lbl, "xfn_w7n2"], ['v-and', s4, 0, 1, 2], [ret]]),
            "invalid NEON 3-reg"
        ],
        [
            "a64-neg-v-eor-bad-arr",
            nil,
            xav_a64_dump("xfn_w7n3", [[lbl, "xfn_w7n3"], ['v-eor', d2, 0, 1, 2], [ret]]),
            "invalid NEON v-eor"
        ],
        [
            "a64-neg-v-eor-4arg-bad-reg",
            nil,
            xav_a64_dump("xfn_w7n4", [[lbl, "xfn_w7n4"], ['v-eor', 32, 0, 1], [ret]]),
            "invalid NEON v-eor"
        ],
        [
            "a64-neg-v-sub-bad-reg",
            nil,
            xav_a64_dump("xfn_w7n5", [[lbl, "xfn_w7n5"], ['v-sub', d2, 32, 0, 1], [ret]]),
            "invalid NEON 3-reg"
        ],
        [
            "a64-neg-v-fsub-d8-clobber",
            nil,
            xav_a64_dump("xfn_w7n6", [[lbl, "xfn_w7n6"], ['v-fsub', d2, 8, 0, 1], [ret]]),
            "callee-saved"
        ],
        [
            "a64-neg-v-sub-d9-clobber",
            nil,
            xav_a64_dump("xfn_w7n7", [[lbl, "xfn_w7n7"], ['v-sub', s4, 9, 0, 1], [ret]]),
            "callee-saved"
        ],
        [
            "a64-neg-v-and-d10-clobber",
            nil,
            xav_a64_dump("xfn_w7n8", [[lbl, "xfn_w7n8"], ['v-and', b16, 10, 0, 1], [ret]]),
            "callee-saved"
        ],
        [
            "a64-neg-v-eor-5arg-d11-clobber",
            nil,
            xav_a64_dump("xfn_w7n9", [[lbl, "xfn_w7n9"], ['v-eor', b16, 11, 0, 1], [ret]]),
            "callee-saved"
        ],
        [
            "a64-neg-v-eor-4arg-d12-clobber",
            nil,
            xav_a64_dump("xfn_w7n10", [[lbl, "xfn_w7n10"], ['v-eor', 12, 0, 1], [ret]]),
            "callee-saved"
        ],
        [
            "a64-neg-v-eor-4arg-fsa-launder",
            nil,
            xav_a64_dump(
                "xfn_w7n11",
                [
                    [lbl, "xfn_w7n11"],
                    ['adr-lbl', 0, "xglb_secret"],
                    ['fmov-dx', 0, 0],
                    ['v-eor', 1, 0, 2],
                    ['fmov-xd', 3, 1],
                    ['str-x', 4, 3, 0],
                    [ret]
                ]
            ),
            "static code/data label"
        ]
    ].

%% Negative W7-4 fixtures (W6-A open R3): the sandbox fuel word [x28 + 328] takes only the compiler fuel tick (the
%% current fuel minus a positive immediate, stored right after its subs-i and right before its b.lt trap), so guest
%% code can neither reset nor raise its own budget nor run it past zero into a signed wraparound.
% local
% -spec xav_a64_neg_w7_fuel_cases() -> list().
xav_a64_neg_w7_fuel_cases() ->
    [
        [
            "a64-neg-w7-fuel-const-reset",
            nil,
            xav_a64_dump("xfn_w7a1", [[lbl, "xfn_w7a1"], [movz, 16, 1000, 0], ['str-x', 16, 28, 328], [ret]]),
            "sandbox fuel [x28 + 328]"
        ],
        [
            "a64-neg-w7-fuel-increment",
            nil,
            xav_a64_dump(
                "xfn_w7a2",
                [[lbl, "xfn_w7a2"], ['ldr-x', 16, 28, 328], ['add-i', 16, 16, 1000], ['str-x', 16, 28, 328], [ret]]
            ),
            "sandbox fuel [x28 + 328]"
        ],
        [
            "a64-neg-w7-fuel-noop-store",
            nil,
            xav_a64_dump("xfn_w7a3", [[lbl, "xfn_w7a3"], ['ldr-x', 16, 28, 328], ['str-x', 16, 28, 328], [ret]]),
            "sandbox fuel [x28 + 328]"
        ],
        [
            "a64-neg-w7-fuel-fp-store",
            nil,
            xav_a64_dump("xfn_w7a4", [[lbl, "xfn_w7a4"], ['str-d', 0, 28, 328], [ret]]),
            "sandbox fuel [x28 + 328]"
        ],
        [
            "a64-neg-w7-fuel-two-copies",
            nil,
            xav_a64_dump(
                "xfn_w7a5",
                [
                    [lbl, "xfn_w7a5"],
                    ['ldr-x', 16, 28, 328],
                    ['ldr-x', 17, 28, 328],
                    ['subs-i', 16, 16, 100],
                    ['str-x', 16, 28, 328],
                    [bcond, "lt", "rt_sandbox_fuel_err"],
                    ['subs-i', 17, 17, 1],
                    ['str-x', 17, 28, 328],
                    [bcond, "lt", "rt_sandbox_fuel_err"],
                    [ret]
                ]
            ),
            "sandbox fuel [x28 + 328]"
        ],
        [
            "a64-neg-w7-fuel-tc-alias-store",
            nil,
            xav_a64_dump(
                "xfn_w7a6",
                [[lbl, "xfn_w7a6"], ['add-i', 1, 28, 328], [movz, 16, 1000, 0], ['str-x', 16, 1, 0], [ret]]
            ),
            "sandbox fuel [x28 + 328]"
        ],
        [
            "a64-neg-w7-fuel-sub-zero",
            nil,
            xav_a64_dump(
                "xfn_w7a7",
                [[lbl, "xfn_w7a7"], ['ldr-x', 16, 28, 328], ['subs-i', 16, 16, 0], ['str-x', 16, 28, 328], [ret]]
            ),
            "sandbox fuel [x28 + 328]"
        ],
        [
            "a64-neg-w7-fuel-stale-across-bl",
            nil,
            xav_a64_dump(
                "xfn_w7a8",
                [
                    [lbl, "xfn_w7a8"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    ['stur-x', 19, 29, -16],
                    ['ldr-x', 19, 28, 328],
                    ['subs-i', 19, 19, 1],
                    [bl, "rt_b_cons"],
                    ['str-x', 19, 28, 328],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "sandbox fuel [x28 + 328]"
        ],
        [
            "a64-neg-w7-fuel-pair-store",
            nil,
            xav_a64_dump("xfn_w7a9", [[lbl, "xfn_w7a9"], ['stp-off', 0, 1, 28, 41], [ret]]),
            "forbidden write to private TC slot [x28 + 328]"
        ],
        [
            "a64-neg-w7-fuel-merge-forged",
            nil,
            xav_a64_dump(
                "xfn_w7a10",
                [
                    [lbl, "xfn_w7a10"],
                    ['ldr-x', 16, 28, 328],
                    [cbz, 0, ".Lw7f"],
                    [movz, 16, 9, 0],
                    [lbl, ".Lw7f"],
                    ['subs-i', 16, 16, 1],
                    ['str-x', 16, 28, 328],
                    [bcond, "lt", "rt_sandbox_fuel_err"],
                    [ret]
                ]
            ),
            "sandbox fuel [x28 + 328]"
        ],
        [
            "a64-neg-w7-fuel-sub-reg",
            nil,
            xav_a64_dump(
                "xfn_w7a11",
                [[lbl, "xfn_w7a11"], ['ldr-x', 16, 28, 328], ['sub-r', 16, 16, 1], ['str-x', 16, 28, 328], [ret]]
            ),
            "sandbox fuel [x28 + 328]"
        ],
        [
            "a64-neg-w7-fuel-fd-loop-wrap",
            nil,
            xav_a64_dump(
                "xfn_w7a12",
                [
                    [lbl, "xfn_w7a12"],
                    ['ldr-x', 16, 28, 328],
                    [lbl, ".Lw7l"],
                    ['subs-i', 16, 16, 4095],
                    [cbnz, 0, ".Lw7l"],
                    ['subs-i', 16, 16, 1],
                    ['str-x', 16, 28, 328],
                    [bcond, "lt", "rt_sandbox_fuel_err"],
                    [ret]
                ]
            ),
            "sandbox fuel [x28 + 328] written"
        ],
        [
            "a64-neg-w7-fuel-store-no-trap",
            nil,
            xav_a64_dump(
                "xfn_w7a13",
                [
                    [lbl, "xfn_w7a13"],
                    ['ldr-x', 16, 28, 328],
                    ['subs-i', 16, 16, 4095],
                    ['str-x', 16, 28, 328],
                    [ret]
                ]
            ),
            "not directly followed by the b.lt"
        ],
        [
            "a64-neg-w7-fuel-trap-bogus-label",
            nil,
            xav_a64_dump(
                "xfn_w7a14",
                [
                    [lbl, "xfn_w7a14"],
                    ['ldr-x', 16, 28, 328],
                    ['subs-i', 16, 16, 1],
                    ['str-x', 16, 28, 328],
                    [bcond, "lt", ".Lw7n"],
                    [ret],
                    [lbl, ".Lw7n"],
                    [ret]
                ]
            ),
            "not directly followed by the b.lt"
        ],
        [
            "a64-neg-w7-fuel-sub-not-adjacent",
            nil,
            xav_a64_dump(
                "xfn_w7a15",
                [
                    [lbl, "xfn_w7a15"],
                    ['ldr-x', 16, 28, 328],
                    ['subs-i', 16, 16, 1],
                    [movz, 0, 0, 0],
                    ['str-x', 16, 28, 328],
                    [bcond, "lt", "rt_sandbox_fuel_err"],
                    [ret]
                ]
            ),
            "not directly after the subs-i"
        ],
        [
            "a64-neg-w7-fuel-sub-no-flags",
            nil,
            xav_a64_dump(
                "xfn_w7a16",
                [
                    [lbl, "xfn_w7a16"],
                    ['ldr-x', 16, 28, 328],
                    ['sub-i', 16, 16, 1],
                    ['str-x', 16, 28, 328],
                    [bcond, "lt", "rt_sandbox_fuel_err"],
                    [ret]
                ]
            ),
            "sandbox fuel [x28 + 328] written"
        ],
        [
            "a64-neg-w7-fuel-trap-not-lt",
            nil,
            xav_a64_dump(
                "xfn_w7a17",
                [
                    [lbl, "xfn_w7a17"],
                    ['ldr-x', 16, 28, 328],
                    ['subs-i', 16, 16, 1],
                    ['str-x', 16, 28, 328],
                    [bcond, "le", "rt_sandbox_fuel_err"],
                    [ret]
                ]
            ),
            "not directly followed by the b.lt"
        ]
    ].

%% Negative W7-4 fixtures (closure environments, the AArch64 X8 port): a function that reads x9 on entry (its closure
%% environment, an inter-procedural summary) is never entered by a direct, conditional or rt_tail_guard transfer with a
%% forged x9 (since W9-3 such a transfer is refused unless it is the reader's own, keeping its entry x9).
% local
% -spec xav_a64_neg_w7_env_cases() -> list().
xav_a64_neg_w7_env_cases() ->
    [
        [
            "a64-neg-w7-env-direct-tail",
            nil,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    ["xfn_w7e20", 0, 32, true, [[lbl, "xfn_w7e20"], [movz, 9, 4096, 0], [b, "xfn_lam_w7e20"]]],
                    [
                        "xfn_lam_w7e20",
                        0,
                        32,
                        true,
                        [
                            [lbl, "xfn_lam_w7e20"],
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            ['ldur-x', 0, 9, 36],
                            ['and-bm', 17, 0, 0, 2],
                            ['cmp-i', 17, 4],
                            [bcond, "ne", ".Lx"],
                            ['mov-rr', 9, 0],
                            ['ldur-x', 16, 0, 4],
                            [blr, 16],
                            [lbl, ".Lx"],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ]
                ]
            ],
            "reads x9 as its closure environment"
        ],
        [
            "a64-neg-w7-env-direct-call",
            nil,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    [
                        "xfn_w7e21",
                        0,
                        32,
                        true,
                        [
                            [lbl, "xfn_w7e21"],
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            ['add-i', 9, 0, 64],
                            [bl, "xfn_lam_w7e21"],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ],
                    [
                        "xfn_lam_w7e21",
                        0,
                        32,
                        true,
                        [
                            [lbl, "xfn_lam_w7e21"],
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            ['ldur-x', 0, 9, 36],
                            ['and-bm', 17, 0, 0, 2],
                            ['cmp-i', 17, 4],
                            [bcond, "ne", ".Lx"],
                            ['mov-rr', 9, 0],
                            ['ldur-x', 16, 0, 4],
                            [blr, 16],
                            [lbl, ".Lx"],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ]
                ]
            ],
            "reads x9 as its closure environment"
        ],
        [
            "a64-neg-w7-env-cond-tail",
            nil,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    [
                        "xfn_w7e22",
                        0,
                        32,
                        true,
                        [[lbl, "xfn_w7e22"], [movz, 9, 4096, 0], [cbz, 0, "xfn_lam_w7e22"], [ret]]
                    ],
                    [
                        "xfn_lam_w7e22",
                        0,
                        32,
                        true,
                        [
                            [lbl, "xfn_lam_w7e22"],
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            ['ldur-x', 0, 9, 36],
                            ['and-bm', 17, 0, 0, 2],
                            ['cmp-i', 17, 4],
                            [bcond, "ne", ".Lx"],
                            ['mov-rr', 9, 0],
                            ['ldur-x', 16, 0, 4],
                            [blr, 16],
                            [lbl, ".Lx"],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ]
                ]
            ],
            "reads x9 as its closure environment"
        ],
        [
            "a64-neg-w7-env-tailguard-entry",
            nil,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    [
                        "xfn_w7e23",
                        0,
                        32,
                        true,
                        [
                            [lbl, "xfn_w7e23"],
                            [movz, 9, 4096, 0],
                            ['adr-lbl', 10, "xfn_lam_w7e23"],
                            [movz, 11, 1, 0],
                            [b, "rt_tail_guard"]
                        ]
                    ],
                    [
                        "xfn_lam_w7e23",
                        0,
                        32,
                        true,
                        [
                            [lbl, "xfn_lam_w7e23"],
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            ['ldur-x', 0, 9, 36],
                            ['and-bm', 17, 0, 0, 2],
                            ['cmp-i', 17, 4],
                            [bcond, "ne", ".Lx"],
                            ['mov-rr', 9, 0],
                            ['ldur-x', 16, 0, 4],
                            [blr, 16],
                            [lbl, ".Lx"],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ]
                ]
            ],
            "rt_tail_guard target x10"
        ],
        [
            "a64-neg-w7-env-forward",
            nil,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    ["xfn_w7e24", 0, 32, true, [[lbl, "xfn_w7e24"], [movz, 9, 4096, 0], [b, "xfn_w7e24f"]]],
                    ["xfn_w7e24f", 0, 32, true, [[lbl, "xfn_w7e24f"], [b, "xfn_lam_w7e24"]]],
                    [
                        "xfn_lam_w7e24",
                        0,
                        32,
                        true,
                        [
                            [lbl, "xfn_lam_w7e24"],
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            ['ldur-x', 0, 9, 36],
                            ['and-bm', 17, 0, 0, 2],
                            ['cmp-i', 17, 4],
                            [bcond, "ne", ".Lx"],
                            ['mov-rr', 9, 0],
                            ['ldur-x', 16, 0, 4],
                            [blr, 16],
                            [lbl, ".Lx"],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ]
                ]
            ],
            "reads x9 as its closure environment"
        ],
        [
            "a64-neg-w7-env-spill-reload-read",
            nil,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    ["xfn_w7e25", 0, 32, true, [[lbl, "xfn_w7e25"], [movz, 9, 4096, 0], [b, "xfn_lam_w7e25"]]],
                    [
                        "xfn_lam_w7e25",
                        0,
                        48,
                        true,
                        [
                            [lbl, "xfn_lam_w7e25"],
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            ['sub-i', 31, 31, 32],
                            ['stur-x', 9, 29, -16],
                            ['ldur-x', 9, 29, -16],
                            ['ldur-x', 0, 9, 36],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ]
                ]
            ],
            "reads x9 as its closure environment"
        ],
        [
            "a64-neg-w7-env-spill-w-read",
            nil,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    ["xfn_w7e26", 0, 32, true, [[lbl, "xfn_w7e26"], [movz, 9, 4096, 0], [b, "xfn_lam_w7e26"]]],
                    [
                        "xfn_lam_w7e26",
                        0,
                        48,
                        true,
                        [
                            [lbl, "xfn_lam_w7e26"],
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            ['sub-i', 31, 31, 32],
                            ['stur-x', 9, 29, -16],
                            ['ldur-w', 0, 29, -16],
                            ['ldur-x', 9, 29, -16],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ]
                ]
            ],
            "reads x9 as its closure environment"
        ],
        [
            "a64-neg-w7-env-spill-alias-read",
            nil,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    ["xfn_w7e27", 0, 32, true, [[lbl, "xfn_w7e27"], [movz, 9, 4096, 0], [b, "xfn_lam_w7e27"]]],
                    [
                        "xfn_lam_w7e27",
                        0,
                        48,
                        true,
                        [
                            [lbl, "xfn_lam_w7e27"],
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            ['sub-i', 31, 31, 32],
                            ['sub-i', 1, 29, 16],
                            ['stur-x', 9, 29, -16],
                            ['ldr-x', 0, 1, 0],
                            ['ldur-x', 9, 29, -16],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ]
                ]
            ],
            "reads x9 as its closure environment"
        ],
        [
            "a64-neg-w7-env-spill-tailguard",
            nil,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    ["xfn_w7e28", 0, 32, true, [[lbl, "xfn_w7e28"], [movz, 9, 4096, 0], [b, "xfn_w7e28_fwd"]]],
                    [
                        "xfn_w7e28_fwd",
                        0,
                        48,
                        true,
                        [
                            [lbl, "xfn_w7e28_fwd"],
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            ['sub-i', 31, 31, 32],
                            ['adr-lbl', 10, "xfn_lam_w7e28"],
                            ['stur-x', 9, 29, -16],
                            ['ldur-x', 9, 29, -16],
                            [movz, 11, 1, 0],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [b, "rt_tail_guard"]
                        ]
                    ],
                    ["xfn_lam_w7e28", 0, 32, true, [[lbl, "xfn_lam_w7e28"], ['ldur-x', 0, 9, 36], [ret]]]
                ]
            ],
            "reads x9 as its closure environment"
        ]
    ].

%% Positive W7-4 fixtures: the compiler fuel tick at an entry, at a loop header, through a copy and through an exact
%% TC pointer copy, and closure bodies re-entering themselves with their unmodified entry x9 (Tier A and Tier B).
% local
% -spec xav_a64_w7_fuel_pos_cases() -> list().
xav_a64_w7_fuel_pos_cases() ->
    [
        [
            "a64-pos-w7-fuel-entry-tick",
            true,
            xav_a64_dump(
                "xfn_w7ap1",
                [
                    [lbl, "xfn_w7ap1"],
                    ['ldr-x', 16, 28, 328],
                    ['subs-i', 16, 16, 1],
                    ['str-x', 16, 28, 328],
                    [bcond, "lt", "rt_sandbox_fuel_err"],
                    [ret]
                ]
            )
        ],
        [
            "a64-pos-w7-fuel-loop-tick",
            true,
            xav_a64_dump(
                "xfn_w7ap2",
                [
                    [lbl, "xfn_w7ap2"],
                    [movz, 0, 0, 0],
                    [lbl, ".Lw7h"],
                    ['ldr-x', 16, 28, 328],
                    ['subs-i', 16, 16, 1],
                    ['str-x', 16, 28, 328],
                    [bcond, "lt", "rt_sandbox_fuel_err"],
                    ['add-i', 0, 0, 8],
                    ['cmp-i', 0, 80],
                    [bcond, "lt", ".Lw7h"],
                    [ret]
                ]
            )
        ],
        [
            "a64-pos-w7-fuel-copy-tick",
            true,
            xav_a64_dump(
                "xfn_w7ap3",
                [
                    [lbl, "xfn_w7ap3"],
                    ['ldr-x', 16, 28, 328],
                    ['mov-rr', 17, 16],
                    ['subs-i', 17, 17, 4],
                    ['str-x', 17, 28, 328],
                    [bcond, "lt", "rt_sandbox_fuel_err"],
                    [ret]
                ]
            )
        ],
        [
            "a64-pos-w7-fuel-tc-alias-tick",
            true,
            xav_a64_dump(
                "xfn_w7ap4",
                [
                    [lbl, "xfn_w7ap4"],
                    ['add-i', 1, 28, 320],
                    ['ldr-x', 16, 1, 8],
                    ['subs-i', 16, 16, 1],
                    ['str-x', 16, 1, 8],
                    [bcond, "lt", "rt_sandbox_fuel_err"],
                    [ret]
                ]
            )
        ],
        [
            "a64-pos-w7-env-self-tail",
            true,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    [
                        "xfn_lam_w7ap5",
                        0,
                        32,
                        true,
                        [
                            [lbl, "xfn_lam_w7ap5"],
                            ['ldur-x', 0, 9, 36],
                            [cbz, 0, ".Lq"],
                            [b, "xfn_lam_w7ap5"],
                            [lbl, ".Lq"],
                            [ret]
                        ]
                    ]
                ]
            ]
        ],
        [
            "a64-pos-w9-env-self-call",
            true,
            xav_a64_w87_call(
                "xfn_w7ap6",
                [
                    ['adr-lbl', 0, "xfn_lam_w7ap6"],
                    [movz, 1, 8, 0],
                    [movz, 2, 1, 0],
                    [movz, 3, 7, 0],
                    [bl, "rt_alloc_clo"]
                ],
                [
                    [
                        "xfn_lam_w7ap6",
                        0,
                        32,
                        true,
                        [
                            [lbl, "xfn_lam_w7ap6"],
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            ['ldur-x', 0, 9, 36],
                            [cbz, 0, ".Lq"],
                            [bl, "xfn_lam_w7ap6"],
                            [lbl, ".Lq"],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ]
                ]
            )
        ],
        [
            "a64-pos-w7-env-spill-slowpath",
            true,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    ["xfn_w7ap7", 0, 32, true, [[lbl, "xfn_w7ap7"], [movz, 9, 4096, 0], [b, "xfn_w7ap7_callee"]]],
                    [
                        "xfn_w7ap7_callee",
                        0,
                        48,
                        true,
                        [
                            [lbl, "xfn_w7ap7_callee"],
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            ['sub-i', 31, 31, 32],
                            ['stur-x', 9, 29, -16],
                            [movz, 0, 24, 0],
                            [bl, "rt_alloc"],
                            ['ldur-x', 9, 29, -16],
                            [movz, 0, 0, 0],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Negative W8-1 fixtures: a blr / br / rt_tail_guard closure transfer passes the very closure its code word came from
%% as the environment x9 (two guarded closures, a swapped or stale environment), a root entrypoint never reads x9, and
%% a cold fuel trap stub only calls or branches to rt_sandbox_fuel_err.
% local
% -spec xav_a64_neg_w8_cases() -> list().
xav_a64_neg_w8_cases() ->
    [
        [
            "a64-neg-w8-mixed-blr",
            nil,
            xav_a64_dump(
                "xfn_w8a1",
                [
                    [lbl, "xfn_w8a1"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['and-bm', 17, 0, 0, 2],
                    ['cmp-i', 17, 4],
                    [bcond, "ne", ".Lx"],
                    ['and-bm', 17, 1, 0, 2],
                    ['cmp-i', 17, 4],
                    [bcond, "ne", ".Lx"],
                    ['ldur-x', 16, 0, 4],
                    ['mov-rr', 9, 1],
                    [blr, 16],
                    [lbl, ".Lx"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "mixed closure code word and environment"
        ],
        [
            "a64-neg-w8-mixed-br",
            nil,
            xav_a64_dump(
                "xfn_w8a2",
                [
                    [lbl, "xfn_w8a2"],
                    ['and-bm', 17, 0, 0, 2],
                    ['cmp-i', 17, 4],
                    [bcond, "ne", ".Lx"],
                    ['and-bm', 17, 1, 0, 2],
                    ['cmp-i', 17, 4],
                    [bcond, "ne", ".Lx"],
                    ['ldur-x', 16, 0, 4],
                    ['mov-rr', 9, 1],
                    [br, 16],
                    [lbl, ".Lx"],
                    [ret]
                ]
            ),
            "mixed closure code word and environment"
        ],
        [
            "a64-neg-w8-mixed-tailguard",
            nil,
            xav_a64_dump(
                "xfn_w8a3",
                [
                    [lbl, "xfn_w8a3"],
                    ['and-bm', 17, 0, 0, 2],
                    ['cmp-i', 17, 4],
                    [bcond, "ne", ".Lx"],
                    ['and-bm', 17, 1, 0, 2],
                    ['cmp-i', 17, 4],
                    [bcond, "ne", ".Lx"],
                    ['ldur-x', 10, 0, 4],
                    ['mov-rr', 9, 1],
                    [movz, 11, 1, 0],
                    [b, "rt_tail_guard"],
                    [lbl, ".Lx"],
                    [ret]
                ]
            ),
            "rt_tail_guard through x10 with the code word of a guarded closure other than the closure environment x9"
        ],
        [
            "a64-neg-w8-env-swap-after-load",
            nil,
            xav_a64_dump(
                "xfn_w8a4",
                [
                    [lbl, "xfn_w8a4"],
                    ['and-bm', 17, 0, 0, 2],
                    ['cmp-i', 17, 4],
                    [bcond, "ne", ".Lx"],
                    ['and-bm', 17, 1, 0, 2],
                    ['cmp-i', 17, 4],
                    [bcond, "ne", ".Lx"],
                    ['mov-rr', 9, 0],
                    ['ldur-x', 16, 9, 4],
                    ['mov-rr', 9, 1],
                    [br, 16],
                    [lbl, ".Lx"],
                    [ret]
                ]
            ),
            "mixed closure code word and environment"
        ],
        [
            "a64-neg-w8-stale-env-copy",
            nil,
            xav_a64_dump(
                "xfn_w8a5",
                [
                    [lbl, "xfn_w8a5"],
                    ['and-bm', 17, 0, 0, 2],
                    ['cmp-i', 17, 4],
                    [bcond, "ne", ".Lx"],
                    ['and-bm', 17, 1, 0, 2],
                    ['cmp-i', 17, 4],
                    [bcond, "ne", ".Lx"],
                    ['mov-rr', 9, 0],
                    ['mov-rr', 2, 9],
                    ['mov-rr', 9, 1],
                    ['ldur-x', 16, 2, 4],
                    [br, 16],
                    [lbl, ".Lx"],
                    [ret]
                ]
            ),
            "mixed closure code word and environment"
        ],
        [
            "a64-neg-w8-root-reads-x9",
            nil,
            xav_a64_dump("xfn_w8a6", [[lbl, "xfn_w8a6"], ['ldur-x', 0, 9, 36], [ret]]),
            "root entrypoint reads x9 as its closure environment"
        ],
        [
            "a64-neg-w8-root-forward",
            nil,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    ["xfn_w8a7", 0, 32, true, [[lbl, "xfn_w8a7"], [b, "xfn_lam_w8a7"]]],
                    ["xfn_lam_w8a7", 0, 32, true, [[lbl, "xfn_lam_w8a7"], ['ldur-x', 0, 9, 36], [ret]]]
                ]
            ],
            "xfn_w8a7@1: function xfn_lam_w8a7 reads x9 as its closure environment but is entered directly"
        ],
        [
            "a64-neg-w8-root-top-init",
            nil,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    ["xfn___air_top_init", 0, 32, true, [[lbl, "xfn___air_top_init"], ['ldur-x', 0, 9, 36], [ret]]],
                    [
                        "xfn_w8a8",
                        0,
                        32,
                        true,
                        [
                            [lbl, "xfn_w8a8"],
                            ['and-bm', 17, 0, 0, 2],
                            ['cmp-i', 17, 4],
                            [bcond, "ne", ".Lx"],
                            ['mov-rr', 9, 0],
                            [b, "xfn___air_top_init"],
                            [lbl, ".Lx"],
                            [ret]
                        ]
                    ]
                ]
            ],
            "root entrypoint reads x9 as its closure environment"
        ],
        [
            "a64-neg-w8-fuel-stub-branch-back",
            nil,
            xav_a64_dump(
                "xfn_w8a9",
                [
                    [lbl, "xfn_w8a9"],
                    [movz, 0, 0, 0],
                    [lbl, ".Lw8h"],
                    ['ldr-x', 16, 28, 328],
                    ['subs-i', 16, 16, 1],
                    ['str-x', 16, 28, 328],
                    [bcond, "lt", ".Lsbf_w8"],
                    ['add-i', 0, 0, 8],
                    ['cmp-i', 0, 80],
                    [bcond, "lt", ".Lw8h"],
                    [ret],
                    [lbl, ".Lsbf_w8"],
                    [b, ".Lw8h"]
                ]
            ),
            "not directly followed by the b.lt"
        ],
        [
            "a64-neg-w8-fuel-stub-cond-back",
            nil,
            xav_a64_dump(
                "xfn_w8a10",
                [
                    [lbl, "xfn_w8a10"],
                    [movz, 0, 0, 0],
                    [lbl, ".Lw8h"],
                    ['ldr-x', 16, 28, 328],
                    ['subs-i', 16, 16, 1],
                    ['str-x', 16, 28, 328],
                    [bcond, "lt", ".Lsbf_w8"],
                    ['add-i', 0, 0, 8],
                    ['cmp-i', 0, 80],
                    [bcond, "lt", ".Lw8h"],
                    [ret],
                    [lbl, ".Lsbf_w8"],
                    [cbz, 0, ".Lw8h"],
                    [bl, "rt_sandbox_fuel_err"],
                    [brk, 0]
                ]
            ),
            "not directly followed by the b.lt"
        ]
    ].

%% Negative W8-1 review R2 fixtures: a closure body that branches back to its entry with a forged x9, environment
%% readers without a verified producer (a dead lambda stub, a reader-only cycle), csel or a CFG join putting another
%% guarded closure in x9, and a cold fuel trap stub behind two labels.
% local
% -spec xav_a64_neg_w8r2_cases() -> list().
xav_a64_neg_w8r2_cases() ->
    [
        [
            "a64-neg-w8-self-branch-env",
            nil,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    [
                        "xfn_w8a11",
                        0,
                        32,
                        true,
                        [
                            [lbl, "xfn_w8a11"],
                            ['and-bm', 17, 0, 0, 2],
                            ['cmp-i', 17, 4],
                            [bcond, "ne", ".Lx"],
                            ['mov-rr', 9, 0],
                            ['ldur-x', 16, 0, 4],
                            [br, 16],
                            [lbl, ".Lx"],
                            [ret]
                        ]
                    ],
                    [
                        "xfn_w8a11f",
                        0,
                        32,
                        true,
                        [
                            [lbl, "xfn_w8a11f"],
                            ['ldur-x', 0, 9, 36],
                            [cbz, 0, ".Lq"],
                            [movz, 9, 4096, 0],
                            [b, "xfn_w8a11f"],
                            [lbl, ".Lq"],
                            [ret]
                        ]
                    ]
                ]
            ],
            "branch back to the entry of a function that reads x9"
        ],
        [
            "a64-neg-w8-dead-lambda-stub",
            nil,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    ["xfn_w8a12", 0, 32, true, [[lbl, "xfn_w8a12"], ['ldur-x', 0, 9, 36], [ret]]],
                    ["xfn_lam_w8a12", 0, 32, true, [[lbl, "xfn_lam_w8a12"], [b, "xfn_w8a12"]]]
                ]
            ],
            "root entrypoint reads x9 as its closure environment"
        ],
        [
            "a64-neg-w8-mutual-recursion",
            nil,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    [
                        "xfn_w8a13a",
                        0,
                        32,
                        true,
                        [[lbl, "xfn_w8a13a"], ['ldur-x', 0, 9, 36], ['adr-lbl', 1, "xfn_w8a13b"], [ret]]
                    ],
                    [
                        "xfn_w8a13b",
                        0,
                        32,
                        true,
                        [[lbl, "xfn_w8a13b"], ['ldur-x', 0, 9, 36], ['adr-lbl', 1, "xfn_w8a13a"], [ret]]
                    ]
                ]
            ],
            "root entrypoint reads x9 as its closure environment"
        ],
        [
            "a64-neg-w8-csel-env",
            nil,
            xav_a64_dump(
                "xfn_w8a14",
                [
                    [lbl, "xfn_w8a14"],
                    ['and-bm', 17, 0, 0, 2],
                    ['cmp-i', 17, 4],
                    [bcond, "ne", ".Lx"],
                    ['and-bm', 17, 1, 0, 2],
                    ['cmp-i', 17, 4],
                    [bcond, "ne", ".Lx"],
                    ['mov-rr', 9, 0],
                    ['ldur-x', 16, 9, 4],
                    ['cmp-i', 2, 0],
                    [csel, 9, 0, 1, "eq"],
                    [br, 16],
                    [lbl, ".Lx"],
                    [ret]
                ]
            ),
            "closure environment"
        ],
        [
            "a64-neg-w8-merge-env",
            nil,
            xav_a64_dump(
                "xfn_w8a15",
                [
                    [lbl, "xfn_w8a15"],
                    ['and-bm', 17, 0, 0, 2],
                    ['cmp-i', 17, 4],
                    [bcond, "ne", ".Lx"],
                    ['and-bm', 17, 1, 0, 2],
                    ['cmp-i', 17, 4],
                    [bcond, "ne", ".Lx"],
                    [cbz, 2, ".La"],
                    ['mov-rr', 9, 0],
                    [b, ".Lb"],
                    [lbl, ".La"],
                    ['mov-rr', 9, 1],
                    [lbl, ".Lb"],
                    ['ldur-x', 16, 0, 4],
                    [br, 16],
                    [lbl, ".Lx"],
                    [ret]
                ]
            ),
            "mixed closure code word and environment"
        ],
        [
            "a64-neg-w8-fuel-stub-label-chain",
            nil,
            xav_a64_dump(
                "xfn_w8a16",
                [
                    [lbl, "xfn_w8a16"],
                    [movz, 0, 0, 0],
                    [lbl, ".Lw8h"],
                    ['ldr-x', 16, 28, 328],
                    ['subs-i', 16, 16, 1],
                    ['str-x', 16, 28, 328],
                    [bcond, "lt", ".Lsbf_w8"],
                    ['add-i', 0, 0, 8],
                    ['cmp-i', 0, 80],
                    [bcond, "lt", ".Lw8h"],
                    [ret],
                    [lbl, ".Lsbf_w8"],
                    [lbl, ".Lsbf2_w8"],
                    [b, ".Lw8h"]
                ]
            ),
            "not directly followed by the b.lt"
        ]
    ].

%% Positive W8-1 fixtures: closure transfers whose environment x9 is the closure the code word came from (copied
%% before the load, loaded through x9 itself, one of two guarded closures, through rt_tail_guard), and a dead closure
%% body that reads x9 (no root entrypoint).
% local
% -spec xav_a64_w8_pos_cases() -> list().
xav_a64_w8_pos_cases() ->
    [
        [
            "a64-pos-w8-copy-then-load",
            true,
            xav_a64_dump(
                "xfn_w8ap1",
                [
                    [lbl, "xfn_w8ap1"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['and-bm', 17, 0, 0, 2],
                    ['cmp-i', 17, 4],
                    [bcond, "ne", ".Lx"],
                    ['and-bm', 17, 1, 0, 2],
                    ['cmp-i', 17, 4],
                    [bcond, "ne", ".Lx"],
                    ['mov-rr', 9, 1],
                    ['ldur-x', 16, 1, 4],
                    [blr, 16],
                    [lbl, ".Lx"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            )
        ],
        [
            "a64-pos-w8-load-via-x9",
            true,
            xav_a64_dump(
                "xfn_w8ap2",
                [
                    [lbl, "xfn_w8ap2"],
                    ['and-bm', 17, 0, 0, 2],
                    ['cmp-i', 17, 4],
                    [bcond, "ne", ".Lx"],
                    ['and-bm', 17, 1, 0, 2],
                    ['cmp-i', 17, 4],
                    [bcond, "ne", ".Lx"],
                    ['mov-rr', 9, 0],
                    ['ldur-x', 16, 9, 4],
                    [br, 16],
                    [lbl, ".Lx"],
                    [ret]
                ]
            )
        ],
        [
            "a64-pos-w8-tailguard-env",
            true,
            xav_a64_dump(
                "xfn_w8ap3",
                [
                    [lbl, "xfn_w8ap3"],
                    ['and-bm', 17, 0, 0, 2],
                    ['cmp-i', 17, 4],
                    [bcond, "ne", ".Lx"],
                    ['and-bm', 17, 1, 0, 2],
                    ['cmp-i', 17, 4],
                    [bcond, "ne", ".Lx"],
                    ['mov-rr', 9, 1],
                    ['ldur-x', 10, 1, 4],
                    [movz, 11, 1, 0],
                    [b, "rt_tail_guard"],
                    [lbl, ".Lx"],
                    [ret]
                ]
            )
        ],
        [
            "a64-pos-w8-dead-lambda-reader",
            true,
            xav_a64_dump("xfn_lam_w8ap4", [[lbl, "xfn_lam_w8ap4"], ['ldur-x', 0, 9, 36], [ret]])
        ]
    ].

%% Build a W8-7 AArch64 fixture: function `fname` running `pre` (which leaves a closure in x0), then the guarded closure
%% call through x0's code word with x0 as the environment x9, plus the extra function entries `more`.
% local
% -spec xav_a64_w87_call(string(), list(), list()) -> list().
xav_a64_w87_call(Fname, Pre, More) ->
    [
        'xa-air-a64-mir-dump',
        "a64-test",
        nil,
        nil,
        al_cons([
            Fname,
            0,
            32,
            true,
            ([[lbl, Fname], ['stp-pre', 29, 30, 31, -2], ['mov-rr', 29, 31]] ++ (Pre ++ [
                ['and-bm', 17, 0, 0, 2],
                ['cmp-i', 17, 4],
                [bcond, "ne", ".Lx"],
                ['ldur-x', 17, 0, 12],
                ['cmp-i', 17, 1],
                [bcond, "ne", ".Lx"],
                ['mov-rr', 9, 0],
                ['ldur-x', 16, 0, 4],
                [blr, 16],
                [lbl, ".Lx"],
                ['mov-rr', 31, 29],
                ['ldp-post', 29, 30, 31, 2],
                [ret]
            ]))
        ], More)
    ].

%% A one-instruction-body AArch64 closure body `fname` reading its first captured slot `[x9 + 36]`.
% local
% -spec xav_a64_w87_reader(string()) -> list().
xav_a64_w87_reader(Fname) ->
    [Fname, 0, 32, true, [[lbl, Fname], ['ldur-x', 0, 9, 36], [ret]]].

%% Negative W8-7 fixtures: a static closure record (40 bytes, no captured slot) never reaches a closure body that reads
%% its captured values from x9 (its own code word, rt_call_clo, another function, a direct, rt_tail_guard or back-edge
%% transfer, a frame spill), and a same-unit record (or, in Tier B, any record) names a function of the dump.
% local
% -spec xav_a64_neg_w87_cases() -> list().
xav_a64_neg_w87_cases() ->
    [
        [
            "a64-neg-w87-sclo-codeword-call",
            nil,
            xav_a64_w87_call(
                "xfn_w87a1",
                [['adr-lbl-add', 0, "xclo_lam_t_8751", 4]],
                [xav_a64_w87_reader("xfn_lam_8751")]
            ),
            "xfn_w87a1: static closure record xclo_lam_t_8751 materialized for xfn_lam_8751, which reads x9"
        ],
        [
            "a64-neg-w87-sclo-callclo",
            nil,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    [
                        "xfn_w87a2",
                        0,
                        32,
                        true,
                        [
                            [lbl, "xfn_w87a2"],
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            ['adr-lbl-add', 0, "xclo_lam_f4_8752", 4],
                            [movz, 1, 0, 0],
                            [bl, "rt_call_clo"],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ],
                    xav_a64_w87_reader("xfn_lam_8752")
                ]
            ],
            "xfn_w87a2: static closure record xclo_lam_f4_8752 materialized for xfn_lam_8752, which reads x9"
        ],
        [
            "a64-neg-w87-sclo-pass-value",
            nil,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    [
                        "xfn_w87a3",
                        0,
                        32,
                        true,
                        [[lbl, "xfn_w87a3"], ['adr-lbl-add', 0, "xclo_lam_t_8753", 4], [b, "xfn_w87a3b"]]
                    ],
                    al_nth(0, al_nth(4, xav_a64_w87_call("xfn_w87a3b", nil, nil))),
                    xav_a64_w87_reader("xfn_lam_8753")
                ]
            ],
            "xfn_w87a3: static closure record xclo_lam_t_8753 materialized for xfn_lam_8753, which reads x9"
        ],
        [
            "a64-neg-w87-sclo-direct-env",
            nil,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    [
                        "xfn_w87a4",
                        0,
                        32,
                        true,
                        [
                            [lbl, "xfn_w87a4"],
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            ['adr-lbl-add', 0, "xclo_w87a4", 4],
                            ['and-bm', 17, 0, 0, 2],
                            ['cmp-i', 17, 4],
                            [bcond, "ne", ".Lx"],
                            ['mov-rr', 9, 0],
                            [bl, "xfn_lam_8754"],
                            [lbl, ".Lx"],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ],
                    xav_a64_w87_reader("xfn_lam_8754")
                ]
            ],
            "xfn_w87a4@8: function xfn_lam_8754 reads x9 as its closure environment but is entered with a static closure record in x9"
        ],
        [
            "a64-neg-w87-sclo-tailguard-entry",
            nil,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    [
                        "xfn_w87a5",
                        0,
                        32,
                        true,
                        [
                            [lbl, "xfn_w87a5"],
                            ['adr-lbl-add', 0, "xclo_w87a5", 4],
                            ['and-bm', 17, 0, 0, 2],
                            ['cmp-i', 17, 4],
                            [bcond, "ne", ".Lx"],
                            ['mov-rr', 9, 0],
                            ['adr-lbl', 10, "xfn_lam_8755"],
                            [movz, 11, 1, 0],
                            [b, "rt_tail_guard"],
                            [lbl, ".Lx"],
                            [ret]
                        ]
                    ],
                    xav_a64_w87_reader("xfn_lam_8755")
                ]
            ],
            "xfn_w87a5@8: rt_tail_guard target x10 is not a verified closure code word or function entry"
        ],
        [
            "a64-neg-w87-sclo-back-edge",
            nil,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    al_nth(0, al_nth(4, xav_a64_w87_call("xfn_w87a6", nil, nil))),
                    [
                        "xfn_w87a6p",
                        0,
                        32,
                        true,
                        [
                            [lbl, "xfn_w87a6p"],
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            ['and-bm', 17, 0, 0, 2],
                            ['cmp-i', 17, 4],
                            [bcond, "ne", ".Ly"],
                            ['mov-rr', 9, 0],
                            ['ldur-x', 16, 0, 4],
                            [blr, 16],
                            [lbl, ".Ly"],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ],
                    [
                        "xfn_lam_8756",
                        0,
                        32,
                        true,
                        [
                            [lbl, "xfn_lam_8756"],
                            ['ldur-x', 0, 9, 36],
                            [cbz, 0, ".Lq"],
                            ['adr-lbl-add', 9, "xclo_w87a6", 4],
                            ['and-bm', 17, 9, 0, 2],
                            ['cmp-i', 17, 4],
                            [bcond, "ne", ".Lq"],
                            [b, "xfn_lam_8756"],
                            [lbl, ".Lq"],
                            [ret]
                        ]
                    ]
                ]
            ],
            "xfn_lam_8756@7: branch back to the entry of a function that reads x9 as its closure environment with an x9 that is not a guarded closure (or is a static closure record)"
        ],
        [
            "a64-neg-w87-sclo-spill-env",
            nil,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    [
                        "xfn_w87a7",
                        0,
                        32,
                        true,
                        [
                            [lbl, "xfn_w87a7"],
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            ['sub-i', 31, 31, 16],
                            ['adr-lbl-add', 0, "xclo_w87a7", 4],
                            ['stur-x', 0, 29, -16],
                            ['ldur-x', 9, 29, -16],
                            ['and-bm', 17, 9, 0, 2],
                            ['cmp-i', 17, 4],
                            [bcond, "ne", ".Lx"],
                            [bl, "xfn_lam_8757"],
                            [lbl, ".Lx"],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ],
                    xav_a64_w87_reader("xfn_lam_8757")
                ]
            ],
            "xfn_w87a7@10: function xfn_lam_8757 reads x9 as its closure environment but is entered with a static closure record in x9"
        ],
        [
            "a64-neg-w87-sclo-undefined",
            nil,
            xav_a64_w87_call("xfn_w87a8", [['adr-lbl-add', 0, "xclo_lam_t_8758", 4]], nil),
            "xfn_w87a8: static closure record xclo_lam_t_8758 of a function this dump does not define"
        ],
        [
            "a64-neg-w87-sclo-objpfx-lambda",
            nil,
            xav_a64_dump(
                "xfn_w87a9",
                [[lbl, "xfn_w87a9"], ['adr-lbl-add', 0, "o5a1_xclo_lam_f2_8759", 4], [ret]]
            ),
            "xfn_w87a9: static closure record o5a1_xclo_lam_f2_8759 of a function this dump does not define"
        ],
        [
            "a64-neg-w87-sclo-toplevel-reader",
            nil,
            xav_a64_w87_call(
                "xfn_w87a10",
                [['adr-lbl-add', 0, "xclo_w87a10r", 4]],
                [
                    xav_a64_w87_reader("xfn_w87a10r"),
                    [
                        "xfn_w87a10p",
                        0,
                        32,
                        true,
                        [
                            [lbl, "xfn_w87a10p"],
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            ['and-bm', 17, 0, 0, 2],
                            ['cmp-i', 17, 4],
                            [bcond, "ne", ".Ly"],
                            ['mov-rr', 9, 0],
                            [bl, "xfn_w87a10r"],
                            [lbl, ".Ly"],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ]
                ]
            ),
            "xfn_w87a10: static closure record xclo_w87a10r materialized for xfn_w87a10r, which reads x9"
        ],
        [
            "a64-neg-w87-sclo-forwarding-reader",
            nil,
            xav_a64_w87_call(
                "xfn_w87a11",
                [['adr-lbl-add', 0, "xclo_lam_t_8760", 4]],
                [
                    ["xfn_lam_8760", 0, 32, true, [[lbl, "xfn_lam_8760"], [b, "xfn_lam_8761"]]],
                    xav_a64_w87_reader("xfn_lam_8761")
                ]
            ),
            "xfn_w87a11: static closure record xclo_lam_t_8760 materialized for xfn_lam_8760, which reads x9"
        ],
        [
            "a64-neg-w87-sclo-cross-unit-tier-b",
            true,
            xav_a64_dump("xfn_w87a12", [[lbl, "xfn_w87a12"], ['adr-lbl-add', 0, "xclo:w87ext", 4], [ret]]),
            "xfn_w87a12: static closure record xclo:w87ext of a function this dump does not define"
        ],
        [
            "a64-neg-r85-ext-xfn-colon-reader",
            nil,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    ["xfn:r85g1", 0, 32, true, [[lbl, "xfn:r85g1"], ['adr-lbl', 11, "xfn:r85e1"], [ret]]],
                    xav_a64_w87_reader("xfn:r85e1")
                ]
            ],
            "xfn:r85e1: externally callable entry reads x9 as its closure environment on entry; another unit can enter it without a verified environment"
        ],
        [
            "a64-neg-r85-ext-objpfx-reader",
            nil,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    ["o5a1_xfn_r85g2", 0, 32, true, [[lbl, "o5a1_xfn_r85g2"], ['adr-lbl', 11, "o5a1_xfn_r85e2"], [ret]]],
                    xav_a64_w87_reader("o5a1_xfn_r85e2")
                ]
            ],
            "o5a1_xfn_r85e2: externally callable entry reads x9 as its closure environment on entry; another unit can enter it without a verified environment"
        ],
        [
            "a64-neg-r85-ext-alien-reader",
            nil,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    [
                        "xfn_r85g3",
                        0,
                        32,
                        true,
                        [
                            [lbl, "xfn_r85g3"],
                            ['and-bm', 17, 0, 0, 2],
                            ['cmp-i', 17, 4],
                            [bcond, "ne", ".Lx"],
                            ['mov-rr', 9, 0],
                            [b, "alien_r85e3"],
                            [lbl, ".Lx"],
                            [ret]
                        ]
                    ],
                    xav_a64_w87_reader("alien_r85e3")
                ]
            ],
            "forbidden AArch64 MIR function label outside the user code namespaces: alien_r85e3"
        ],
        [
            "a64-neg-r85-cross-unit-xfn-colon-tier-b",
            true,
            xav_a64_dump("xfn_r85a4", [[lbl, "xfn_r85a4"], ['adr-lbl', 0, "xfn:r85ext"], [ret]]),
            "xfn_r85a4@1: forbidden cross-unit code address under --strict-unpriv: xfn:r85ext"
        ]
    ].

%% Negative R85b fixtures (HIGH-1, MED-1, LOW-1): caller-side cross-unit non-exported targets (`b`/`adr-lbl`/
%% `rt_tail_guard`), AArch64 function-label namespace checks, non-canonical `<pfx>xclo_lam_*` unit-private records,
%% and `adr-ldr-x` namespace-aware rejections.
% local
% -spec xav_a64_neg_r85b_cases() -> list().
xav_a64_neg_r85b_cases() ->
    [
        [
            "a64-neg-r85b-b-plain-evil",
            nil,
            xav_a64_dump("xfn_r85b1", [[lbl, "xfn_r85b1"], [movz, 9, 42, 0], [b, "evil"]]),
            "xfn_r85b1@2: forbidden cross-unit call/jump to non-exported label: evil"
        ],
        [
            "a64-neg-r85b-b-pfxlam",
            nil,
            xav_a64_dump("xfn_r85b2", [[lbl, "xfn_r85b2"], [movz, 9, 42, 0], [b, "o5a1_xfn_lam_0"]]),
            "xfn_r85b2@2: forbidden cross-unit call/jump to non-exported label: o5a1_xfn_lam_0"
        ],
        [
            "a64-neg-r85b-b-bare-xfn",
            nil,
            xav_a64_dump("xfn_r85b3", [[lbl, "xfn_r85b3"], [movz, 9, 42, 0], [b, "xfn_evil"]]),
            "xfn_r85b3@2: forbidden cross-unit call/jump to non-exported label: xfn_evil"
        ],
        [
            "a64-neg-r85b-b-deadlam",
            nil,
            xav_a64_dump("xfn_r85b4", [[lbl, "xfn_r85b4"], [movz, 9, 42, 0], [b, "xfn_lam_78"]]),
            "xfn_r85b4@2: forbidden cross-unit call/jump to non-exported label: xfn_lam_78"
        ],
        [
            "a64-neg-r85b-tg-plain-evil",
            nil,
            xav_a64_dump(
                "xfn_r85b5",
                [[lbl, "xfn_r85b5"], ['adr-lbl', 10, "evil"], [movz, 9, 42, 0], [b, "rt_tail_guard"]]
            ),
            "xfn_r85b5@3: rt_tail_guard target x10 is not a verified closure code word or function entry"
        ],
        [
            "a64-neg-r85b-adr-pfxlam",
            nil,
            xav_a64_dump(
                "xfn_r85b6",
                [[lbl, "xfn_r85b6"], ['adr-lbl', 10, "o5a1_xfn_lam_0"], [movz, 9, 42, 0], [b, "rt_tail_guard"]]
            ),
            "xfn_r85b6@1: forbidden cross-unit adr-lbl of non-exported code label: o5a1_xfn_lam_0"
        ],
        [
            "a64-neg-r85b-fn-lbl-plain",
            nil,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    [
                        "ground",
                        0,
                        32,
                        true,
                        [
                            [lbl, "ground"],
                            ['and-bm', 17, 0, 0, 2],
                            ['cmp-i', 17, 4],
                            [bcond, "ne", ".Lx"],
                            ['mov-rr', 9, 0],
                            [b, "evil"],
                            [lbl, ".Lx"],
                            [ret]
                        ]
                    ],
                    xav_a64_w87_reader("evil")
                ]
            ],
            "forbidden AArch64 MIR function label outside the user code namespaces: ground"
        ],
        [
            "a64-neg-r85b-fn-lbl-dash",
            nil,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    [
                        "o-5_xfn:g",
                        0,
                        32,
                        true,
                        [
                            [lbl, "o-5_xfn:g"],
                            ['and-bm', 17, 0, 0, 2],
                            ['cmp-i', 17, 4],
                            [bcond, "ne", ".Lx"],
                            ['mov-rr', 9, 0],
                            [b, "o-5_xfn:evil"],
                            [lbl, ".Lx"],
                            [ret]
                        ]
                    ],
                    xav_a64_w87_reader("o-5_xfn:evil")
                ]
            ],
            "forbidden AArch64 MIR function label outside the user code namespaces: o-5_xfn:g"
        ],
        [
            "a64-neg-r85b-ext-pfx-colon-reader",
            nil,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    ["o5a1_xfn:r85g3", 0, 32, true, [[lbl, "o5a1_xfn:r85g3"], ['adr-lbl', 11, "o5a1_xfn:r85e3"], [ret]]],
                    xav_a64_w87_reader("o5a1_xfn:r85e3")
                ]
            ],
            "o5a1_xfn:r85e3: externally callable entry reads x9 as its closure environment on entry; another unit can enter it without a verified environment"
        ],
        [
            "a64-neg-r85b-sclo-pfxlam-noncanon",
            nil,
            xav_a64_dump(
                "xfn_r85b10",
                [
                    [lbl, "xfn_r85b10"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['adr-lbl-add', 0, "o5a1_xclo_lam_foo", 4],
                    ['and-bm', 17, 0, 0, 2],
                    ['cmp-i', 17, 4],
                    [bcond, "ne", ".Lx"],
                    ['mov-rr', 9, 0],
                    ['ldur-x', 16, 0, 4],
                    [blr, 16],
                    [lbl, ".Lx"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "xfn_r85b10: static closure record o5a1_xclo_lam_foo of a function this dump does not define"
        ],
        [
            "a64-neg-r85b-adr-ldr-xfn-colon",
            nil,
            xav_a64_dump("xfn_r85b11", [[lbl, "xfn_r85b11"], ['adr-ldr-x', 0, "xfn:foo"], [ret]]),
            "xfn_r85b11@1: forbidden adr-ldr-x of code or jump-table label: xfn:foo"
        ],
        [
            "a64-neg-r85b-adr-ldr-pfx-xfn",
            nil,
            xav_a64_dump("xfn_r85b12", [[lbl, "xfn_r85b12"], ['adr-ldr-x', 0, "o5a1_xfn_foo"], [ret]]),
            "xfn_r85b12@1: forbidden adr-ldr-x of code or jump-table label: o5a1_xfn_foo"
        ],
        [
            "a64-neg-r85b-adr-ldr-pfx-jtbl",
            nil,
            xav_a64_dump("xfn_r85b13", [[lbl, "xfn_r85b13"], ['adr-ldr-x', 0, "o5a1_xjtbl_3"], [ret]]),
            "xfn_r85b13@1: forbidden adr-ldr-x of code or jump-table label: o5a1_xjtbl_3"
        ],
        [
            "a64-neg-r85b-adr-ldr-alien",
            nil,
            xav_a64_dump("xfn_r85b14", [[lbl, "xfn_r85b14"], ['adr-ldr-x', 0, "alien_foo"], [ret]]),
            "xfn_r85b14@1: forbidden adr-ldr-x of code or jump-table label: alien_foo"
        ],
        [
            "a64-neg-r85c-xaotop-reader",
            nil,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    ["xfn_r85c1", 0, 32, true, [[lbl, "xfn_r85c1"], ['adr-lbl', 11, "xfn_xa_top_o9c3_"], [ret]]],
                    xav_a64_w87_reader("xfn_xa_top_o9c3_")
                ]
            ],
            "xfn_xa_top_o9c3_: root entrypoint reads x9 as its closure environment on entry, but no verified caller in this dump passes it one"
        ],
        [
            "a64-neg-r85c-mid-xfn-colon-lbl",
            nil,
            xav_a64_dump(
                "xfn:r85cg",
                [
                    [lbl, "xfn:r85cg"],
                    ['and-bm', 17, 0, 0, 2],
                    ['cmp-i', 17, 4],
                    [bcond, "ne", ".Lx"],
                    ['mov-rr', 9, 0],
                    [lbl, "xfn:mid"],
                    ['ldur-x', 0, 9, 36],
                    [lbl, ".Lx"],
                    [ret]
                ]
            ),
            "xfn:r85cg@5: forbidden AArch64 label definition outside local code namespaces: xfn:mid"
        ],
        [
            "a64-neg-r85d-wp-top-reader",
            nil,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    ["xfn_r85d1", 0, 32, true, [[lbl, "xfn_r85d1"], ['adr-lbl', 11, "xfn_r85d1e"], [ret]]],
                    xav_a64_w87_reader("xfn_r85d1e")
                ]
            ],
            "xfn_r85d1e: top-level function reads x9 as its closure environment on entry; the host enters it through its static closure record"
        ],
        [
            "a64-neg-r85d-wp-top-fwd",
            nil,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    ["xfn_r85d2", 0, 32, true, [[lbl, "xfn_r85d2"], ['adr-lbl', 11, "xfn_r85d2e"], [ret]]],
                    ["xfn_r85d2e", 0, 32, true, [[lbl, "xfn_r85d2e"], [b, "xfn_lam_85d2"]]],
                    xav_a64_w87_reader("xfn_lam_85d2")
                ]
            ],
            "xfn_r85d2e@1: function xfn_lam_85d2 reads x9 as its closure environment but is entered directly, not through the code word of its own closure (another closure may hold fewer captured slots)"
        ]
    ].

%% Positive W8-7 fixtures: static closure records of functions that never read x9 (called through their code word,
%% handed to rt_call_clo), a capturing lambda reached only through its heap closure, and (Tier A only) the exported
%% record of another unit.
% local
% -spec xav_a64_w87_pos_cases() -> list().
xav_a64_w87_pos_cases() ->
    [
        [
            "a64-pos-w87-sclo-codeword-call",
            true,
            xav_a64_w87_call(
                "xfn_w87ap1",
                [['adr-lbl-add', 0, "xclo_lam_t_8771", 4]],
                [["xfn_lam_8771", 0, 32, true, [[lbl, "xfn_lam_8771"], [movz, 0, 7, 0], [ret]]]]
            )
        ],
        [
            "a64-pos-w87-sclo-callclo",
            true,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    [
                        "xfn_w87ap2",
                        0,
                        32,
                        true,
                        [
                            [lbl, "xfn_w87ap2"],
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            ['adr-lbl-add', 0, "xclo_lam_f4_8772", 4],
                            [movz, 1, 0, 0],
                            [bl, "rt_call_clo"],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ],
                    ["xfn_lam_8772", 0, 32, true, [[lbl, "xfn_lam_8772"], [movz, 0, 8, 0], [ret]]]
                ]
            ]
        ],
        [
            "a64-pos-w87-sclo-heap-capturing-sibling",
            true,
            xav_a64_w87_call(
                "xfn_w87ap3",
                [
                    ['adr-lbl', 0, "xfn_lam_8773"],
                    [movz, 1, 8, 0],
                    [movz, 2, 8, 0],
                    [movz, 3, 7, 0],
                    [bl, "rt_alloc_clo"],
                    ['adr-lbl-add', 1, "xclo_lam_t_8774", 4]
                ],
                [
                    xav_a64_w87_reader("xfn_lam_8773"),
                    ["xfn_lam_8774", 0, 32, true, [[lbl, "xfn_lam_8774"], [movz, 0, 7, 0], [ret]]]
                ]
            )
        ],
        [
            "a64-pos-w87-sclo-cross-unit-export",
            nil,
            xav_a64_dump("xfn_w87ap4", [[lbl, "xfn_w87ap4"], ['adr-lbl-add', 0, "xclo:w87ext", 4], [ret]])
        ],
        [
            "a64-pos-r85-sclo-xclo-colon-call",
            true,
            xav_a64_w87_call(
                "xfn:r85ap5",
                [['adr-lbl-add', 0, "xclo:r85h5", 4]],
                [["xfn:r85h5", 0, 32, true, [[lbl, "xfn:r85h5"], [movz, 0, 7, 0], [ret]]]]
            )
        ]
    ].

%% W9-3 AArch64 dump: function `fname` allocating a heap closure for `code` with `nenv` captured slots (rt_alloc_clo),
%% guarding it into x9 and then running `tail` (the transfer under test, from instruction 12) inside its frame, plus
%% the extra function entries `more`.
% local
% -spec xav_a64_w93_heap(string(), string(), integer(), list(), list()) -> list().
xav_a64_w93_heap(Fname, Code, Nenv, Tail, More) ->
    [
        'xa-air-a64-mir-dump',
        "a64-test",
        nil,
        nil,
        al_cons([
            Fname,
            0,
            32,
            true,
            ([
                [lbl, Fname],
                ['stp-pre', 29, 30, 31, -2],
                ['mov-rr', 29, 31],
                ['adr-lbl', 0, Code],
                [movz, 1, 8, 0],
                [movz, 2, Nenv, 0],
                [movz, 3, 7, 0],
                [bl, "rt_alloc_clo"],
                ['and-bm', 17, 0, 0, 2],
                ['cmp-i', 17, 4],
                [bcond, "ne", ".Lw93x"],
                ['mov-rr', 9, 0]
            ] ++ (Tail ++ [[lbl, ".Lw93x"], ['mov-rr', 31, 29], ['ldp-post', 29, 30, 31, 2], [ret]]))
        ], More)
    ].

%% W9-3 AArch64 function entry `fname` whose body is `insts` after its entry label.
% local
% -spec xav_a64_w93_fn(string(), list()) -> list().
xav_a64_w93_fn(Fname, Insts) ->
    [Fname, 0, 32, true, al_cons([lbl, Fname], Insts)].

%% W9-3 AArch64 closure body `fname` that copies x9 into x4 (as compiled lambdas do), calls its first captured slot as a
%% closure after an arity-`k` guard and dereferences the result: x4 is an argument of that call only when `k` is at
%% least 5 (xav-env-a-clo-use).
% local
% -spec xav_a64_w93_clo_reader(string(), integer()) -> list().
xav_a64_w93_clo_reader(Fname, K) ->
    xav_a64_w93_fn(
        Fname,
        [
            ['stp-pre', 29, 30, 31, -2],
            ['mov-rr', 29, 31],
            ['mov-rr', 4, 9],
            ['ldur-x', 1, 9, 36],
            ['and-bm', 17, 1, 0, 2],
            ['cmp-i', 17, 4],
            [bcond, "ne", ".Lq"],
            ['ldur-x', 17, 1, 12],
            ['cmp-i', 17, K],
            [bcond, "ne", ".Lq"],
            ['mov-rr', 9, 1],
            ['ldur-x', 16, 1, 4],
            [blr, 16],
            ['ldur-x', 2, 0, 7],
            [lbl, ".Lq"],
            ['mov-rr', 31, 29],
            ['ldp-post', 29, 30, 31, 2],
            [ret]
        ]
    ).

%% The closure call through x0's own code word (x9 its closure) that ends most W9-3 capture-count fixtures.
% local
% -spec xav_a64_w93_own_call() -> list().
xav_a64_w93_own_call() ->
    [['ldur-x', 17, 0, 12], ['cmp-i', 17, 1], [bcond, "ne", ".Lw93x"], ['ldur-x', 16, 0, 4], [blr, 16]].

%% Negative W9-3 fixtures (direct entry): a function that reads x9 on entry is entered only through the code word of
%% its own closure or by itself with its unmodified entry x9, so another function's guarded heap closure (a direct,
%% conditional or rt_tail_guard transfer), a guarded parameter, a static record laundered through a call return or
%% the heap, and a branch or call back to its own entry with another closure are refused.
% local
% -spec xav_a64_neg_w93_entry_cases() -> list().
xav_a64_neg_w93_entry_cases() ->
    Rd = "reads x9 as its closure environment but is entered directly, not through the code word of its own closure",
    Other = fun(Nm) -> xav_a64_w93_fn(Nm, [[movz, 0, 7, 0], [ret]]) end,
    [
        [
            "a64-neg-w93-heap-other-direct-b",
            nil,
            xav_a64_w93_heap(
                "xfn_w93a1",
                "xfn_lam_9381o",
                0,
                [['mov-rr', 31, 29], ['ldp-post', 29, 30, 31, 2], [b, "xfn_lam_9381"]],
                [Other("xfn_lam_9381o"), xav_a64_w87_reader("xfn_lam_9381")]
            ),
            ("xfn_w93a1@14: function xfn_lam_9381 " ++ Rd)
        ],
        [
            "a64-neg-w93-heap-other-direct-bl",
            nil,
            xav_a64_w93_heap(
                "xfn_w93a2",
                "xfn_lam_9382o",
                0,
                [[bl, "xfn_lam_9382"]],
                [Other("xfn_lam_9382o"), xav_a64_w87_reader("xfn_lam_9382")]
            ),
            ("xfn_w93a2@12: function xfn_lam_9382 " ++ Rd)
        ],
        [
            "a64-neg-w93-heap-other-tailguard-entry",
            nil,
            xav_a64_w93_heap(
                "xfn_w93a3",
                "xfn_lam_9383o",
                0,
                [
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    ['adr-lbl', 10, "xfn_lam_9383"],
                    [movz, 11, 1, 0],
                    [b, "rt_tail_guard"]
                ],
                [Other("xfn_lam_9383o"), xav_a64_w87_reader("xfn_lam_9383")]
            ),
            "xfn_w93a3@16: rt_tail_guard target x10 is the entry of another function that reads x9 as its closure environment"
        ],
        [
            "a64-neg-w93-heap-other-cond-branch",
            nil,
            xav_a64_w93_heap(
                "xfn_w93a4",
                "xfn_lam_9384o",
                0,
                [['mov-rr', 31, 29], ['ldp-post', 29, 30, 31, 2], [cbz, 1, "xfn_lam_9384"], [ret]],
                [Other("xfn_lam_9384o"), xav_a64_w87_reader("xfn_lam_9384")]
            ),
            ("xfn_w93a4@14: function xfn_lam_9384 " ++ Rd)
        ],
        [
            "a64-neg-w93-param-direct-b",
            nil,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    xav_a64_w93_fn(
                        "xfn_w93a5",
                        [
                            ['and-bm', 17, 0, 0, 2],
                            ['cmp-i', 17, 4],
                            [bcond, "ne", ".Lq"],
                            ['mov-rr', 9, 0],
                            [b, "xfn_lam_9385"],
                            [lbl, ".Lq"],
                            [ret]
                        ]
                    ),
                    xav_a64_w87_reader("xfn_lam_9385")
                ]
            ],
            ("xfn_w93a5@5: function xfn_lam_9385 " ++ Rd)
        ],
        [
            "a64-neg-w93-launder-call-return",
            nil,
            xav_a64_w87_call(
                "xfn_w93a6",
                [
                    [bl, "xfn_w93a6r"],
                    ['and-bm', 17, 0, 0, 2],
                    ['cmp-i', 17, 4],
                    [bcond, "ne", ".Lx"],
                    ['mov-rr', 9, 0],
                    [bl, "xfn_lam_9386"]
                ],
                [
                    xav_a64_w93_fn("xfn_w93a6r", [['adr-lbl-add', 0, "xclo_w93a6r", 4], [ret]]),
                    xav_a64_w87_reader("xfn_lam_9386")
                ]
            ),
            "xfn_w93a6@8: function xfn_lam_9386 reads x9 as its closure environment but is entered with a static closure record in x9 (no captured slots)"
        ],
        [
            "a64-neg-w93-launder-heap-store",
            nil,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    xav_a64_w93_fn(
                        "xfn_w93a7",
                        [
                            ['adr-lbl-add', 0, "xclo_w93a7", 4],
                            ['stur-x', 0, 1, 7],
                            ['ldur-x', 2, 1, 7],
                            ['and-bm', 17, 2, 0, 2],
                            ['cmp-i', 17, 4],
                            [bcond, "ne", ".Lq"],
                            ['mov-rr', 9, 2],
                            [b, "xfn_lam_9387"],
                            [lbl, ".Lq"],
                            [ret]
                        ]
                    ),
                    xav_a64_w87_reader("xfn_lam_9387")
                ]
            ],
            ("xfn_w93a7@8: function xfn_lam_9387 " ++ Rd)
        ],
        [
            "a64-neg-w93-back-edge-other-closure",
            nil,
            xav_a64_dump(
                "xfn_lam_9388",
                [
                    [lbl, "xfn_lam_9388"],
                    ['ldur-x', 0, 9, 36],
                    ['and-bm', 17, 1, 0, 2],
                    ['cmp-i', 17, 4],
                    [bcond, "ne", ".Lq"],
                    ['mov-rr', 9, 1],
                    [b, "xfn_lam_9388"],
                    [lbl, ".Lq"],
                    [ret]
                ]
            ),
            "xfn_lam_9388@6: branch back to the entry of a function that reads x9 as its closure environment with an x9 other than its unmodified entry closure"
        ],
        [
            "a64-neg-w93-self-call-other-closure",
            nil,
            xav_a64_dump(
                "xfn_lam_9389",
                [
                    [lbl, "xfn_lam_9389"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['ldur-x', 0, 9, 36],
                    ['and-bm', 17, 1, 0, 2],
                    ['cmp-i', 17, 4],
                    [bcond, "ne", ".Lq"],
                    ['mov-rr', 9, 1],
                    [bl, "xfn_lam_9389"],
                    [lbl, ".Lq"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "xfn_lam_9389@8: function xfn_lam_9389 reads x9 as its closure environment but is entered again with an x9 other than its unmodified entry closure"
        ],
        [
            "a64-neg-w93-self-tailguard-other-closure",
            nil,
            xav_a64_dump(
                "xfn_lam_9390",
                [
                    [lbl, "xfn_lam_9390"],
                    ['ldur-x', 0, 9, 36],
                    ['and-bm', 17, 1, 0, 2],
                    ['cmp-i', 17, 4],
                    [bcond, "ne", ".Lq"],
                    ['mov-rr', 9, 1],
                    ['adr-lbl', 10, "xfn_lam_9390"],
                    [movz, 11, 1, 0],
                    [b, "rt_tail_guard"],
                    [lbl, ".Lq"],
                    [ret]
                ]
            ),
            "xfn_lam_9390@8: rt_tail_guard target x10 is not a verified closure code word or function entry"
        ]
    ].

%% Negative W9-3 fixtures (capture count, and the fxxor / movk audit of xa_irv_a64.aln): rt_alloc_clo must allocate
%% at least the captured slots its closure body reads (a short or zero count, a count that is no constant, an
%% unbounded extent, an undefined body, a tail transfer); a movk on a code-address marker is no exact constant (it made
%% an `sub-ext sp` move sp by a whole code address while the verifier counted 16 bytes); a register in both unk-m and
%% ctop-m stays in the pointer mask (`fxor` is bitwise OR there).
% local
% -spec xav_a64_neg_w93_alloc_cases() -> list().
xav_a64_neg_w93_alloc_cases() ->
    Wd = ", whose closure environment escapes or is read at an unknown offset",
    [
        [
            "a64-neg-w93-alloc-short",
            nil,
            xav_a64_w93_heap(
                "xfn_w93a11",
                "xfn_lam_9391",
                1,
                xav_a64_w93_own_call(),
                [xav_a64_w93_fn("xfn_lam_9391", [['ldur-x', 0, 9, 44], [ret]])]
            ),
            "xfn_w93a11@7: rt_alloc_clo of xfn_lam_9391 allocates 1 captured slots, but its body reads 2"
        ],
        [
            "a64-neg-w93-alloc-zero",
            nil,
            xav_a64_w93_heap(
                "xfn_w93a12",
                "xfn_lam_9392",
                0,
                xav_a64_w93_own_call(),
                [xav_a64_w87_reader("xfn_lam_9392")]
            ),
            "xfn_w93a12@7: rt_alloc_clo of xfn_lam_9392 allocates 0 captured slots, but its body reads 1"
        ],
        [
            "a64-neg-w93-alloc-nonconst-nenv",
            nil,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    xav_a64_w93_fn(
                        "xfn_w93a13",
                        [
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            ['adr-lbl', 0, "xfn_lam_9393"],
                            [movz, 1, 8, 0],
                            ['mov-rr', 2, 5],
                            [movz, 3, 7, 0],
                            [bl, "rt_alloc_clo"],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ),
                    xav_a64_w87_reader("xfn_lam_9393")
                ]
            ],
            "xfn_w93a13@7: rt_alloc_clo of xfn_lam_9393 (its body reads 1 captured slots) with no same-block constant nenv in x2"
        ],
        [
            "a64-neg-w93-alloc-indexed-env",
            nil,
            xav_a64_w93_heap(
                "xfn_w93a14",
                "xfn_lam_9394",
                8,
                xav_a64_w93_own_call(),
                [xav_a64_w93_fn("xfn_lam_9394", [[movz, 1, 0, 0], ['ldr-rx', 0, 9, 1, 1], [ret]])]
            ),
            ("xfn_w93a14@7: rt_alloc_clo of xfn_lam_9394" ++ Wd)
        ],
        [
            "a64-neg-w93-alloc-env-escape",
            nil,
            xav_a64_w93_heap(
                "xfn_w93a15",
                "xfn_lam_9395",
                8,
                xav_a64_w93_own_call(),
                [xav_a64_w93_fn("xfn_lam_9395", [['stur-x', 9, 1, 7], ['ldur-x', 0, 9, 36], [ret]])]
            ),
            ("xfn_w93a15@7: rt_alloc_clo of xfn_lam_9395" ++ Wd)
        ],
        [
            "a64-neg-w93-alloc-env-launder-call",
            nil,
            xav_a64_w93_heap(
                "xfn_w93a16",
                "xfn_lam_9396",
                8,
                xav_a64_w93_own_call(),
                [
                    xav_a64_w93_fn(
                        "xfn_lam_9396",
                        [
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            ['mov-rr', 0, 9],
                            [bl, "xfn_w93a16i"],
                            ['ldur-x', 1, 0, 44],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ),
                    xav_a64_w93_fn("xfn_w93a16i", [[ret]])
                ]
            ),
            ("xfn_w93a16@7: rt_alloc_clo of xfn_lam_9396" ++ Wd)
        ],
        [
            "a64-neg-w93-alloc-derived-offset",
            nil,
            xav_a64_w93_heap(
                "xfn_w93a17",
                "xfn_lam_9397",
                1,
                xav_a64_w93_own_call(),
                [xav_a64_w93_fn("xfn_lam_9397", [['add-i', 1, 9, 8], ['ldur-x', 0, 1, 36], [ret]])]
            ),
            "xfn_w93a17@7: rt_alloc_clo of xfn_lam_9397 allocates 1 captured slots, but its body reads 2"
        ],
        [
            "a64-neg-w93-alloc-copy-read",
            nil,
            xav_a64_w93_heap(
                "xfn_w93a18",
                "xfn_lam_9398",
                2,
                xav_a64_w93_own_call(),
                [xav_a64_w93_fn("xfn_lam_9398", [['mov-rr', 1, 9], ['ldur-x', 0, 1, 52], [ret]])]
            ),
            "xfn_w93a18@7: rt_alloc_clo of xfn_lam_9398 allocates 2 captured slots, but its body reads 3"
        ],
        [
            "a64-neg-w93-alloc-loop-pointer",
            nil,
            xav_a64_w93_heap(
                "xfn_w93a19",
                "xfn_lam_9399",
                8,
                xav_a64_w93_own_call(),
                [
                    xav_a64_w93_fn(
                        "xfn_lam_9399",
                        [
                            ['add-i', 1, 9, 36],
                            [lbl, ".Lw93l"],
                            ['ldur-x', 0, 1, 0],
                            ['add-i', 1, 1, 8],
                            [cbnz, 0, ".Lw93l"],
                            [ret]
                        ]
                    )
                ]
            ),
            ("xfn_w93a19@7: rt_alloc_clo of xfn_lam_9399" ++ Wd)
        ],
        [
            "a64-neg-w93-alloc-env-closure-arg",
            nil,
            xav_a64_w93_heap(
                "xfn_w93a25",
                "xfn_lam_9402",
                8,
                xav_a64_w93_own_call(),
                [xav_a64_w93_clo_reader("xfn_lam_9402", 5)]
            ),
            ("xfn_w93a25@7: rt_alloc_clo of xfn_lam_9402" ++ Wd)
        ],
        [
            "a64-neg-w93-alloc-env-self-store",
            nil,
            xav_a64_w93_heap(
                "xfn_w93a26",
                "xfn_lam_9403",
                1,
                xav_a64_w93_own_call(),
                [
                    xav_a64_w93_fn(
                        "xfn_lam_9403",
                        [['stur-x', 9, 9, 36], ['ldur-x', 1, 9, 36], ['ldur-x', 0, 1, 44], [ret]]
                    )
                ]
            ),
            ("xfn_w93a26@7: rt_alloc_clo of xfn_lam_9403" ++ Wd)
        ],
        [
            "a64-neg-w93-alloc-arity-short",
            nil,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    xav_a64_w93_fn(
                        "xfn_w93a27",
                        [
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            ['adr-lbl', 0, "xfn_lam_9404"],
                            [movz, 1, 1, 0],
                            [movz, 2, 0, 0],
                            [movz, 3, 7, 0],
                            [bl, "rt_alloc_clo"],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ),
                    xav_a64_w93_fn("xfn_lam_9404", [['mov-rr', 0, 4], [ret]])
                ]
            ],
            "xfn_w93a27@7: rt_alloc_clo of xfn_lam_9404 declares arity 1 in x1, but its body reads 5 argument registers"
        ],
        [
            "a64-neg-w93-alloc-arity-nonconst",
            nil,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    xav_a64_w93_fn(
                        "xfn_w93a28",
                        [
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            ['adr-lbl', 0, "xfn_lam_9405"],
                            ['mov-rr', 1, 5],
                            [movz, 2, 0, 0],
                            [movz, 3, 7, 0],
                            [bl, "rt_alloc_clo"],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ),
                    xav_a64_w93_fn("xfn_lam_9405", [['add-i', 0, 0, 8], [ret]])
                ]
            ],
            "xfn_w93a28@7: rt_alloc_clo of xfn_lam_9405 declares arity <no same-block constant> in x1, but its body reads 1 argument registers"
        ],
        [
            "a64-neg-w93-alloc-undefined",
            nil,
            xav_a64_w93_heap("xfn_w93a20", "xfn_lam_9400", 8, xav_a64_w93_own_call(), nil),
            "xfn_w93a20@3: forbidden cross-unit adr-lbl of non-exported code label: xfn_lam_9400"
        ],
        [
            "a64-neg-w93-alloc-tail-short",
            nil,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    xav_a64_w93_fn(
                        "xfn_w93a21",
                        [
                            ['adr-lbl', 0, "xfn_lam_9401"],
                            [movz, 1, 8, 0],
                            [movz, 2, 0, 0],
                            [movz, 3, 7, 0],
                            [b, "rt_alloc_clo"]
                        ]
                    ),
                    xav_a64_w87_reader("xfn_lam_9401")
                ]
            ],
            "xfn_w93a21@5: rt_alloc_clo of xfn_lam_9401 allocates 0 captured slots, but its body reads 1"
        ],
        [
            "a64-neg-w93-movk-mark-sp",
            nil,
            xav_a64_dump(
                "xfn_w93a22",
                [
                    [lbl, "xfn_w93a22"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['adr-lbl', 1, "xfn_w93a22"],
                    [movk, 1, 16, 0],
                    ['sub-ext', 31, 31, 1],
                    [movz, 2, 7, 0],
                    ['stur-x', 2, 31, 0],
                    ['add-ext', 31, 31, 1],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "xfn_w93a22@5: unknown dynamic sp adjustment"
        ],
        [
            "a64-neg-w93-ptrmask-overlap-adr-str",
            nil,
            xav_a64_dump(
                "xfn_w93a23",
                [[lbl, "xfn_w93a23"], ['ldr-x', 1, 28, 208], ['adr-str-x', 1, 16, "xglb_w93a23"], [ret]]
            ),
            "xfn_w93a23@2: forbidden adr-str-x escaping TC/frame/stack pointer to global"
        ],
        [
            "a64-neg-w93-ptrmask-overlap-fmov",
            nil,
            xav_a64_dump("xfn_w93a24", [[lbl, "xfn_w93a24"], ['ldr-x', 1, 28, 208], ['fmov-dx', 0, 1], [ret]]),
            "xfn_w93a24@2: forbidden move of TC/frame/stack pointer into FP/SIMD register"
        ]
    ].

%% Positive W9-3 fixtures: rt_alloc_clo covering every captured slot the body reads (exactly, through a derived pointer,
%% or none beyond the closure head), a body re-entering itself with its unmodified entry x9 (rt_tail_guard, a branch
%% after a copy round trip), and a movk on a tracked constant that stays exact.
% local
% -spec xav_a64_w93_pos_cases() -> list().
xav_a64_w93_pos_cases() ->
    [
        [
            "a64-pos-w93-alloc-exact",
            true,
            xav_a64_w93_heap(
                "xfn_w93ap1",
                "xfn_lam_9411",
                3,
                xav_a64_w93_own_call(),
                [
                    xav_a64_w93_fn(
                        "xfn_lam_9411",
                        [['ldur-x', 0, 9, 36], ['ldur-x', 1, 9, 44], ['ldur-x', 2, 9, 52], [ret]]
                    )
                ]
            )
        ],
        [
            "a64-pos-w93-alloc-head-only",
            true,
            xav_a64_w93_heap(
                "xfn_w93ap2",
                "xfn_lam_9412",
                0,
                xav_a64_w93_own_call(),
                [xav_a64_w93_fn("xfn_lam_9412", [['ldur-x', 0, 9, 4], ['ldur-x', 1, 9, 28], [ret]])]
            )
        ],
        [
            "a64-pos-w93-alloc-derived",
            true,
            xav_a64_w93_heap(
                "xfn_w93ap3",
                "xfn_lam_9413",
                2,
                xav_a64_w93_own_call(),
                [xav_a64_w93_fn("xfn_lam_9413", [['add-i', 1, 9, 8], ['ldur-x', 0, 1, 36], [ret]])]
            )
        ],
        [
            "a64-pos-w93-self-tailguard",
            true,
            xav_a64_dump(
                "xfn_lam_9414",
                [
                    [lbl, "xfn_lam_9414"],
                    ['ldur-x', 0, 9, 36],
                    [cbz, 0, ".Lq"],
                    ['adr-lbl', 10, "xfn_lam_9414"],
                    [movz, 11, 1, 0],
                    [b, "rt_tail_guard"],
                    [lbl, ".Lq"],
                    [ret]
                ]
            )
        ],
        [
            "a64-pos-w93-copy-round-trip-back-edge",
            true,
            xav_a64_dump(
                "xfn_lam_9415",
                [
                    [lbl, "xfn_lam_9415"],
                    ['mov-rr', 1, 9],
                    ['ldur-x', 0, 9, 36],
                    ['mov-rr', 9, 1],
                    [cbz, 0, ".Lq"],
                    [b, "xfn_lam_9415"],
                    [lbl, ".Lq"],
                    [ret]
                ]
            )
        ],
        [
            "a64-pos-w93-stale-env-copy-closure-call",
            true,
            xav_a64_w93_heap(
                "xfn_w93ap7",
                "xfn_lam_9416",
                1,
                xav_a64_w93_own_call(),
                [xav_a64_w93_clo_reader("xfn_lam_9416", 1)]
            )
        ],
        [
            "a64-pos-w93-alloc-arity-exact",
            true,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    xav_a64_w93_fn(
                        "xfn_w93ap8",
                        [
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            ['adr-lbl', 0, "xfn_lam_9417"],
                            [movz, 1, 2, 0],
                            [movz, 2, 0, 0],
                            [movz, 3, 7, 0],
                            [bl, "rt_alloc_clo"],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ),
                    xav_a64_w93_fn("xfn_lam_9417", [['add-r', 0, 0, 1], [ret]])
                ]
            ]
        ],
        [
            "a64-pos-w93-arity0-funcall-tail",
            true,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    xav_a64_w93_fn(
                        "xfn_w93ap9",
                        [
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            ['adr-lbl', 0, "xfn_lam_9418"],
                            [movz, 1, 0, 0],
                            [movz, 2, 1, 0],
                            [movz, 3, 7, 0],
                            [bl, "rt_alloc_clo"],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ),
                    xav_a64_w93_fn("xfn_lam_9418", [['ldur-x', 0, 9, 36], [b, "xfn_w93ap9f"]]),
                    xav_a64_w93_fn(
                        "xfn_w93ap9f",
                        [
                            ['and-bm', 1, 0, 0, 2],
                            ['cmp-i', 1, 4],
                            [bcond, "ne", ".Lq"],
                            ['ldur-x', 17, 0, 12],
                            [cbnz, 17, ".Lq"],
                            ['mov-rr', 9, 0],
                            ['ldur-x', 16, 9, 4],
                            [br, 16],
                            [lbl, ".Lq"],
                            [ret]
                        ]
                    )
                ]
            ]
        ],
        [
            "a64-pos-w93-mv2-return-arity0",
            true,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    xav_a64_w93_fn(
                        "xfn_w93ap10",
                        [
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            ['adr-lbl', 0, "xfn_lam_9419"],
                            [movz, 1, 0, 0],
                            [movz, 2, 1, 0],
                            [movz, 3, 7, 0],
                            [bl, "rt_alloc_clo"],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ),
                    xav_a64_w93_fn(
                        "xfn_lam_9419",
                        [
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            ['ldur-x', 0, 9, 36],
                            ['mov-rr', 1, 0],
                            [movz, 16, 2, 0],
                            ['str-x', 16, 28, 216],
                            ['ldr-x', 16, 29, 0],
                            ['str-x', 16, 28, 224],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    )
                ]
            ]
        ],
        [
            "a64-pos-w93-movk-const-sp",
            true,
            xav_a64_dump(
                "xfn_w93ap6",
                [
                    [lbl, "xfn_w93ap6"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    [movz, 1, 16, 0],
                    [movk, 1, 0, 1],
                    ['sub-ext', 31, 31, 1],
                    [movz, 2, 7, 0],
                    ['stur-x', 2, 31, 0],
                    ['add-ext', 31, 31, 1],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            )
        ]
    ].

%% Positive AArch64 ISR x9 save/reload regression: entry-block save of x9 restored only in epilogue tail is not an
%% x9 closure-environment read.
% local
% -spec xav_a64_isr_x9_pos_cases() -> list().
xav_a64_isr_x9_pos_cases() ->
    [
        [
            "a64-pos-isr-x9-save-reload",
            true,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    [
                        "xfn_isr_a64p1a",
                        0,
                        32,
                        true,
                        [
                            [lbl, "xfn_isr_a64p1a"],
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            [movz, 9, 4096, 0],
                            [bl, "xfn_isr_a64p1b"],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ],
                    [
                        "xfn_isr_a64p1b",
                        0,
                        32,
                        true,
                        [
                            [lbl, "xfn_isr_a64p1b"],
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            ['sub-i', 31, 31, 16],
                            ['stur-x', 9, 29, -16],
                            [movz, 9, 0, 0],
                            [movz, 0, 7, 0],
                            ['ldur-x', 9, 29, -16],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Negative AArch64 ISR x9 save/reload regressions: mid-body reload, sp-based ldp-off/ldr-w/ldp-post laundering,
%% and add-ext sp aliasing must still mark the callee as an x9 closure-environment reader.
% local
% -spec xav_a64_isr_x9_neg_cases() -> list().
xav_a64_isr_x9_neg_cases() ->
    [
        [
            "a64-neg-isr-x9-mid-reload",
            true,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    [
                        "xfn_isr_a64n1a",
                        0,
                        32,
                        true,
                        [
                            [lbl, "xfn_isr_a64n1a"],
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            [movz, 9, 4096, 0],
                            [bl, "xfn_isr_a64n1b"],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ],
                    [
                        "xfn_isr_a64n1b",
                        0,
                        32,
                        true,
                        [
                            [lbl, "xfn_isr_a64n1b"],
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            ['sub-i', 31, 31, 16],
                            ['stur-x', 9, 29, -16],
                            ['ldur-x', 0, 29, -16],
                            ['ldur-x', 9, 29, -16],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ]
                ]
            ],
            "reads x9 as its closure environment"
        ],
        [
            "a64-neg-isr-x9-sp-ldpoff",
            true,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    [
                        "xfn_isr_a64n2a",
                        0,
                        32,
                        true,
                        [
                            [lbl, "xfn_isr_a64n2a"],
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            [movz, 9, 4096, 0],
                            [bl, "xfn_isr_a64n2b"],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ],
                    [
                        "xfn_isr_a64n2b",
                        0,
                        32,
                        true,
                        [
                            [lbl, "xfn_isr_a64n2b"],
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            ['sub-i', 31, 31, 16],
                            ['stur-x', 9, 29, -16],
                            ['ldp-off', 0, 1, 31, 0],
                            ['ldur-x', 2, 0, 36],
                            ['ldur-x', 9, 29, -16],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ]
                ]
            ],
            "reads x9 as its closure environment"
        ],
        [
            "a64-neg-isr-x9-sp-ldrw",
            true,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    [
                        "xfn_isr_a64n3a",
                        0,
                        32,
                        true,
                        [
                            [lbl, "xfn_isr_a64n3a"],
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            [movz, 9, 4096, 0],
                            [bl, "xfn_isr_a64n3b"],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ],
                    [
                        "xfn_isr_a64n3b",
                        0,
                        32,
                        true,
                        [
                            [lbl, "xfn_isr_a64n3b"],
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            ['sub-i', 31, 31, 16],
                            ['stur-x', 9, 29, -16],
                            ['ldr-w', 0, 31, 0],
                            ['ldur-x', 9, 29, -16],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ]
                ]
            ],
            "reads x9 as its closure environment"
        ],
        [
            "a64-neg-isr-x9-add-ext-sp",
            true,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    [
                        "xfn_isr_a64n4a",
                        0,
                        32,
                        true,
                        [
                            [lbl, "xfn_isr_a64n4a"],
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            [movz, 9, 4096, 0],
                            [bl, "xfn_isr_a64n4b"],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ],
                    [
                        "xfn_isr_a64n4b",
                        0,
                        32,
                        true,
                        [
                            [lbl, "xfn_isr_a64n4b"],
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            ['sub-i', 31, 31, 16],
                            ['stur-x', 9, 29, -16],
                            [movz, 1, 0, 0],
                            ['add-ext', 0, 31, 1],
                            ['ldur-x', 2, 0, 0],
                            ['ldur-x', 9, 29, -16],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ]
                ]
            ],
            "reads x9 as its closure environment"
        ],
        [
            "a64-neg-isr-x9-ldp-post-sp",
            true,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    [
                        "xfn_isr_a64n5a",
                        0,
                        32,
                        true,
                        [
                            [lbl, "xfn_isr_a64n5a"],
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            [movz, 9, 4096, 0],
                            [bl, "xfn_isr_a64n5b"],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ],
                    [
                        "xfn_isr_a64n5b",
                        0,
                        32,
                        true,
                        [
                            [lbl, "xfn_isr_a64n5b"],
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            ['sub-i', 31, 31, 16],
                            ['stur-x', 9, 29, -16],
                            ['ldp-post', 0, 1, 31, 2],
                            ['ldur-x', 9, 29, -16],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ]
                ]
            ],
            "reads x9 as its closure environment"
        ]
    ].

%% Frame-link negatives (R141): a load that may read a saved frame link (the own saved x29 through x29, its sp alias, a
%% pair, a partial or misaligned word, a caller-frame word, a stale word below sp, the caller's frame record through x29
%% of an unframed function or a catch record, a register-offset frame load) is an unknown-offset frame pointer, so the
%% store through it into the caller's frame record (its saved x30 included), its escape and its return are refused, an
%% FP/SIMD load of it is refused outright, and `ret` may not return a frame, stack or TC pointer in x0.
% local
% -spec xav_a64_neg_frame_link_cases() -> list().
xav_a64_neg_frame_link_cases() ->
    Un = "store through unknown-offset frame/TC pointer x",
    Rx = "ret returns a frame/stack/TC pointer in x0",
    Fp = "saved frame link escapes into an FP/SIMD register",
    [
        [
            "a64-neg-link-saved-x29-store-x30",
            true,
            xav_a64_w6_framed("xfn_lnka01", [['ldr-x', 9, 29, 0], [movz, 0, 4096, 0], ['str-x', 0, 9, 8]]),
            ("xfn_lnka01@6: " ++ Un ++ "9")
        ],
        [
            "a64-neg-link-saved-x29-sp-alias",
            true,
            xav_a64_w6_framed("xfn_lnka02", [['ldr-x', 9, 31, 32], [movz, 0, 4096, 0], ['str-x', 0, 9, 8]]),
            ("xfn_lnka02@6: " ++ Un ++ "9")
        ],
        [
            "a64-neg-link-below-sp-return",
            true,
            xav_a64_w6_framed("xfn_lnka03", [['ldur-x', 0, 31, -16]]),
            ("xfn_lnka03@7: " ++ Rx)
        ],
        [
            "a64-neg-link-caller-frame-word",
            true,
            xav_a64_w6_framed("xfn_lnka04", [['ldr-x', 9, 29, 16], [movz, 0, 4096, 0], ['str-x', 0, 9, 8]]),
            ("xfn_lnka04@6: " ++ Un ++ "9")
        ],
        [
            "a64-neg-link-unframed-caller-record",
            true,
            xav_a64_dump(
                "xfn_lnka05",
                [[lbl, "xfn_lnka05"], ['ldr-x', 9, 29, 0], [movz, 0, 4096, 0], ['str-x', 0, 9, 8], [ret]]
            ),
            ("xfn_lnka05@3: " ++ Un ++ "9")
        ],
        [
            "a64-neg-link-ldp-pair",
            true,
            xav_a64_w6_framed("xfn_lnka06", [['ldp-off', 9, 10, 29, 0], [movz, 0, 4096, 0], ['str-x', 0, 9, 8]]),
            ("xfn_lnka06@6: " ++ Un ++ "9")
        ],
        [
            "a64-neg-link-fp-load-d",
            true,
            xav_a64_w6_framed(
                "xfn_lnka07",
                [['ldr-d', 0, 29, 0], ['fmov-xd', 9, 0], [movz, 0, 4096, 0], ['str-x', 0, 9, 8]]
            ),
            ("xfn_lnka07@4: " ++ Fp)
        ],
        [
            "a64-neg-link-fp-load-q",
            true,
            xav_a64_w6_framed(
                "xfn_lnka08",
                [['ldr-q', 0, 29, 0], ['fmov-xd', 9, 0], [movz, 0, 4096, 0], ['str-x', 0, 9, 8]]
            ),
            ("xfn_lnka08@4: " ++ Fp)
        ],
        [
            "a64-neg-link-partial-w",
            true,
            xav_a64_w6_framed("xfn_lnka09", [['ldr-w', 9, 29, 0], [movz, 0, 4096, 0], ['str-x', 0, 9, 8]]),
            ("xfn_lnka09@6: " ++ Un ++ "9")
        ],
        [
            "a64-neg-link-two-hop",
            true,
            xav_a64_w6_framed(
                "xfn_lnka10",
                [['ldr-x', 9, 29, 0], ['ldr-x', 10, 9, 0], [movz, 0, 4096, 0], ['str-x', 0, 10, 8]]
            ),
            ("xfn_lnka10@7: " ++ Un ++ "10")
        ],
        [
            "a64-neg-link-copy",
            true,
            xav_a64_w6_framed(
                "xfn_lnka11",
                [['ldr-x', 9, 29, 0], ['mov-rr', 10, 9], [movz, 0, 4096, 0], ['str-x', 0, 10, 8]]
            ),
            ("xfn_lnka11@7: " ++ Un ++ "10")
        ],
        [
            "a64-neg-link-add",
            true,
            xav_a64_w6_framed(
                "xfn_lnka12",
                [['ldr-x', 9, 29, 0], ['add-i', 10, 9, 8], [movz, 0, 4096, 0], ['str-x', 0, 10, 0]]
            ),
            ("xfn_lnka12@7: " ++ Un ++ "10")
        ],
        [
            "a64-neg-link-escape-store",
            true,
            xav_a64_w6_framed("xfn_lnka13", [['ldr-x', 9, 29, 0], ['str-x', 9, 31, 0]]),
            "xfn_lnka13@5: forbidden store escaping TC/frame/stack pointer to memory"
        ],
        [
            "a64-neg-link-misaligned",
            true,
            xav_a64_w6_framed("xfn_lnka14", [['ldur-x', 9, 29, 4], [movz, 0, 4096, 0], ['str-x', 0, 9, 8]]),
            ("xfn_lnka14@6: " ++ Un ++ "9")
        ],
        [
            "a64-neg-link-unframed-sp-caller-word",
            true,
            xav_a64_dump(
                "xfn_lnka15",
                [[lbl, "xfn_lnka15"], ['ldr-x', 9, 31, 0], [movz, 0, 4096, 0], ['str-x', 0, 9, 8], [ret]]
            ),
            ("xfn_lnka15@3: " ++ Un ++ "9")
        ],
        [
            "a64-neg-link-catch-record-x29",
            true,
            xav_a64_w6_framed(
                "xfn_lnka16",
                [['ldr-x', 9, 28, 208], ['ldr-x', 10, 9, 8], [movz, 0, 4096, 0], ['str-x', 0, 10, 8]]
            ),
            ("xfn_lnka16@7: " ++ Un ++ "10")
        ],
        [
            "a64-neg-link-reg-offset-return",
            true,
            xav_a64_w6_framed("xfn_lnka17", [[movz, 10, 0, 0], ['ldr-rx', 0, 29, 10, 0]]),
            ("xfn_lnka17@8: " ++ Rx)
        ],
        [
            "a64-neg-ret-saved-x29",
            true,
            xav_a64_dump(
                "xfn_lnka18",
                [
                    [lbl, "xfn_lnka18"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['ldr-x', 0, 29, 0],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            ("xfn_lnka18@6: " ++ Rx)
        ],
        [
            "a64-neg-ret-x29",
            true,
            xav_a64_dump("xfn_lnka19", [[lbl, "xfn_lnka19"], ['mov-rr', 0, 29], [ret]]),
            ("xfn_lnka19@2: " ++ Rx)
        ],
        [
            "a64-neg-ret-sp",
            true,
            xav_a64_dump("xfn_lnka20", [[lbl, "xfn_lnka20"], ['mov-rr', 0, 31], [ret]]),
            ("xfn_lnka20@2: " ++ Rx)
        ],
        [
            "a64-neg-ret-tc",
            true,
            xav_a64_dump("xfn_lnka21", [[lbl, "xfn_lnka21"], ['mov-rr', 0, 28], [ret]]),
            ("xfn_lnka21@2: " ++ Rx)
        ]
    ].

%% Frame-link positives (R141): the saved x30 and own stack words still load, a heap word still spills, a saved x29 only
%% compared with x29 stays harmless, and the compiled multi-value publication of the caller's frame pointer (a load of
%% the saved x29 stored as the multi-value marker [x28 + 224]) still verifies.
% local
% -spec xav_a64_frame_link_pos_cases() -> list().
xav_a64_frame_link_pos_cases() ->
    [
        [
            "a64-pos-link-saved-x30-compare",
            true,
            xav_a64_w6_framed("xfn_lnkb01", [['ldr-x', 9, 29, 8], ['cmp-i', 9, 0]])
        ],
        [
            "a64-pos-link-own-slot-reload",
            true,
            xav_a64_w6_framed(
                "xfn_lnkb02",
                [[movz, 9, 7, 0], ['str-x', 9, 31, 0], ['ldr-x', 10, 31, 0], ['mov-rr', 0, 10]]
            )
        ],
        [
            "a64-pos-link-heap-load-spill",
            true,
            xav_a64_w6_framed("xfn_lnkb03", [['ldr-x', 9, 0, 0], ['str-x', 9, 31, 0]])
        ],
        [
            "a64-pos-link-saved-x29-compare",
            true,
            xav_a64_w6_framed("xfn_lnkb04", [['ldr-x', 9, 29, 0], ['cmp-r', 9, 29]])
        ],
        [
            "a64-pos-link-mv-marker-caller-fp",
            true,
            xav_a64_w6_framed(
                "xfn_lnkb05",
                [[movz, 16, 2, 0], ['str-x', 16, 28, 216], ['ldr-x', 16, 29, 0], ['str-x', 16, 28, 224]]
            )
        ]
    ].

%% TC-link negatives (R141b): the multi-value marker [x28 + 224] holds the caller's frame pointer (any function may
%% publish its saved x29 there), so every reload of it, and of any other private TC word, is an unknown-offset pointer
%% or refused: an FP/SIMD load whose span leaves the plain-data TC ranges (single, pair, partial, through x28, a TC
%% pointer or a register offset, own x29, the TC base, the unwind record), an acquire or exclusive load through a TC
%% pointer, a register-offset load with x28, a TC pointer or an unknown-offset pointer as base or index, and GPR loads of
%% the xa-try / sandbox unwind record [344, 400) or of spans crossing a plain range's end.
% local
% -spec xav_a64_neg_tc_link_cases() -> list().
xav_a64_neg_tc_link_cases() ->
    Un = "store through unknown-offset frame/TC pointer x",
    Rx = "ret returns a frame/stack/TC pointer in x0",
    Es = "forbidden store escaping TC/frame/stack pointer to memory",
    Fp = "private thread-context word escapes into an FP/SIMD register",
    Pub = [['ldr-x', 16, 29, 0], ['str-x', 16, 28, 224]],
    [
        [
            "a64-neg-tcl-fp-ldr-d-marker",
            true,
            xav_a64_w6_framed(
                "xfn_tcla01",
                (Pub ++ [['ldr-d', 0, 28, 224], ['fmov-xd', 9, 0], [movz, 0, 4096, 0], ['str-x', 0, 9, 8]])
            ),
            ("xfn_tcla01@6: " ++ Fp)
        ],
        [
            "a64-neg-tcl-fp-ldr-d-marker-ret",
            true,
            xav_a64_w6_framed("xfn_tcla02", (Pub ++ [['ldr-d', 0, 28, 224], ['fmov-xd', 0, 0]])),
            ("xfn_tcla02@6: " ++ Fp)
        ],
        [
            "a64-neg-tcl-fp-ldp-d-span",
            true,
            xav_a64_w6_framed(
                "xfn_tcla03",
                (Pub ++ [['ldp-d-off', 0, 1, 28, 27], ['fmov-xd', 9, 1], [movz, 0, 4096, 0], ['str-x', 0, 9, 8]])
            ),
            ("xfn_tcla03@6: " ++ Fp)
        ],
        [
            "a64-neg-tcl-fp-ldur-q-span",
            true,
            xav_a64_w6_framed(
                "xfn_tcla04",
                (Pub ++ [['ldur-q', 0, 28, 216], ['v-umov-d', 9, 0, 1], [movz, 0, 4096, 0], ['str-x', 0, 9, 8]])
            ),
            ("xfn_tcla04@6: " ++ Fp)
        ],
        [
            "a64-neg-tcl-fp-ldur-s-halves",
            true,
            xav_a64_w6_framed(
                "xfn_tcla05",
                (Pub ++ [
                    ['ldur-s', 0, 28, 224],
                    ['ldur-s', 1, 28, 228],
                    ['fmov-xs', 9, 0],
                    ['fmov-xs', 10, 1],
                    ['orr-r-lsl', 0, 9, 10, 32]
                ])
            ),
            ("xfn_tcla05@6: " ++ Fp)
        ],
        [
            "a64-neg-tcl-fp-tc-alias",
            true,
            xav_a64_w6_framed(
                "xfn_tcla06",
                [
                    ['ldr-x', 16, 29, 0],
                    ['add-i', 11, 28, 224],
                    ['str-x', 16, 11, 0],
                    ['ldr-d', 0, 11, 0],
                    ['fmov-xd', 9, 0],
                    [movz, 0, 4096, 0],
                    ['str-x', 0, 9, 8]
                ]
            ),
            "xfn_tcla06@6: forbidden MV count/marker store through non-x28 TC copy [x28 + 224]"
        ],
        [
            "a64-neg-tcl-fp-tc-alias-load",
            true,
            xav_a64_w6_framed(
                "xfn_tcla06b",
                [
                    ['ldr-x', 16, 29, 0],
                    ['str-x', 16, 28, 224],
                    ['add-i', 11, 28, 224],
                    ['ldr-d', 0, 11, 0],
                    ['fmov-xd', 9, 0],
                    [movz, 0, 4096, 0],
                    ['str-x', 0, 9, 8]
                ]
            ),
            ("xfn_tcla06b@7: " ++ Fp)
        ],
        [
            "a64-neg-tcl-fp-own-x29",
            true,
            xav_a64_w6_framed(
                "xfn_tcla07",
                [
                    ['str-x', 29, 28, 224],
                    ['ldr-d', 0, 28, 224],
                    ['fmov-xd', 9, 0],
                    [movz, 0, 4096, 0],
                    ['str-x', 0, 9, 8]
                ]
            ),
            ("xfn_tcla07@5: " ++ Fp)
        ],
        [
            "a64-neg-tcl-fp-tc-base",
            true,
            xav_a64_w6_framed(
                "xfn_tcla08",
                [['ldr-d', 0, 28, 0], ['fmov-xd', 9, 0], [movz, 0, 0, 0], ['str-x', 0, 9, 208]]
            ),
            ("xfn_tcla08@4: " ++ Fp)
        ],
        [
            "a64-neg-tcl-fp-ldp-q-span",
            true,
            xav_a64_w6_framed(
                "xfn_tcla09",
                (Pub ++ [['ldp-q-off', 0, 1, 28, 13], ['fmov-xd', 9, 1], [movz, 0, 4096, 0], ['str-x', 0, 9, 8]])
            ),
            ("xfn_tcla09@6: " ++ Fp)
        ],
        [
            "a64-neg-tcl-fp-unwind-record",
            true,
            xav_a64_w6_framed(
                "xfn_tcla10",
                [['ldr-d', 0, 28, 344], ['fmov-xd', 9, 0], [movz, 0, 4096, 0], ['str-x', 0, 9, 8]]
            ),
            ("xfn_tcla10@4: " ++ Fp)
        ],
        [
            "a64-neg-tcl-ldar-marker",
            true,
            xav_a64_w6_framed(
                "xfn_tclb01",
                (Pub ++ [['add-i', 10, 28, 224], ['ldar-x', 9, 10], [movz, 0, 4096, 0], ['str-x', 0, 9, 8]])
            ),
            ("xfn_tclb01@9: " ++ Un ++ "9")
        ],
        [
            "a64-neg-tcl-ldaxr-marker",
            true,
            xav_a64_w6_framed(
                "xfn_tclb02",
                (Pub ++ [['add-i', 10, 28, 224], ['ldaxr-x', 9, 10], [movz, 0, 4096, 0], ['str-x', 0, 9, 8]])
            ),
            ("xfn_tclb02@9: " ++ Un ++ "9")
        ],
        [
            "a64-neg-tcl-ldar-w-halves",
            true,
            xav_a64_w6_framed(
                "xfn_tclb03",
                (Pub ++ [
                    ['add-i', 10, 28, 224],
                    ['ldar-w', 9, 10],
                    ['add-i', 11, 28, 228],
                    ['ldar-w', 12, 11],
                    ['orr-r-lsl', 9, 9, 12, 32],
                    [movz, 0, 4096, 0],
                    ['str-x', 0, 9, 8]
                ])
            ),
            ("xfn_tclb03@12: " ++ Un ++ "9")
        ],
        [
            "a64-neg-tcl-ldar-ret",
            true,
            xav_a64_w6_framed("xfn_tclb04", (Pub ++ [['add-i', 10, 28, 224], ['ldar-x', 0, 10]])),
            ("xfn_tclb04@10: " ++ Rx)
        ],
        [
            "a64-neg-tcl-ldar-tc-base",
            true,
            xav_a64_w6_framed("xfn_tclb05", [['ldar-x', 9, 28], [movz, 0, 0, 0], ['str-x', 0, 9, 208]]),
            ("xfn_tclb05@6: " ++ Un ++ "9")
        ],
        [
            "a64-neg-tcl-ldr-rx-base-ret",
            true,
            xav_a64_w6_framed("xfn_tclc01", (Pub ++ [[movz, 10, 224, 0], ['ldr-rx', 0, 28, 10, 0]])),
            ("xfn_tclc01@10: " ++ Rx)
        ],
        [
            "a64-neg-tcl-ldr-rx-index-ret",
            true,
            xav_a64_w6_framed("xfn_tclc02", (Pub ++ [[movz, 10, 224, 0], ['ldr-rx', 0, 10, 28, 0]])),
            ("xfn_tclc02@10: " ++ Rx)
        ],
        [
            "a64-neg-tcl-ldr-rx-heap-launder",
            true,
            xav_a64_w6_framed(
                "xfn_tclc03",
                (Pub ++ [
                    [movz, 10, 224, 0],
                    ['ldr-rx', 9, 28, 10, 0],
                    ['str-x', 9, 0, 0],
                    ['ldr-x', 11, 0, 0],
                    [movz, 0, 4096, 0],
                    ['str-x', 0, 11, 8]
                ])
            ),
            ("xfn_tclc03@8: " ++ Es)
        ],
        [
            "a64-neg-tcl-ldr-rd-heap-launder",
            true,
            xav_a64_w6_framed(
                "xfn_tclc04",
                (Pub ++ [
                    [movz, 10, 224, 0],
                    ['ldr-rd', 0, 28, 10, 0],
                    ['fmov-xd', 9, 0],
                    ['str-x', 9, 0, 0],
                    ['ldr-x', 11, 0, 0],
                    [movz, 0, 4096, 0],
                    ['str-x', 0, 11, 8]
                ])
            ),
            ("xfn_tclc04@7: " ++ Fp)
        ],
        [
            "a64-neg-tcl-ldr-rx-tc-alias-ret",
            true,
            xav_a64_w6_framed(
                "xfn_tclc05",
                (Pub ++ [['add-i', 11, 28, 200], [movz, 10, 24, 0], ['ldr-rx', 0, 11, 10, 0]])
            ),
            ("xfn_tclc05@11: " ++ Rx)
        ],
        [
            "a64-neg-tcl-ldr-rx-unk-index-ret",
            true,
            xav_a64_w6_framed(
                "xfn_tclc06",
                (Pub ++ [['ldr-x', 12, 28, 224], [movz, 10, 0, 0], ['ldr-rx', 0, 10, 12, 0]])
            ),
            ("xfn_tclc06@11: " ++ Rx)
        ],
        [
            "a64-neg-tcl-unwind-host-x29",
            true,
            xav_a64_w6_framed("xfn_tcld01", [['ldr-x', 9, 28, 344], [movz, 0, 4096, 0], ['str-x', 0, 9, 8]]),
            ("xfn_tcld01@6: " ++ Un ++ "9")
        ],
        [
            "a64-neg-tcl-unwind-host-sp-ret",
            true,
            xav_a64_w6_framed("xfn_tcld02", [['ldr-x', 0, 28, 352]]),
            ("xfn_tcld02@7: " ++ Rx)
        ],
        [
            "a64-neg-tcl-span-crosses-344",
            true,
            xav_a64_w6_framed("xfn_tcld03", [['add-i', 11, 28, 320], ['ldur-x', 9, 11, 20], ['str-x', 9, 0, 0]]),
            ("xfn_tcld03@6: " ++ Es)
        ],
        [
            "a64-neg-tcl-span-crosses-8704",
            true,
            xav_a64_w6_framed(
                "xfn_tcld04",
                [
                    ['add-i', 11, 28, 4095],
                    ['add-i', 11, 11, 4095],
                    ['add-i', 11, 11, 510],
                    ['ldur-x', 9, 11, 0],
                    ['str-x', 9, 0, 0]
                ]
            ),
            ("xfn_tcld04@8: " ++ Es)
        ]
    ].

%% TC-link positives (R141b): plain-data TC words still load into GPR and FP/SIMD registers (single, pair, partial and
%% acquire loads, spans ending exactly at a range's end) and spill to the heap, and a GPR reload of the multi-value
%% marker may still be compared.
% local
% -spec xav_a64_tc_link_pos_cases() -> list().
xav_a64_tc_link_pos_cases() ->
    [
        [
            "a64-pos-tcl-fp-plain",
            true,
            xav_a64_w6_framed(
                "xfn_tclp01",
                [
                    ['ldr-d', 0, 28, 232],
                    ['ldr-q', 1, 28, 512],
                    ['ldp-d-off', 2, 3, 28, 29],
                    ['ldur-s', 4, 28, 216],
                    ['ldr-d', 5, 28, 328],
                    ['ldp-q-off', 6, 7, 28, 33]
                ]
            )
        ],
        [
            "a64-pos-tcl-acquire-plain",
            true,
            xav_a64_w6_framed(
                "xfn_tclp02",
                [
                    ['add-i', 10, 28, 232],
                    ['ldar-x', 9, 10],
                    ['str-x', 9, 0, 0],
                    ['add-i', 11, 28, 512],
                    ['ldaxr-w', 12, 11],
                    ['str-x', 12, 0, 8]
                ]
            )
        ],
        [
            "a64-pos-tcl-gpr-plain",
            true,
            xav_a64_w6_framed(
                "xfn_tclp03",
                [
                    ['ldr-x', 9, 28, 216],
                    ['str-x', 9, 0, 0],
                    ['ldr-x', 10, 28, 336],
                    ['str-x', 10, 0, 8],
                    ['ldr-x', 11, 28, 320],
                    ['str-x', 11, 0, 16],
                    ['add-i12', 13, 28, 15],
                    ['ldr-x', 12, 13, 4056],
                    ['str-x', 12, 0, 24]
                ]
            )
        ],
        [
            "a64-pos-tcl-span-edges",
            true,
            xav_a64_w6_framed(
                "xfn_tclp04",
                [
                    ['ldr-x', 9, 28, 256],
                    ['str-x', 9, 0, 0],
                    ['ldr-x', 10, 28, 8696],
                    ['str-x', 10, 0, 8],
                    ['ldr-x', 11, 28, 496],
                    ['str-x', 11, 0, 16],
                    ['ldr-x', 12, 28, 168],
                    ['str-x', 12, 0, 24]
                ]
            )
        ],
        [
            "a64-pos-tcl-marker-compare",
            true,
            xav_a64_w6_framed("xfn_tclp05", [['ldr-x', 16, 28, 224], ['cmp-r', 16, 29]])
        ]
    ].

%% Negatives (R141c): an `adr-lbl` result holds a symbolic code-address marker, never a byte offset, so adding one
%% label address to x28, x29, sp or an exact stack pointer and subtracting another (both markers cancel in the verifier,
%% not at run time) yields an unknown-offset pointer; and a catch handler starts with x9 (the popped record), x19..x25
%% and every x8..x27 that held a frame, TC or catch pointer before the throw as unknown-offset pointers, and x16 (the
%% handler address) static-address tainted.
% local
% -spec xav_a64_neg_r141c_cases() -> list().
xav_a64_neg_r141c_cases() ->
    Un = "store through unknown-offset frame/TC pointer x",
    Rx = "ret returns a frame/stack/TC pointer in x0",
    Es = "forbidden store escaping TC/frame/stack pointer to memory",
    Pub = [['ldr-x', 16, 29, 0], ['str-x', 16, 28, 224]],
    Lb = [[lbl, ".L1"], [nop], [nop], [lbl, ".L2"], ['adr-lbl', 11, ".L1"], ['adr-lbl', 12, ".L2"]],
    Ld = [['str-x', 9, 0, 0], ['ldr-x', 11, 0, 0], [movz, 0, 4096, 0], ['str-x', 0, 11, 8]],
    [
        [
            "a64-neg-r141c-lbl-tc-marker-ret",
            true,
            xav_a64_w6_framed(
                "xfn_r141c01",
                (Pub ++ (Lb ++ [['add-r', 10, 28, 11], ['sub-r', 10, 10, 12], ['ldr-x', 0, 10, 232]]))
            ),
            ("xfn_r141c01@17: " ++ Rx)
        ],
        [
            "a64-neg-r141c-lbl-tc-marker-launder",
            true,
            xav_a64_w6_framed(
                "xfn_r141c02",
                (Pub ++ (Lb ++ ([['add-r', 10, 28, 11], ['sub-r', 10, 10, 12], ['ldr-x', 9, 10, 232]] ++ Ld)))
            ),
            ("xfn_r141c02@15: " ++ Es)
        ],
        [
            "a64-neg-r141c-lbl-tc-marker-fp",
            true,
            xav_a64_w6_framed(
                "xfn_r141c03",
                (Pub ++ (Lb ++ [['add-r', 10, 28, 11], ['sub-r', 10, 10, 12], ['ldr-d', 0, 10, 232], ['fmov-xd', 0, 0]]))
            ),
            "xfn_r141c03@14: saved frame link escapes into an FP/SIMD register"
        ],
        [
            "a64-neg-r141c-lbl-x29-link",
            true,
            xav_a64_w6_framed(
                "xfn_r141c04",
                (Lb ++ ([['add-r', 10, 29, 12], ['sub-r', 10, 10, 11], ['ldur-x', 9, 10, -8]] ++ Ld))
            ),
            ("xfn_r141c04@13: " ++ Es)
        ],
        [
            "a64-neg-r141c-lbl-unwind-record",
            true,
            xav_a64_w6_framed(
                "xfn_r141c05",
                (Lb ++ ([['add-r', 10, 28, 12], ['sub-r', 10, 10, 11], ['ldr-x', 9, 10, 336]] ++ Ld))
            ),
            ("xfn_r141c05@13: " ++ Es)
        ],
        [
            "a64-neg-r141c-lbl-fn-entry",
            true,
            xav_a64_dump2(
                "xfn_r141c06",
                [
                    [lbl, "xfn_r141c06"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['ldr-x', 16, 29, 0],
                    ['str-x', 16, 28, 224],
                    ['adr-lbl', 11, "xfn_w6sib"],
                    ['adr-lbl', 12, "xfn_r141c06"],
                    ['add-r', 10, 28, 11],
                    ['sub-r', 10, 10, 12],
                    ['ldr-x', 0, 10, 232],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            ("xfn_r141c06@11: " ++ Rx)
        ],
        [
            "a64-neg-r141c-lbl-sp-ext",
            true,
            xav_a64_dump(
                "xfn_r141c07",
                [[lbl, "xfn_r141c07"] | al_cons(['sub-i', 31, 31, 16], (Lb ++ [
                    ['add-ext', 10, 31, 12],
                    ['sub-ext', 10, 10, 11],
                    ['ldr-x', 0, 10, 8],
                    ['add-i', 31, 31, 16],
                    [ret]
                ]))]
            ),
            ("xfn_r141c07@12: " ++ Rx)
        ],
        [
            "a64-neg-r141c-catch-x19-link",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r141c08",
                [['ldr-x', 19, 29, 0], [b, "rt_prim_oob"]],
                [[movz, 0, 4096, 0], ['str-x', 0, 19, 8]]
            ),
            ("xfn_r141c08@38: " ++ Un ++ "19")
        ],
        [
            "a64-neg-r141c-catch-x20-tc",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r141c09",
                [['mov-rr', 20, 28], [b, "rt_prim_oob"]],
                [[movz, 0, 0, 0], ['str-x', 0, 20, 496]]
            ),
            ("xfn_r141c09@38: " ++ Un ++ "20")
        ],
        [
            "a64-neg-r141c-catch-x19-ret",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r141c10",
                [['ldr-x', 19, 29, 0], [bl, "rt_b_car"], ['ldur-x', 19, 29, -16]],
                [['mov-rr', 0, 19]]
            ),
            ("xfn_r141c10@50: " ++ Rx)
        ],
        [
            "a64-neg-r141c-catch-x9-record",
            true,
            xav_a64_r141c_x9_catch("xfn_r141c11", [[movz, 0, 0, 0], ['str-x', 0, 9, 24]]),
            ("xfn_r141c11@38: " ++ Un ++ "9")
        ],
        [
            "a64-neg-r141c-catch-x22-thrower",
            true,
            xav_a64_w6_catch_fn("xfn_r141c16", [[bl, "rt_b_car"]], [[movz, 0, 0, 0], ['str-x', 0, 22, 0]]),
            ("xfn_r141c16@37: " ++ Un ++ "22")
        ],
        [
            "a64-neg-r141c-catch-x10-scratch",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r141c12",
                [['ldr-x', 10, 29, 0], [bl, "rt_b_car"]],
                [[movz, 0, 4096, 0], ['str-x', 0, 10, 8]]
            ),
            ("xfn_r141c12@38: " ++ Un ++ "10")
        ],
        [
            "a64-neg-r141c-catch-x11-trap",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r141c13",
                [['add-i', 11, 29, 0], [cbz, 4, "rt_prim_oob"]],
                [[movz, 0, 0, 0], ['str-x', 0, 11, 8]]
            ),
            ("xfn_r141c13@38: " ++ Un ++ "11")
        ],
        [
            "a64-neg-r141c-catch-x21-stack",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r141c14",
                [['add-i', 21, 31, 0], [bl, "rt_b_car"], ['ldur-x', 21, 29, -32]],
                [[movz, 0, 0, 0], ['str-x', 0, 21, 0]]
            ),
            ("xfn_r141c14@39: " ++ Un ++ "21")
        ],
        [
            "a64-neg-r141c-catch-x16-label",
            true,
            xav_a64_w6_catch_fn("xfn_r141c15", [[bl, "rt_b_car"]], [[movz, 0, 0, 0], ['str-x', 0, 16, 0]]),
            "xfn_r141c15@37: forbidden store through static code/data label address x16"
        ]
    ].

%% Build `xav-a64-w6-catch-fn` around the protected call `bl rt_b_car` with an x9 write ahead of the prologue, so a
%% handler that reads x9 does not make the function an entry reader of a closure environment.
% local
% -spec xav_a64_r141c_x9_catch(string(), list()) -> list().
xav_a64_r141c_x9_catch(Fname, Hnd) ->
    Is = al_nth(4, al_car(al_nth(4, xav_a64_w6_catch_fn(Fname, [[bl, "rt_b_car"]], Hnd)))),
    xav_a64_dump(Fname, [al_car(Is) | al_cons([movz, 9, 0, 0], al_cdr(Is))]).

%% Positives (R141c): non-negative constants still give exact TC and frame offsets, and a handler may use the delivered
%% x0 and rewrite x9 and the callee-saved registers while pre-throw pointers it never reads stay unused.
% local
% -spec xav_a64_r141c_pos_cases() -> list().
xav_a64_r141c_pos_cases() ->
    [
        [
            "a64-pos-r141c-const-offsets",
            true,
            xav_a64_w6_framed(
                "xfn_r141cp1",
                [
                    [movz, 11, 232, 0],
                    ['add-r', 10, 28, 11],
                    ['ldr-x', 0, 10, 0],
                    [movz, 11, 16, 0],
                    ['add-r', 10, 31, 11],
                    ['str-x', 0, 10, 0],
                    [movz, 11, 8, 0],
                    ['sub-r', 10, 29, 11],
                    ['str-x', 0, 10, 0]
                ]
            )
        ],
        [
            "a64-pos-r141c-catch-handler",
            true,
            xav_a64_r141c_x9_catch(
                "xfn_r141cp2",
                [['mov-rr', 3, 0], [movz, 9, 1, 0], [movz, 19, 0, 0], ['orr-r', 0, 19, 9], ['str-x', 3, 31, 0]]
            )
        ],
        [
            "a64-pos-r141c-catch-unused-ptrs",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r141cp3",
                [['ldr-x', 1, 29, 0], ['add-i', 11, 29, 0], ['mov-rr', 12, 28], [bl, "rt_b_car"]],
                [['mov-rr', 3, 0]]
            )
        ],
        [
            "a64-pos-r141c-catch-mv-receive",
            true,
            xav_a64_w6_catch_fn(
                "xfn_r141cp4",
                [[bl, "rt_b_car"]],
                [
                    ['ldp-off', 17, 16, 28, 27],
                    ['cmp-r', 16, 29],
                    [movz, 16, 7, 0],
                    ['ccmp-i', 17, 1, 4, "eq"],
                    [csel, 1, 1, 16, "gt"],
                    ['ccmp-i', 17, 2, 4, "gt"],
                    [csel, 2, 2, 16, "gt"],
                    ['str-x', 31, 28, 224],
                    ['stp-off', 1, 2, 0, 0]
                ]
            )
        ]
    ].

%% Run all synthetic positive AArch64 fixtures under Tier A (and Tier B where marked).
% local
% -spec xav_a64_run_pos_loop(list(), list(), list(), integer()) -> {boolean(), integer(), string() | nil}.
xav_a64_run_pos_loop(Cases, RtA, RtB, Cnt) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> {values, true, Cnt, nil};
        false ->
            C = al_car(Cases),
            Nm = al_nth(0, C),
            AlsoB = al_nth(1, C),
            Dump = al_nth(2, C),
            {values, Ok1, M1, _A1, _F1, _I1} = xav_a64_verify_form_rt(Dump, RtA),
            case (Ok1 =:= nil orelse Ok1 =:= []) of
                true -> {values, nil, Cnt, ("A64 positive failed (Tier A): " ++ Nm ++ " -> " ++ M1)};
                false -> case al_truthy(AlsoB) of
                    true -> {values, Ok2, M2, _A2, _F2, _I2} = xav_a64_verify_form_rt(Dump, RtB),
                    case (Ok2 =:= nil orelse Ok2 =:= []) of
                        true -> {values, nil, Cnt, ("A64 positive failed (Tier B): " ++ Nm ++ " -> " ++ M2)};
                        false -> xav_a64_run_pos_loop(al_cdr(Cases), RtA, RtB, al_wrap((Cnt + 1)))
                    end;
                    false -> xav_a64_run_pos_loop(al_cdr(Cases), RtA, RtB, al_wrap((Cnt + 1)))
                end
            end
    end.

%% Run all synthetic negative AArch64 fixtures and verify every case fails with its expected substring.
% local
% -spec xav_a64_run_neg_loop(list(), list(), list(), integer()) -> {boolean(), integer(), string() | nil}.
xav_a64_run_neg_loop(Cases, RtA, RtB, Cnt) ->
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
            {values, Ok, Msg, _A, _F, _I} = xav_a64_verify_form_rt(Dump, Tbls),
            case al_truthy(Ok) of
                true -> {values, nil, Cnt, ("A64 negative unexpectedly passed: " ++ Nm)};
                false -> case (not al_truthy(xav_str_contains_p(Msg, Want))) of
                    true -> {values, nil, Cnt, ("A64 negative wrong reason: " ++ Nm ++ " (want \"" ++ Want ++ "\", got \"" ++ Msg ++ "\")")};
                    false -> xav_a64_run_neg_loop(al_cdr(Cases), RtA, RtB, al_wrap((Cnt + 1)))
                end
            end
    end.

%% Extract the quoted Typed Alien-S module list from `(def xa-os-s-kernel-mod-src () '(...))` in `forms`.
% local
xav_a64_find_os_s_mod(Forms) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> nil;
        false -> case al_truthy(begin
            F = al_car(Forms),
            ((is_list(F) andalso F =/= []) andalso
                (xav_list_len(F) >= 4) andalso
                (xav_air_id(al_nth(0, F)) =:= "def") andalso
                (xav_air_id(al_nth(1, F)) =:= "xa-os-s-kernel-mod-src") andalso
                al_pairp(al_nth(3, F)) andalso
                (xav_air_id(al_car(al_nth(3, F))) =:= "quote"))
        end) of
            true -> al_nth(1, al_nth(3, al_car(Forms)));
            false -> xav_a64_find_os_s_mod(al_cdr(Forms))
        end
    end.

%% Serialize a list of top-level forms into newline-separated S-expression source text.
% local
% -spec xav_a64_forms_to_src_loop(list(), list()) -> string().
xav_a64_forms_to_src_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> xav_a64_forms_to_src_loop(al_cdr(Xs), ["\n" | al_cons(format_sexp(al_car(Xs)), Acc)])
    end.

%% Verify real compiled AArch64 MIR dumps of `examples/hello_pure.aln`, `examples/alien_os/os_kernel.aln`
%% (Tier B --strict-unpriv), and `tests/alien_s_os_selftest.aln` Layer-0 kernel module (Tier B --strict-unpriv).
% local
% !caps: (!fs !exec !try)
% -spec xav_a64_run_real_dumps(string(), string(), list(), list(), any()) -> {boolean(), integer(), integer(), list(), string() | nil}.
xav_a64_run_real_dumps(Comp, Td, RtA, RtB, Verbose) ->
    OsPath = "examples/alien_os/os_kernel.aln",
    SPath = "tests/alien_s_os_selftest.aln",
    HpPath = "examples/hello_pure.aln",
    OsBundle = xav_path_join(Td, "a64_os_kernel_bundle.aln"),
    SModFile = xav_path_join(Td, "a64_alien_s_os_mod.aln"),
    case (not (al_truthy(xav_file_exists_p(HpPath)) andalso
        al_truthy(xav_file_exists_p(OsPath)) andalso
        al_truthy(xav_file_exists_p(SPath)) andalso
        al_truthy(xav_file_exists_p("lib/json_scan.aln")) andalso
        al_truthy(xav_file_exists_p("lib/json.aln")) andalso
        al_truthy(xav_file_exists_p("lib/str.aln")) andalso
        al_truthy(xav_file_exists_p("lib/os_sys.aln")) andalso
        al_truthy(xav_file_exists_p("lib/os_vfs.aln")))) of
        true -> {values, nil, 0, 0, nil, "missing real AArch64 self-test source file"};
        false -> OsSrc = bytes_concat(
            [
                read_file("lib/json_scan.aln"),
                "\n",
                read_file("lib/json.aln"),
                "\n",
                read_file("lib/str.aln"),
                "\n",
                read_file("lib/os_sys.aln"),
                "\n",
                read_file("lib/os_vfs.aln"),
                "\n",
                read_file(OsPath)
            ]
        ),
        _W1 = write_file(OsBundle, OsSrc),
        SParsed = parse_lisp(read_file(SPath)),
        SMod = xav_a64_find_os_s_mod(SParsed),
        case (not (is_list(SMod) andalso SMod =/= [])) of
            true -> {values, nil, 0, 0, nil, "could not extract xa-os-s-kernel-mod-src from tests/alien_s_os_selftest.aln"};
            false ->
                _W2 = write_file(SModFile, xav_a64_forms_to_src_loop(SMod, nil)),
                {values, Ok1, M1, _A1, Mf1, Mi1} = xav_a64_verify_lisp_rt(Comp, HpPath, Td, "st_a64_hp", nil, RtA),
                case (Ok1 =:= nil orelse Ok1 =:= []) of
                    true -> {values, nil, 0, 0, nil, ("A64 real dump hello_pure -O1 failed: " ++ M1)};
                    false ->
                        {values, Ok2, M2, _A2, Mf2, Mi2} = xav_a64_verify_lisp_rt(Comp, OsBundle, Td, "st_a64_os_o1", nil, RtB),
                        case (Ok2 =:= nil orelse Ok2 =:= []) of
                            true -> {values, nil, 0, 0, nil, ("A64 real dump os_kernel -O1 (--strict-unpriv) failed: " ++ M2)};
                            false ->
                                {values, Ok3, M3, _A3, Mf3, Mi3} = xav_a64_verify_lisp_rt(Comp, OsBundle, Td, "st_a64_os_o2", true, RtB),
                                case (Ok3 =:= nil orelse Ok3 =:= []) of
                                    true -> {values, nil, 0, 0, nil, ("A64 real dump os_kernel -O2 (--strict-unpriv) failed: " ++ M3)};
                                    false ->
                                        {values, Ok4, M4, _A4, Mf4, Mi4} = xav_a64_verify_s_lisp_rt(Comp, SModFile, Td, "st_a64_s_os", RtB),
                                        case (Ok4 =:= nil orelse Ok4 =:= []) of
                                            true -> {values, nil, 0, 0, nil, ("A64 real dump alien_s_os_selftest (--strict-unpriv) failed: " ++ M4)};
                                            false ->
                                                TotF = al_wrap((Mf1 + al_wrap((Mf2 + al_wrap((Mf3 + Mf4)))))),
                                                TotI = al_wrap((Mi1 + al_wrap((Mi2 + al_wrap((Mi3 + Mi4)))))),
                                                Logs = case al_truthy(Verbose) of
                                                    true ->
                                                        [
                                                            ("  [OK] A64 hello_pure -O1: fns=" ++ al_str(Mf1) ++ " insts=" ++ al_str(Mi1)),
                                                            ("  [OK] A64 os_kernel -O1 (--strict-unpriv): fns=" ++ al_str(Mf2) ++ " insts=" ++ al_str(Mi2)),
                                                            ("  [OK] A64 os_kernel -O2 (--strict-unpriv): fns=" ++ al_str(Mf3) ++ " insts=" ++ al_str(Mi3)),
                                                            ("  [OK] A64 alien_s_os_selftest (--strict-unpriv): fns=" ++ al_str(Mf4) ++ " insts=" ++ al_str(Mi4))
                                                        ];
                                                    false -> nil
                                                end,
                                                {values, true, TotF, TotI, Logs, nil}
                                        end
                                end
                        end
                end
        end
    end.

%% AArch64 negative cases refusing the x86-64-only raw-pointer vector scratch helpers (direct `bl` and `adr-lbl`).
% local
% -spec xav_a64_neg_vscr_cases() -> list().
xav_a64_neg_vscr_cases() ->
    [
        [
            "a64-neg-vscr-fma-v2f64",
            true,
            xav_a64_w6_framed("xfn_a64vscr1", [['add-i', 0, 29, 0], [bl, "rt_fma_soft_v2f64"], [movz, 0, 7, 0]]),
            "x86-64-only scratch helper on AArch64: rt_fma_soft_v2f64"
        ],
        [
            "a64-neg-vscr-fma-v4f32",
            true,
            xav_a64_w6_framed("xfn_a64vscr2", [['add-i', 0, 29, 0], [bl, "rt_fma_soft_v4f32"], [movz, 0, 7, 0]]),
            "x86-64-only scratch helper on AArch64: rt_fma_soft_v4f32"
        ],
        [
            "a64-neg-vscr-f16-narrow",
            true,
            xav_a64_w6_framed("xfn_a64vscr3", [['mov-rr', 0, 28], [bl, "rt_f16_narrow_v"], [movz, 0, 7, 0]]),
            "x86-64-only scratch helper on AArch64: rt_f16_narrow_v"
        ],
        [
            "a64-neg-vscr-f16-widen",
            true,
            xav_a64_w6_framed(
                "xfn_a64vscr4",
                [['add-i', 0, 29, 0], [movz, 1, 999, 0], [bl, "rt_f16_widen_v"], [movz, 0, 7, 0]]
            ),
            "x86-64-only scratch helper on AArch64: rt_f16_widen_v"
        ],
        [
            "a64-neg-vscr-adr-lbl",
            true,
            xav_a64_w6_framed("xfn_a64vscr5", [['adr-lbl', 10, "rt_fma_soft_v2f64"], [movz, 0, 7, 0]]),
            "forbidden adr-lbl of runtime data or internal label: rt_fma_soft_v2f64"
        ]
    ].

%% Synthetic AArch64 CT-verifier SIMD taint cases: secret in vn (pos 3) or vm (pos 4) must taint public vd (pos 2)
%% through v-smin/v-smax/v-sub/v-and and trip the cbz sink, and v-fsub must reject a secret operand as an FP sink.
% local
% -spec xav_a64_ct_simd_cases() -> list().
xav_a64_ct_simd_cases() ->
    [
        [
            "a64-ct-v-smin-vn",
            "xfn_ct_smin1",
            "secret",
            [
                [lbl, "xfn_ct_smin1"],
                ['fmov-dx', 1, 0],
                ['v-movi0', 2],
                ['v-movi0', 3],
                ['v-smin', s4, 3, 1, 2],
                ['fmov-xd', 2, 3],
                [cbz, 2, "L1"],
                [lbl, "L1"],
                [ret]
            ]
        ],
        [
            "a64-ct-v-smin-vm",
            "xfn_ct_smin2",
            "secret",
            [
                [lbl, "xfn_ct_smin2"],
                ['fmov-dx', 1, 0],
                ['v-movi0', 2],
                ['v-movi0', 3],
                ['v-smin', s4, 3, 2, 1],
                ['fmov-xd', 2, 3],
                [cbz, 2, "L1"],
                [lbl, "L1"],
                [ret]
            ]
        ],
        [
            "a64-ct-v-smax-vn",
            "xfn_ct_smax1",
            "secret",
            [
                [lbl, "xfn_ct_smax1"],
                ['fmov-dx', 1, 0],
                ['v-movi0', 2],
                ['v-movi0', 3],
                ['v-smax', s4, 3, 1, 2],
                ['fmov-xd', 2, 3],
                [cbz, 2, "L1"],
                [lbl, "L1"],
                [ret]
            ]
        ],
        [
            "a64-ct-v-smax-vm",
            "xfn_ct_smax2",
            "secret",
            [
                [lbl, "xfn_ct_smax2"],
                ['fmov-dx', 1, 0],
                ['v-movi0', 2],
                ['v-movi0', 3],
                ['v-smax', s4, 3, 2, 1],
                ['fmov-xd', 2, 3],
                [cbz, 2, "L1"],
                [lbl, "L1"],
                [ret]
            ]
        ],
        [
            "a64-ct-v-sub-vn",
            "xfn_ct_sub1",
            "secret",
            [
                [lbl, "xfn_ct_sub1"],
                ['fmov-dx', 1, 0],
                ['v-movi0', 2],
                ['v-movi0', 3],
                ['v-sub', s4, 3, 1, 2],
                ['fmov-xd', 2, 3],
                [cbz, 2, "L1"],
                [lbl, "L1"],
                [ret]
            ]
        ],
        [
            "a64-ct-v-sub-vm",
            "xfn_ct_sub2",
            "secret",
            [
                [lbl, "xfn_ct_sub2"],
                ['fmov-dx', 1, 0],
                ['v-movi0', 2],
                ['v-movi0', 3],
                ['v-sub', s4, 3, 2, 1],
                ['fmov-xd', 2, 3],
                [cbz, 2, "L1"],
                [lbl, "L1"],
                [ret]
            ]
        ],
        [
            "a64-ct-v-and-vn",
            "xfn_ct_and1",
            "secret",
            [
                [lbl, "xfn_ct_and1"],
                ['fmov-dx', 1, 0],
                ['v-movi0', 2],
                ['v-movi0', 3],
                ['v-and', b16, 3, 1, 2],
                ['fmov-xd', 2, 3],
                [cbz, 2, "L1"],
                [lbl, "L1"],
                [ret]
            ]
        ],
        [
            "a64-ct-v-and-vm",
            "xfn_ct_and2",
            "secret",
            [
                [lbl, "xfn_ct_and2"],
                ['fmov-dx', 1, 0],
                ['v-movi0', 2],
                ['v-movi0', 3],
                ['v-and', b16, 3, 2, 1],
                ['fmov-xd', 2, 3],
                [cbz, 2, "L1"],
                [lbl, "L1"],
                [ret]
            ]
        ],
        [
            "a64-ct-v-fsub-fp-sink",
            "xfn_ct_fsub1",
            "floating-point MIR opcode v-fsub",
            [
                [lbl, "xfn_ct_fsub1"],
                ['fmov-dx', 1, 0],
                ['v-movi0', 2],
                ['v-movi0', 3],
                ['v-fsub', s4, 3, 1, 2],
                [ret]
            ]
        ]
    ].

%% Run every AArch64 CT SIMD taint case via `xcb-check-mir`, asserting each rejects with its expected violation substring.
% local
% -spec xav_a64_run_ct_simd_loop(list(), list(), integer()) -> {boolean(), integer(), string() | nil}.
xav_a64_run_ct_simd_loop(Cases, RtA, Cnt) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> {values, true, Cnt, nil};
        false ->
            C = al_car(Cases),
            Nm = al_nth(0, C),
            Lbl = al_nth(1, C),
            Want = al_nth(2, C),
            Insts = al_nth(3, C),
            Mir = [[Lbl, 0, 0, true, Insts]],
            {values, Ok, Msg, Viols} = xcb_check_mir(nil, Mir, Lbl, [0], #{}, nil, RtA, "a64"),
            Joined = bytes_concat(xav_list_fold(fun(Acc, V) -> [al_str(V) | al_cons(" ", Acc)] end, nil, Viols)),
            case al_truthy(Ok) of
                true -> {values, nil, Cnt, ("A64 CT SIMD negative unexpectedly passed: " ++ Nm)};
                false -> case (not al_truthy(xav_str_contains_p(Joined, Want))) of
                    true -> {values, nil, Cnt, ("A64 CT SIMD wrong reason: " ++ Nm ++ " (want \"" ++ Want ++ "\", got \"" ++ Joined ++ "\" / " ++ Msg ++ ")")};
                    false -> xav_a64_run_ct_simd_loop(al_cdr(Cases), RtA, al_wrap((Cnt + 1)))
                end
            end
    end.

%% Positive A64-W2 D4a fixtures: fixed-op TTBR0_EL1, TLBI ASIDE1IS/VAE1IS, DAIFSet/Clr #2, SGI, CNTVCT in non-strict mode.
% local
% -spec xav_a64_w2_d4a_pos_cases() -> list().
xav_a64_w2_d4a_pos_cases() ->
    [
        [
            "a64-pos-d4a-ttbr0",
            nil,
            xav_a64_dump(
                "xfn_a64w2p1",
                [[lbl, "xfn_a64w2p1"], ['mrs-sysreg', 1, 16640], ['msr-sysreg', 0, 16640], [isb], [ret]]
            )
        ],
        [
            "a64-pos-d4a-tlbi-asid",
            nil,
            xav_a64_dump(
                "xfn_a64w2p2",
                [[lbl, "xfn_a64w2p2"], ['dsb-ishst'], ['tlbi-aside1is', 0], ['dsb-ish'], [isb], [ret]]
            )
        ],
        [
            "a64-pos-d4a-tlbi-va",
            nil,
            xav_a64_dump(
                "xfn_a64w2p3",
                [[lbl, "xfn_a64w2p3"], ['dsb-ishst'], ['tlbi-vae1is', 0], ['dsb-ish'], [isb], [ret]]
            )
        ],
        [
            "a64-pos-d4a-daif-irq",
            nil,
            xav_a64_dump("xfn_a64w2p4", [[lbl, "xfn_a64w2p4"], ['msr-daifset', 2], ['msr-daifclr', 2], [ret]])
        ],
        [
            "a64-pos-d4a-sgi-cntvct",
            nil,
            xav_a64_dump(
                "xfn_a64w2p5",
                [
                    [lbl, "xfn_a64w2p5"],
                    ['mrs-sysreg', 0, 24322],
                    ['dsb-ishst'],
                    ['msr-sysreg', 1, 18013],
                    [isb],
                    [ret]
                ]
            )
        ]
    ].

%% Negative A64-W2 D4a fixtures: operand/allowlist checks in non-strict mode and strict rejection (reachable + dead).
% local
% -spec xav_a64_w2_d4a_neg_cases() -> list().
xav_a64_w2_d4a_neg_cases() ->
    Sp = "forbidden privileged/system instruction under --strict-unpriv: ",
    [
        [
            "a64-neg-d4a-strict-tlbi-asid",
            true,
            xav_a64_dump("xfn_a64w2n1", [[lbl, "xfn_a64w2n1"], ['tlbi-aside1is', 0], [ret]]),
            ("xfn_a64w2n1@1: " ++ Sp ++ "tlbi-aside1is")
        ],
        [
            "a64-neg-d4a-strict-tlbi-va",
            true,
            xav_a64_dump("xfn_a64w2n2", [[lbl, "xfn_a64w2n2"], ['tlbi-vae1is', 0], [ret]]),
            ("xfn_a64w2n2@1: " ++ Sp ++ "tlbi-vae1is")
        ],
        [
            "a64-neg-d4a-strict-daifset",
            true,
            xav_a64_dump("xfn_a64w2n3", [[lbl, "xfn_a64w2n3"], ['msr-daifset', 2], [ret]]),
            ("xfn_a64w2n3@1: " ++ Sp ++ "msr-daifset")
        ],
        [
            "a64-neg-d4a-strict-daifclr",
            true,
            xav_a64_dump("xfn_a64w2n4", [[lbl, "xfn_a64w2n4"], ['msr-daifclr', 2], [ret]]),
            ("xfn_a64w2n4@1: " ++ Sp ++ "msr-daifclr")
        ],
        [
            "a64-neg-d4a-strict-dead-tlbi",
            true,
            xav_a64_dump("xfn_a64w2n5", [[lbl, "xfn_a64w2n5"], [movz, 0, 1, 0], [ret], ['tlbi-aside1is', 0]]),
            ("xfn_a64w2n5@3: " ++ Sp ++ "tlbi-aside1is")
        ],
        [
            "a64-neg-d4a-strict-dead-daif",
            true,
            xav_a64_dump("xfn_a64w2n6", [[lbl, "xfn_a64w2n6"], [movz, 0, 1, 0], [ret], ['msr-daifclr', 2]]),
            ("xfn_a64w2n6@3: " ++ Sp ++ "msr-daifclr")
        ],
        [
            "a64-neg-d4a-strict-ttbr0",
            true,
            xav_a64_dump("xfn_a64w2n7", [[lbl, "xfn_a64w2n7"], ['msr-sysreg', 0, 16640], [ret]]),
            ("xfn_a64w2n7@1: " ++ Sp ++ "msr-sysreg")
        ],
        [
            "a64-neg-d4a-tlbi-asid-x28",
            nil,
            xav_a64_dump("xfn_a64w2n8", [[lbl, "xfn_a64w2n8"], ['tlbi-aside1is', 28], [ret]]),
            "forbidden tlbi-aside1is from x28"
        ],
        [
            "a64-neg-d4a-tlbi-asid-badreg",
            nil,
            xav_a64_dump("xfn_a64w2n9", [[lbl, "xfn_a64w2n9"], ['tlbi-aside1is', 31], [ret]]),
            "invalid tlbi-aside1is register operand"
        ],
        [
            "a64-neg-d4a-tlbi-va-x28",
            nil,
            xav_a64_dump("xfn_a64w2n10", [[lbl, "xfn_a64w2n10"], ['tlbi-vae1is', 28], [ret]]),
            "forbidden tlbi-vae1is from x28"
        ],
        [
            "a64-neg-d4a-daifset-imm15",
            nil,
            xav_a64_dump("xfn_a64w2n11", [[lbl, "xfn_a64w2n11"], ['msr-daifset', 15], [ret]]),
            "disallowed msr-daifset immediate (only #2 IRQ mask allowed): 15"
        ],
        [
            "a64-neg-d4a-daifclr-imm0",
            nil,
            xav_a64_dump("xfn_a64w2n12", [[lbl, "xfn_a64w2n12"], ['msr-daifclr', 0], [ret]]),
            "disallowed msr-daifclr immediate (only #2 IRQ mask allowed): 0"
        ],
        [
            "a64-neg-d4a-daifset-oob",
            nil,
            xav_a64_dump("xfn_a64w2n13", [[lbl, "xfn_a64w2n13"], ['msr-daifset', 16], [ret]]),
            "invalid msr-daifset immediate"
        ],
        [
            "a64-neg-d4a-ttbr0-x28",
            nil,
            xav_a64_dump("xfn_a64w2n14", [[lbl, "xfn_a64w2n14"], ['msr-sysreg', 28, 16640], [ret]]),
            "forbidden msr-sysreg from x28"
        ],
        [
            "a64-neg-d4a-tlbi-asid-tc-derived",
            nil,
            xav_a64_dump(
                "xfn_a64w2n15",
                [[lbl, "xfn_a64w2n15"], ['mov-rr', 0, 28], ['tlbi-aside1is', 0], [ret]]
            ),
            "forbidden tlbi-aside1is from TC/unknown pointer x0"
        ],
        [
            "a64-neg-d4a-tlbi-va-tc-derived",
            nil,
            xav_a64_dump(
                "xfn_a64w2n16",
                [[lbl, "xfn_a64w2n16"], ['add-i', 0, 28, 16], ['tlbi-vae1is', 0], [ret]]
            ),
            "forbidden tlbi-vae1is from TC/unknown pointer x0"
        ],
        [
            "a64-neg-d4a-ttbr0-tc-derived",
            nil,
            xav_a64_dump(
                "xfn_a64w2n17",
                [[lbl, "xfn_a64w2n17"], ['mov-rr', 0, 28], ['msr-sysreg', 0, 16640], [ret]]
            ),
            "forbidden msr-sysreg from TC/unknown pointer x0"
        ],
        [
            "a64-neg-d4a-ttbr0-unk-derived",
            nil,
            xav_a64_dump(
                "xfn_a64w2n18",
                [[lbl, "xfn_a64w2n18"], ['add-r', 0, 28, 1], ['msr-sysreg', 0, 16640], [ret]]
            ),
            "forbidden msr-sysreg from TC/unknown pointer x0"
        ]
    ].

%% Positive R181b fixtures: valid 32-bit unsigned division `udiv32` accepted under both Tier A and `--strict-unpriv`.
% local
% -spec xav_a64_r181b_pos_cases() -> list().
xav_a64_r181b_pos_cases() ->
    [
        [
            "a64-pos-r181b-udiv32",
            true,
            xav_a64_dump("xfn_r181bp1", [[lbl, "xfn_r181bp1"], [movz, 1, 7, 0], [udiv32, 0, 0, 1], [ret]])
        ]
    ].

%% Negative R181b fixtures: unreachable dead-block D4a privileged ops rejected under `--strict-unpriv` (single and
%% multi-function dumps) and `udiv32` operand, reserved-reg, pointer-taint, static-label-taint, and closure-eligibility checks.
% local
% -spec xav_a64_neg_r181b_cases() -> list().
xav_a64_neg_r181b_cases() ->
    Sp = "forbidden privileged/system instruction under --strict-unpriv: ",
    [
        [
            "a64-neg-r181b-dead-hvc",
            true,
            xav_a64_dump("xfn_r181b01", [[lbl, "xfn_r181b01"], [movz, 0, 7, 0], [ret], [hvc, 0]]),
            ("xfn_r181b01@3: " ++ Sp ++ "hvc")
        ],
        [
            "a64-neg-r181b-dead-smc",
            true,
            xav_a64_dump("xfn_r181b02", [[lbl, "xfn_r181b02"], [movz, 0, 7, 0], [ret], [smc, 0]]),
            ("xfn_r181b02@3: " ++ Sp ++ "smc")
        ],
        [
            "a64-neg-r181b-dead-wfi",
            true,
            xav_a64_dump("xfn_r181b03", [[lbl, "xfn_r181b03"], [movz, 0, 7, 0], [ret], [wfi]]),
            ("xfn_r181b03@3: " ++ Sp ++ "wfi")
        ],
        [
            "a64-neg-r181b-dead-mrs",
            true,
            xav_a64_dump(
                "xfn_r181b04",
                [[lbl, "xfn_r181b04"], [movz, 0, 7, 0], [ret], ['mrs-sysreg', 0, 24322]]
            ),
            ("xfn_r181b04@3: " ++ Sp ++ "mrs-sysreg")
        ],
        [
            "a64-neg-r181b-dead-msr",
            true,
            xav_a64_dump(
                "xfn_r181b05",
                [[lbl, "xfn_r181b05"], [movz, 0, 7, 0], [ret], ['msr-sysreg', 0, 24345]]
            ),
            ("xfn_r181b05@3: " ++ Sp ++ "msr-sysreg")
        ],
        [
            "a64-neg-r181b-dead-dc-cvac",
            true,
            xav_a64_dump("xfn_r181b06", [[lbl, "xfn_r181b06"], [movz, 0, 7, 0], [ret], ['dc-cvac', 0]]),
            ("xfn_r181b06@3: " ++ Sp ++ "dc-cvac")
        ],
        [
            "a64-neg-r181b-dead-dc-civac",
            true,
            xav_a64_dump("xfn_r181b07", [[lbl, "xfn_r181b07"], [movz, 0, 7, 0], [ret], ['dc-civac', 0]]),
            ("xfn_r181b07@3: " ++ Sp ++ "dc-civac")
        ],
        [
            "a64-neg-r181b-dead-dc-ivac",
            true,
            xav_a64_dump("xfn_r181b08", [[lbl, "xfn_r181b08"], [movz, 0, 7, 0], [ret], ['dc-ivac', 0]]),
            ("xfn_r181b08@3: " ++ Sp ++ "dc-ivac")
        ],
        [
            "a64-neg-r181b-dead-ic-ivau",
            true,
            xav_a64_dump("xfn_r181b09", [[lbl, "xfn_r181b09"], [movz, 0, 7, 0], [ret], ['ic-ivau', 0]]),
            ("xfn_r181b09@3: " ++ Sp ++ "ic-ivau")
        ],
        [
            "a64-neg-r181b-dead-multifn-hvc",
            true,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    ["xfn_r181b10a", 0, 32, true, [[lbl, "xfn_r181b10a"], [movz, 0, 7, 0], [ret]]],
                    [
                        "xfn_r181b10b",
                        0,
                        32,
                        true,
                        [[lbl, "xfn_r181b10b"], [movz, 0, 7, 0], [ret], [hvc, 0], [smc, 0], [wfi]]
                    ]
                ]
            ],
            ("xfn_r181b10b@3: " ++ Sp ++ "hvc")
        ],
        [
            "a64-neg-r181b-udiv32-ptr-taint",
            true,
            xav_a64_dump("xfn_r181b11", [[lbl, "xfn_r181b11"], [movz, 1, 2, 0], [udiv32, 0, 28, 1], [ret]]),
            "xfn_r181b11@3: ret returns a frame/stack/TC pointer in x0"
        ],
        [
            "a64-neg-r181b-udiv32-rm-ptr-taint",
            true,
            xav_a64_dump("xfn_r181b16", [[lbl, "xfn_r181b16"], [movz, 1, 2, 0], [udiv32, 0, 1, 28], [ret]]),
            "xfn_r181b16@3: ret returns a frame/stack/TC pointer in x0"
        ],
        [
            "a64-neg-r181b-udiv32-sa-taint",
            true,
            xav_a64_dump(
                "xfn_r181b12",
                [
                    [lbl, "xfn_r181b12"],
                    ['adr-lbl', 2, "xglb_u32"],
                    [movz, 1, 2, 0],
                    [udiv32, 2, 2, 1],
                    ['str-x', 0, 2, 0],
                    [ret]
                ]
            ),
            "xfn_r181b12@4: forbidden store through static code/data label address x2"
        ],
        [
            "a64-neg-r181b-udiv32-forged-clo",
            true,
            xav_a64_w6_clo_call("xfn_r181b13", [[movz, 1, 2, 0], [udiv32, 0, 0, 1]]),
            "unvalidated indirect call blr x16"
        ],
        [
            "a64-neg-r181b-udiv32-bad-reg",
            true,
            xav_a64_dump("xfn_r181b14", [[lbl, "xfn_r181b14"], [udiv32, 0, 32, 1], [ret]]),
            "xfn_r181b14@1: invalid 3-reg operand"
        ],
        [
            "a64-neg-r181b-udiv32-x18",
            true,
            xav_a64_dump("xfn_r181b15", [[lbl, "xfn_r181b15"], [udiv32, 18, 0, 1], [ret]]),
            "xfn_r181b15@1: forbidden write to platform register x18"
        ]
    ].

%% Run the complete AArch64 MIR verifier self-test suite (positives + negatives + CT SIMD taint + real compiled dumps).
%% Returns a result vector `#(ok-p n-neg n-pos logs err-or-summary)` for the parallel self-test pool.
% !caps: (!fs !exec !try)
% -spec xav_run_a64_selftest(string(), string(), list(), any()) -> list().
xav_run_a64_selftest(Comp, Td, RtA, Verbose) ->
    RtB = xav_make_rt_tables_opts(true),
    Negs = xav_a64_acr_neg(
        xav_pol_acr_internal(),
        (xav_a64_neg_priv_cases() ++ (xav_a64_neg_frame_cases() ++ (xav_a64_neg_policy_cases() ++ (xav_a64_neg_hardening_cases() ++ (xav_a64_neg_round2_cases() ++ (xav_a64_neg_b4_cases_a() ++ (xav_a64_neg_b4_cases_b() ++ (xav_a64_neg_w6_a7_cases_a() ++ (xav_a64_neg_w6_a7_cases_b() ++ (xav_a64_neg_w6_a6_cases() ++ (xav_a64_neg_w6_b_cases() ++ (xav_a64_neg_w6_catch_cases() ++ (xav_a64_neg_w6_review_cases() ++ (xav_a64_neg_vec_cases() ++ (xav_a64_neg_w7_fuel_cases() ++ (xav_a64_neg_w7_env_cases() ++ (xav_a64_neg_w8_cases() ++ (xav_a64_neg_w8r2_cases() ++ (xav_a64_neg_w87_cases() ++ (xav_a64_neg_r85b_cases() ++ (xav_a64_neg_w93_entry_cases() ++ (xav_a64_neg_w93_alloc_cases() ++ (xav_a64_isr_x9_neg_cases() ++ (xav_a64_neg_frame_link_cases() ++ (xav_a64_neg_tc_link_cases() ++ (xav_a64_neg_r141c_cases() ++ (xav_a64_neg_vscr_cases() ++ (xav_a64_neg_r159_cases() ++ (xav_a64_neg_r159_cases_b() ++ (xav_a64_neg_r159b_cases() ++ (xav_a64_neg_r159b_cases_b() ++ (xav_a64_neg_r159c_cases() ++ (xav_a64_neg_r159c_cases_b() ++ (xav_a64_neg_r181b_cases() ++ (xav_a64_w2_d4a_neg_cases() ++ (xav_a64_neg_r191_staged_cases() ++ (xav_a64_neg_r191_unwritten_cases() ++ (xav_a64_neg_r191b_cd_cases() ++ (xav_a64_neg_r191c_cases_a() ++ (xav_a64_neg_r191c_cases_b() ++ (xav_a64_neg_r191d_cases_a() ++ (xav_a64_neg_r191d_cases_b() ++ (xav_a64_neg_r191e_cases_a() ++ (xav_a64_neg_r191e_cases_b() ++ (xav_a64_neg_r191f_cases_a() ++ (xav_a64_neg_r191f_cases_b() ++ (xav_a64_neg_r191g_cases_a() ++ (xav_a64_neg_r191g_cases_b() ++ (xav_a64_neg_r191h_cases_a() ++ (xav_a64_neg_r191h_cases_b() ++ (xav_a64_neg_r191h_cases_c() ++ (xav_a64_neg_r191i_cases() ++ xav_a64_neg_csp_cases()))))))))))))))))))))))))))))))))))))))))))))))))))))
    ),
    Poss = xav_a64_acr_pos(
        xav_pol_acr_public(),
        (xav_a64_pos_cases() ++ (xav_a64_b4_pos_cases() ++ (xav_a64_w6_pos_cases() ++ (xav_a64_w7_fuel_pos_cases() ++ (xav_a64_w8_pos_cases() ++ (xav_a64_w87_pos_cases() ++ (xav_a64_w93_pos_cases() ++ (xav_a64_isr_x9_pos_cases() ++ (xav_a64_frame_link_pos_cases() ++ (xav_a64_tc_link_pos_cases() ++ (xav_a64_r141c_pos_cases() ++ (xav_a64_r159_pos_cases() ++ (xav_a64_r159b_pos_cases() ++ (xav_a64_r159c_pos_cases() ++ (xav_a64_r181b_pos_cases() ++ (xav_a64_w2_d4a_pos_cases() ++ (xav_a64_r191_pos_cases() ++ (xav_a64_r191d_pos_cases() ++ (xav_a64_r191e_pos_cases() ++ (xav_a64_r191f_pos_cases() ++ (xav_a64_r191g_pos_cases() ++ (xav_a64_r191h_pos_cases() ++ xav_a64_csp_pos_cases()))))))))))))))))))))))
    ),
    {values, Okp, Np, Errp} = xav_a64_run_pos_loop(Poss, xav_a64_csp_legacy_tbls(RtA), xav_a64_csp_legacy_tbls(RtB), 0),
    case (Okp =:= nil orelse Okp =:= []) of
        true -> al_vec([nil, 0, Np, nil, Errp]);
        false ->
            {values, Okn, Nn, Errn} = xav_a64_run_neg_loop(Negs, xav_a64_csp_legacy_tbls(RtA), xav_a64_csp_legacy_tbls(RtB), 0),
            case (Okn =:= nil orelse Okn =:= []) of
                true -> al_vec([nil, Nn, Np, nil, Errn]);
                false ->
                    Rc = xav_a64_csp_run_real(Comp, Td, RtA),
                    case is_list(Rc) of
                        true -> al_vec([nil, Nn, Np, nil, Rc]);
                        false ->
                            {values, Okct, Nct, Errct} = xav_a64_run_ct_simd_loop(xav_a64_ct_simd_cases(), RtA, 0),
                            case (Okct =:= nil orelse Okct =:= []) of
                                true -> al_vec([nil, Nn, Np, nil, Errct]);
                                false ->
                                    {values, Okr, Rf, Ri, Logs, Errr} = xav_a64_run_real_dumps(Comp, Td, RtA, RtB, Verbose),
                                    case (Okr =:= nil orelse Okr =:= []) of
                                        true -> al_vec([nil, Nn, Np, Logs, Errr]);
                                        false ->
                                            al_vec([
                                                true,
                                                al_wrap((al_wrap((Nn + Nct)) + Rc)),
                                                Np,
                                                Logs,
                                                ("a64_fns=" ++ al_str(Rf) ++ " a64_insts=" ++ al_str(Ri))
                                            ])
                                    end
                            end
                    end
            end
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_vec(Xs) -> {al_vec, Xs}.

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

