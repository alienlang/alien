% [Alien pure view (erlang) | 99 fns, 0 structs | 3 effectful]
-module(alien_mod).
-export([xav_a64_csp_t_ev/1, xav_a64_csp_real_cases/2]).

%% Build a `-v2` AArch64 MIR dump of one entry `(fname ngc 80 t insts nil ev)` without AIR-L.
% local
% -spec xav_a64_csp_v2(string(), integer(), list(), any()) -> list().
xav_a64_csp_v2(Fname, Ngc, Insts, Ev) ->
    ['xa-air-a64-mir-dump-v2', "a64-test", nil, nil, [[Fname, Ngc, 80, true, Insts, nil, Ev]]].

%% `(IDX ORIGIN SP)` records of every call of `v` from `i`, re-derived by xav-a64-csp-origin.
% local
% -spec xav_a64_csp_t_calls(list(), integer(), list()) -> list().
xav_a64_csp_t_calls(V, I, Acc) ->
    case (I >= al_len(V)) of
        true -> lists:reverse(Acc);
        false -> case al_truthy(member(al_car(al_at(V, I)), [bl, blr])) of
            true -> O = xav_a64_csp_origin(V, I, al_len(V)),
            xav_a64_csp_t_calls(
                V,
                al_wrap((I + 1)),
                al_cons([I, al_car(parse_lisp(al_car(O))), al_cdr(O)], Acc)
            );
            false -> xav_a64_csp_t_calls(V, al_wrap((I + 1)), Acc)
        end
    end.

%% Evidence element of machine-only `insts` re-derived with the verifier's own rules (empty binding, no site).
% -spec xav_a64_csp_t_ev(list()) -> list().
xav_a64_csp_t_ev(Insts) ->
    V = al_apply(vec, Insts),
    Fr = xav_a64_csp_frame(V),
    [
        ev,
        1,
        [
            'csp-v1',
            al_car(Fr),
            al_cdr(Fr),
            [imap],
            [def],
            [use],
            al_cons(calls, xav_a64_csp_t_calls(V, 0, nil))
        ]
    ].

%% `-v2` dump of `insts` with its derived evidence.
% local
% -spec xav_a64_csp_t_dump(string(), integer(), list()) -> list().
xav_a64_csp_t_dump(Fname, Ngc, Insts) ->
    xav_a64_csp_v2(Fname, Ngc, Insts, xav_a64_csp_t_ev(Insts)).

%% `xs` with the first element equal to `old` replaced by the elements of `new` (none: deleted).
% local
% -spec xav_a64_csp_subst(list(), any(), list()) -> list().
xav_a64_csp_subst(Xs, Old, New) ->
    xav_a64_csp_subst_acc(Xs, Old, New, nil).

%% Tail loop of xav-a64-csp-subst with the passed prefix reversed on `acc`.
% local
% -spec xav_a64_csp_subst_acc(list(), any(), list(), list()) -> list().
xav_a64_csp_subst_acc(Xs, Old, New, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_car(Xs) =:= Old) of
            true -> (lists:reverse(Acc) ++ (New ++ al_cdr(Xs)));
            false -> xav_a64_csp_subst_acc(al_cdr(Xs), Old, New, al_cons(al_car(Xs), Acc))
        end
    end.

%% `ev` (an `(ev 1 (csp-v1 ...))` element) with its csp-v1 section transformed by `f`.
% local
% -spec xav_a64_csp_map_sec(list(), fun((list()) -> list())) -> list().
xav_a64_csp_map_sec(Ev, F) ->
    [ev, 1, F(al_nth(2, Ev))].

%% `trap user` fixture: two staged arguments, `bl rt_b_error`, the stage scrub and the forwarding epilogue.
% local
% -spec xav_a64_csp_f_trapu(string()) -> list().
xav_a64_csp_f_trapu(Fname) ->
    ([[lbl, Fname]] ++ [
    ['ldr-x', 16, 28, 504],
    ['cmp-sp', 31, 16],
    [bcond, "ls", "rt_sb_stack_err"],
    ['stp-pre', 29, 30, 31, -2],
    ['mov-rr', 29, 31],
    ['sub-i', 31, 31, 48],
    [movz, 16, 5, 0],
    [movz, 17, 7, 0],
    ['stp-off', 17, 16, 29, -2],
    ['stp-off', 17, 17, 29, -4],
    ['stp-off', 17, 17, 29, -6],
    ['cmp-i', 0, 0],
    [bcond, "le", 7],
    ['str-x', 31, 28, 224],
    ['mov-rr', 31, 29],
    ['ldp-post', 29, 30, 31, 2],
    [ret],
    [lbl, 7],
    ['adr-lbl-add', 2, "xstr_9", 2],
    ['stp-off', 2, 0, 29, -5],
    ['stur-x', 1, 29, -24],
    [movz, 0, 3, 0],
    ['sub-i', 1, 29, 40],
    [bl, "rt_b_error"],
    [movz, 16, 7, 0],
    ['stp-off', 16, 16, 29, -4],
    ['stur-x', 16, 29, -40],
    ['ldr-x', 16, 28, 224],
    ['cmp-r', 16, 29],
    [bcond, "ne", 10],
    ['ldr-x', 16, 29, 0],
    ['str-x', 16, 28, 224],
    [lbl, 10],
    ['mov-rr', 31, 29],
    ['ldp-post', 29, 30, 31, 2],
    [ret]
]).

%% Divide fixture: the hot `sdiv` / `msub` remainder with frameless `rt_div_zero` noreturn trap pads.
% local
% -spec xav_a64_csp_f_div(string()) -> list().
xav_a64_csp_f_div(Fname) ->
    ([[lbl, Fname]] ++ [
    ['ldr-x', 16, 28, 504],
    ['cmp-sp', 31, 16],
    [bcond, "ls", "rt_sb_stack_err"],
    [cbz, 1, 13],
    [sbfm, 0, 0, 3, 63],
    [sbfm, 2, 1, 3, 63],
    [cbz, 2, 16],
    [sdiv, 3, 0, 2],
    [msub, 0, 3, 2, 0],
    [ubfm, 0, 0, 61, 60],
    ['str-x', 31, 28, 224],
    [ret],
    [lbl, 13],
    ['stp-pre', 29, 30, 31, -2],
    ['mov-rr', 29, 31],
    [bl, "rt_div_zero"],
    [brk, 0],
    [lbl, 16],
    ['stp-pre', 29, 30, 31, -2],
    ['mov-rr', 29, 31],
    [bl, "rt_div_zero"],
    [brk, 0]
]).

%% The trap-user fixture with `ins` inserted after its counted prologue (before `(cmp-i 0 0)`).
% local
% -spec xav_a64_csp_f_body(string(), list()) -> list().
xav_a64_csp_f_body(Fname, Ins) ->
    xav_a64_csp_subst(xav_a64_csp_f_trapu(Fname), ['cmp-i', 0, 0], (Ins ++ [['cmp-i', 0, 0]])).

%% The trap-user fixture with an explicit, continuing `rt_b_error` call followed by `ins`.
% local
% -spec xav_a64_csp_f_call(string(), list()) -> list().
xav_a64_csp_f_call(Fname, Ins) ->
    xav_a64_csp_subst(
        xav_a64_csp_f_trapu(Fname),
        [movz, 16, 7, 0],
        (Ins ++ [[movz, 0, 7, 0], [movz, 16, 7, 0]])
    ).

%% Positive machine-only csp-v1 fixtures.
% local
% -spec xav_a64_csp_pos_cases() -> list().
xav_a64_csp_pos_cases() ->
    (xav_a64_csp_pos_r1074_cases() ++ (xav_a64_csp_pos_tag0_cases() ++ (xav_a64_csp_pos_movw_cases() ++ (xav_a64_csp_pos_tstbm_slot_cases() ++ ([
    ["a64-csp-pos-trap-user", nil, xav_a64_csp_t_dump("xfn_csp3", 5, xav_a64_csp_f_trapu("xfn_csp3"))],
    [
        "a64-csp-pos-trap-user-far-scrub",
        nil,
        xav_a64_csp_t_dump(
            "xfn_csp3f",
            5,
            xav_a64_csp_subst(
                xav_a64_csp_f_trapu("xfn_csp3f"),
                ['stur-x', 16, 29, -40],
                [['sub-i', 17, 29, 40], ['str-x', 16, 17, 0]]
            )
        )
    ],
    [
        "a64-pos-x27-dyn-bounded-aligned",
        nil,
        xav_a64_csp_t_dump(
            "xfn_x27_dyn_ok",
            0,
            [
                [lbl, "xfn_x27_dyn_ok"],
                [movz, 16, 8192, 1],
                ['cmp-r', 0, 16],
                [bcond, "hi", ".Lslow"],
                ['cmp-i', 0, 0],
                [bcond, "gt", ".Lnz"],
                [movz, 0, 8, 0],
                [lbl, ".Lnz"],
                ['add-i', 0, 0, 7],
                ['and-bm', 0, 0, 61, 60],
                ['add-r', 16, 27, 0],
                ['cmp-r', 16, 26],
                [bcond, "hi", ".Lslow"],
                ['mov-rr', 27, 16],
                [movz, 0, 0, 0],
                [ret],
                [lbl, ".Lslow"],
                [movz, 0, 0, 0],
                [ret]
            ]
        )
    ],
    ["a64-csp-pos-div-trap", nil, xav_a64_csp_t_dump("xfn_csp4", 0, xav_a64_csp_f_div("xfn_csp4"))],
    [
        "a64-csp-pos-x16-across-lbl",
        nil,
        xav_a64_csp_t_dump(
            "xfn_csp7",
            5,
            xav_a64_csp_f_body("xfn_csp7", [[movz, 16, 9, 0], [lbl, 98], ['mov-rr', 3, 16]])
        )
    ],
    [
        "a64-csp-pos-frame-store",
        nil,
        xav_a64_csp_t_dump(
            "xfn_csp6",
            5,
            xav_a64_csp_f_body("xfn_csp6", [['sub-i', 8, 29, 24], ['stur-x', 0, 8, 0]])
        )
    ],
    [
        "a64-csp-pos-air-rt-b-error",
        nil,
        xav_a64_csp_t_dump("xfn_csp5", 5, xav_a64_csp_f_call("xfn_csp5", nil))
    ],
    [
        "a64-r14-pos-counted-nil-root",
        nil,
        xav_a64_csp_t_dump(
            "xfn_r14p1",
            3,
            [
                [lbl, "xfn_r14p1"],
                ['stp-pre', 29, 30, 31, -2],
                ['mov-rr', 29, 31],
                ['sub-i', 31, 31, 48],
                [movz, 16, 3, 0],
                ['stp-off', 19, 16, 29, -2],
                [movz, 16, 7, 0],
                ['stp-off', 16, 16, 29, -4],
                ['tst-bm', 0, 0, 2],
                [bcond, "ne", ".Lskip"],
                ['add-i', 19, 0, 8],
                ['stur-x', 19, 29, -24],
                [bl, "rt_b_cons"],
                [lbl, ".Lskip"],
                ['ldur-x', 19, 29, -16],
                ['mov-rr', 31, 29],
                ['ldp-post', 29, 30, 31, 2],
                [ret]
            ]
        )
    ],
    [
        "a64-r14-pos-fixnum-guard-mul",
        nil,
        xav_a64_csp_t_dump(
            "xfn_r14p2",
            2,
            [
                [lbl, "xfn_r14p2"],
                ['stp-pre', 29, 30, 31, -2],
                ['mov-rr', 29, 31],
                ['sub-i', 31, 31, 32],
                [movz, 16, 2, 0],
                ['stp-off', 19, 16, 29, -2],
                [movz, 16, 7, 0],
                ['stur-x', 16, 29, -24],
                ['tst-bm', 0, 0, 2],
                [bcond, "ne", ".Lskip"],
                [movz, 11, 3, 0],
                [mul, 19, 0, 11],
                ['stur-x', 19, 29, -24],
                [bl, "rt_b_cons"],
                [lbl, ".Lskip"],
                ['ldur-x', 19, 29, -16],
                ['mov-rr', 31, 29],
                ['ldp-post', 29, 30, 31, 2],
                [ret]
            ]
        )
    ],
    [
        "a64-r14-pos-neon-nil-fill",
        nil,
        xav_a64_csp_t_dump(
            "xfn_r14p3",
            5,
            [
                [lbl, "xfn_r14p3"],
                ['stp-pre', 29, 30, 31, -2],
                ['mov-rr', 29, 31],
                ['sub-i', 31, 31, 64],
                [movz, 16, 5, 0],
                ['stp-off', 19, 16, 29, -2],
                [movz, 16, 7, 0],
                ['v-dup-gpr', d2, 31, 16],
                ['stp-q-off', 31, 31, 29, -3],
                [bl, "rt_b_cons"],
                ['ldur-x', 19, 29, -16],
                ['mov-rr', 31, 29],
                ['ldp-post', 29, 30, 31, 2],
                [ret]
            ]
        )
    ],
    [
        "a64-csp-pos-rt-b-str-eq",
        true,
        xav_a64_csp_t_dump(
            "xfn_streq_a64",
            3,
            [
                [lbl, "xfn_streq_a64"],
                ['stp-pre', 29, 30, 31, -2],
                ['mov-rr', 29, 31],
                ['sub-i', 31, 31, 48],
                [movz, 16, 3, 0],
                ['stp-off', 19, 16, 29, -2],
                [movz, 16, 7, 0],
                ['stp-off', 16, 16, 29, -4],
                [movz, 0, 7, 0],
                [bl, "rt_b_str"],
                [movz, 0, 7, 0],
                [movz, 1, 7, 0],
                [bl, "rt_b_str_eq"],
                ['stur-x', 0, 29, -24],
                [movz, 0, 7, 0],
                [movz, 1, 7, 0],
                [bl, "rt_b_cons"],
                ['ldur-x', 19, 29, -16],
                ['mov-rr', 31, 29],
                ['ldp-post', 29, 30, 31, 2],
                [ret]
            ]
        )
    ],
    ["a64-csp-pos-lit-i64", nil, xav_a64_csp_lit_i64_dump("xfn_liti64_ok", 40, true)],
    ["a64-r14-pos-air-phi-fixret", nil, xav_a64_r14_phi_dump("xfn_phip", ok)],
    [
        "a64-r14-pos-ubfiz-shift3",
        nil,
        xav_a64_csp_t_dump(
            "xfn_r525p1",
            6,
            [
                [lbl, "xfn_r525p1"],
                ['stp-pre', 29, 30, 31, -2],
                ['mov-rr', 29, 31],
                ['sub-i', 31, 31, 64],
                [movz, 16, 6, 0],
                ['stp-off', 19, 16, 29, -2],
                [movz, 16, 7, 0],
                ['stp-off', 16, 16, 29, -4],
                ['stp-off', 16, 16, 29, -6],
                ['stur-x', 16, 29, -56],
                [movz, 1, 5, 0],
                [ubfm, 1, 1, 61, 0],
                ['stur-x', 1, 29, -56],
                [bl, "rt_fbip_i64_vec_ecc"],
                ['ldur-x', 19, 29, -16],
                ['mov-rr', 31, 29],
                ['ldp-post', 29, 30, 31, 2],
                [ret]
            ]
        )
    ],
    [
        "a64-r14-pos-sbfm-keeps-gpr-tag",
        nil,
        xav_a64_csp_t_dump(
            "xfn_r525p2",
            2,
            [
                [lbl, "xfn_r525p2"],
                ['stp-pre', 29, 30, 31, -2],
                ['mov-rr', 29, 31],
                ['sub-i', 31, 31, 32],
                [movz, 16, 2, 0],
                ['stp-off', 19, 16, 29, -2],
                [movz, 16, 7, 0],
                ['stur-x', 16, 29, -24],
                ['and-bm', 10, 2, 0, 2],
                [sbfm, 11, 3, 3, 63],
                [cbnz, 10, ".Lskip"],
                ['add-i', 19, 2, 8],
                [bl, "rt_b_cons"],
                [lbl, ".Lskip"],
                ['ldur-x', 19, 29, -16],
                ['mov-rr', 31, 29],
                ['ldp-post', 29, 30, 31, 2],
                [ret]
            ]
        )
    ],
    [
        "a64-r14-pos-popcnt-fixret",
        nil,
        xav_a64_csp_t_dump(
            "xfn_r525p3",
            2,
            [
                [lbl, "xfn_r525p3"],
                ['stp-pre', 29, 30, 31, -2],
                ['mov-rr', 29, 31],
                ['sub-i', 31, 31, 32],
                [movz, 16, 2, 0],
                ['stp-off', 19, 16, 29, -2],
                [movz, 16, 7, 0],
                ['stur-x', 16, 29, -24],
                [bl, "rt_b_i64_popcnt"],
                ['add-r', 19, 0, 0],
                [movz, 1, 7, 0],
                [bl, "rt_b_cons"],
                ['ldur-x', 19, 29, -16],
                ['mov-rr', 31, 29],
                ['ldp-post', 29, 30, 31, 2],
                [ret]
            ]
        )
    ],
    [
        "a64-r14-pos-ccmp-fixnum-guard",
        nil,
        xav_a64_csp_t_dump(
            "xfn_r581p1",
            3,
            [
                [lbl, "xfn_r581p1"],
                ['stp-pre', 29, 30, 31, -2],
                ['mov-rr', 29, 31],
                ['sub-i', 31, 31, 48],
                [movz, 16, 3, 0],
                ['stp-off', 19, 16, 29, -2],
                ['stp-off', 21, 20, 29, -4],
                ['mov-rr', 19, 0],
                ['tst-bm', 19, 0, 2],
                ['ccmp-i', 19, 0, 4, "eq"],
                [bcond, "le", ".Lskip"],
                [sbfm, 1, 19, 3, 63],
                [mul, 1, 1, 19],
                ['add-r-lsl', 21, 1, 1, 1],
                [bl, "rt_b_cons"],
                [lbl, ".Lskip"],
                ['ldp-off', 20, 19, 29, -3],
                ['ldur-x', 21, 29, -32],
                ['mov-rr', 31, 29],
                ['ldp-post', 29, 30, 31, 2],
                [ret]
            ]
        )
    ],
    [
        "a64-r14-pos-x25-copy-fixnum-guard",
        nil,
        xav_a64_csp_t_dump(
            "xfn_r581p2",
            2,
            [
                [lbl, "xfn_r581p2"],
                ['stp-pre', 29, 30, 31, -2],
                ['mov-rr', 29, 31],
                ['sub-i', 31, 31, 48],
                [movz, 16, 2, 0],
                ['stp-off', 19, 16, 29, -2],
                [movz, 16, 7, 0],
                ['stur-x', 16, 29, -24],
                ['stur-x', 25, 29, -32],
                ['mov-rr', 25, 2],
                ['tst-bm', 2, 0, 2],
                [bcond, "ne", ".Lskip"],
                ['add-i', 19, 25, 8],
                [bl, "rt_b_cons"],
                [lbl, ".Lskip"],
                ['ldur-x', 19, 29, -16],
                ['ldur-x', 25, 29, -32],
                ['mov-rr', 31, 29],
                ['ldp-post', 29, 30, 31, 2],
                [ret]
            ]
        )
    ],
    [
        "a64-r672-pos-tcb-store-keeps-slot-alias",
        nil,
        xav_a64_csp_t_dump(
            "xfn_r672p1",
            2,
            [
                [lbl, "xfn_r672p1"],
                ['stp-pre', 29, 30, 31, -2],
                ['mov-rr', 29, 31],
                ['sub-i', 31, 31, 32],
                [movz, 16, 2, 0],
                ['stp-off', 19, 16, 29, -2],
                [movz, 16, 7, 0],
                ['stur-x', 16, 29, -24],
                ['stur-x', 0, 29, -24],
                ['ldur-x', 1, 29, -24],
                ['str-x', 31, 28, 200],
                ['tst-bm', 1, 0, 2],
                [bcond, "ne", ".Lskip"],
                ['ldur-x', 2, 29, -24],
                ['add-i', 19, 2, 8],
                [bl, "rt_b_cons"],
                [lbl, ".Lskip"],
                ['ldur-x', 19, 29, -16],
                ['mov-rr', 31, 29],
                ['ldp-post', 29, 30, 31, 2],
                [ret]
            ]
        )
    ],
    [
        "a64-r672-pos-movz-csel-pfix",
        nil,
        xav_a64_csp_t_dump(
            "xfn_r672p2",
            2,
            [
                [lbl, "xfn_r672p2"],
                ['stp-pre', 29, 30, 31, -2],
                ['mov-rr', 29, 31],
                ['sub-i', 31, 31, 32],
                [movz, 16, 2, 0],
                ['stp-off', 19, 16, 29, -2],
                [movz, 16, 7, 0],
                ['stur-x', 16, 29, -24],
                ['tst-bm', 0, 0, 2],
                [movz, 2, 0, 0],
                [csel, 0, 0, 2, "eq"],
                ['add-i', 19, 0, 8],
                [bl, "rt_b_cons"],
                ['ldur-x', 19, 29, -16],
                ['mov-rr', 31, 29],
                ['ldp-post', 29, 30, 31, 2],
                [ret]
            ]
        )
    ],
    [
        "a64-r672-pos-orrbm-tag0-gcslot",
        nil,
        xav_a64_csp_t_dump(
            "xfn_r672p3",
            2,
            [
                [lbl, "xfn_r672p3"],
                ['stp-pre', 29, 30, 31, -2],
                ['mov-rr', 29, 31],
                ['sub-i', 31, 31, 32],
                [movz, 16, 2, 0],
                ['stp-off', 19, 16, 29, -2],
                [movz, 16, 7, 0],
                ['stur-x', 16, 29, -24],
                ['orr-bm', 16, 31, 61, 51],
                ['stur-x', 16, 29, -24],
                [bl, "rt_b_cons"],
                ['ldur-x', 19, 29, -16],
                ['mov-rr', 31, 29],
                ['ldp-post', 29, 30, 31, 2],
                [ret]
            ]
        )
    ],
    [
        "a64-csp-pos-vdup-d2-vmov-sturq-nil",
        nil,
        xav_a64_csp_neon_q_dump(
            "xfn_vq_p1",
            [
                [movz, 5, 7, 0],
                ['v-dup-gpr', d2, 0, 5],
                ['v-mov', 1, 0],
                ['stur-q', 1, 29, -64],
                ['ldur-x', 4, 29, -56]
            ]
        )
    ],
    [
        "a64-csp-pos-call-v8-qk-lo-nil",
        nil,
        xav_a64_csp_neon_q2_dump(
            "xfn_vq_p2",
            [['stur-d', 8, 29, -32], [movz, 5, 7, 0], ['v-dup-gpr', d2, 8, 5]],
            [['fmov-xd', 4, 8]],
            [['ldur-d', 8, 29, -32]]
        )
    ]
] ++ xav_a64_pos_r703_cases()))))).

%% Build an AIR-bound `-v2` dump with a verified all-fixnum quote vector `xq_r703` for R703 bounds-checked load fixtures.
% local
% -spec xav_a64_r703_fxv_dump(string(), list()) -> list().
xav_a64_r703_fxv_dump(Fname, Tail) ->
    Ins = append(
        [
            [lbl, Fname],
            ['stp-pre', 29, 30, 31, -2],
            ['mov-rr', 29, 31],
            ['sub-i', 31, 31, 32],
            [movz, 16, 2, 0],
            ['stp-off', 19, 16, 29, -2],
            [movz, 16, 7, 0],
            ['stur-x', 16, 29, -24],
            ['adr-ldr-x', 0, "xq_r703"]
        ],
        Tail,
        [
            [lbl, ".Lskip"],
            [movz, 0, 7, 0],
            ['ldur-x', 19, 29, -16],
            ['mov-rr', 31, 29],
            ['ldp-post', 29, 30, 31, 2],
            [ret]
        ]
    ),
    Ni = xav_list_len(Ins),
    Ci = xav_list_len(([0, 0, 0, 0, 0, 0, 0, 0, 0] ++ Tail)),
    [
        'xa-air-a64-mir-dump-v2',
        "a64-r703fxv",
        nil,
        [
            'air-module',
            m,
            [data, v_r703, vec, al_vec([8, 16, 24])],
            [
                func,
                al_sym(Fname),
                [[a, val], [b, val]],
                '->',
                [val],
                [attrs],
                [
                    block,
                    entry,
                    [[a, val], [b, val]],
                    ['=', [q, val], ['h.const', [data, v_r703]]],
                    ['=', [e, val], ['l.load', [type, val], q, [i, 11]]],
                    ['=', [r, val], ['call.rt', [sym, rt_b_cons], e, b]],
                    [ret, r]
                ]
            ]
        ],
        [
            [
                Fname,
                2,
                48,
                true,
                Ins,
                nil,
                [
                    ev,
                    1,
                    [
                        'csp-v1',
                        2,
                        7,
                        [
                            imap,
                            [fn, Fname],
                            [0, 0, main, 8, 9],
                            [0, 1, main, 9, al_wrap((Ci - 1))],
                            [0, 2, main, al_wrap((Ci - 1)), Ci],
                            [0, 3, main, Ci, Ni]
                        ],
                        [
                            def,
                            ["a", [[main, -2, 0]], "x0"],
                            ["b", [[main, -2, 0]], "x1"],
                            ["q", [[main, 8, 0]], "x0"],
                            ["r", [[main, al_wrap((Ci - 1)), 0]], "x0"]
                        ],
                        [use],
                        [calls, [al_wrap((Ci - 1)), [air, 0, 2, main], 1]]
                    ],
                    ['air-fn', Fname],
                    [
                        'tier2-v1',
                        [sig, [params, val, val], [rets, val], legacy],
                        [layout, [0, val, gpr, 0], [1, val, gpr, 1]],
                        0,
                        0,
                        ['entry-copy', 0, 0],
                        [calls]
                    ]
                ]
            ]
        ]
    ].

%% Build a GC-path twin of `xav-a64-r703-fxv-dump` adding a 1-arg companion function that returns `v_r703`,
%% pinning `strict-esc = t` in `xav-a64-csp-fix-vecs-gc`.
% local
% -spec xav_a64_r703_fxv_gc_esc_dump(string()) -> list().
xav_a64_r703_fxv_gc_esc_dump(Fname) ->
    Base = xav_a64_r703_fxv_dump(
        Fname,
        [
            ['ldur-x', 2, 0, 3],
            [movz, 16, 0, 0],
            ['cmp-r-lsl', 16, 2, 3],
            [bcond, "cs", ".Lskip"],
            ['add-r', 16, 0, 16],
            ['ldur-x', 0, 16, 11],
            ['add-i', 19, 0, 8],
            [bl, "rt_b_cons"]
        ]
    ),
    Lmod = al_nth(3, Base),
    Mirs = al_nth(4, Base),
    EscAir = [
        func,
        fv_gc_esc,
        [[x, val]],
        '->',
        [val],
        [attrs],
        [block, entry, [[x, val]], ['=', [v0, val], ['h.const', [data, v_r703]]], [ret, v0]]
    ],
    EscMir = [
        "xfn_r703_esc",
        0,
        0,
        nil,
        [[lbl, "xfn_r703_esc"], ['adr-ldr-x', 0, "xq_r703"], [ret]],
        nil,
        [
            ev,
            1,
            [
                'csp-v1',
                0,
                -1,
                [imap, [fn, "fv_gc_esc"], [0, 0, main, 1, 2], [0, 1, main, 2, 3]],
                [def, ["x", [[main, -2, 0]], "x0"], ["v0", [[main, 1, 0]], "x0"]],
                [use],
                [calls]
            ],
            ['air-fn', "fv_gc_esc"],
            [
                'tier2-v1',
                [sig, [params, val], [rets, val], legacy],
                [layout, [0, val, gpr, 0]],
                0,
                0,
                ['entry-copy', 0, 0],
                [calls]
            ]
        ]
    ],
    [al_nth(0, Base), al_nth(1, Base), al_nth(2, Base), (Lmod ++ [EscAir]), (Mirs ++ [EscMir])].

%% Build an AIR-bound 2-fn `-v2` dump testing GFP `raw-mv` fixnum return propagation into A-CSP (`x23` across safepoint).
% local
% -spec xav_a64_r703_rawmv_dump(string(), boolean()) -> list().
xav_a64_r703_rawmv_dump(Fname, NonfixP) ->
    Cnm = (Fname ++ "_cal"),
    Cins = case al_truthy(NonfixP) of
        true ->
            [
                [lbl, Cnm],
                [cbnz, 1, ".Lb1"],
                [movz, 0, 8, 0],
                [movz, 1, 16, 0],
                [ret],
                [lbl, ".Lb1"],
                ['mov-rr', 1, 0],
                [movz, 0, 8, 0],
                [ret]
            ];
        false ->
            [
                [lbl, Cnm],
                [cbnz, 1, ".Lb1"],
                [movz, 0, 8, 0],
                [movz, 1, 16, 0],
                [ret],
                [lbl, ".Lb1"],
                [movz, 0, 8, 0],
                [movz, 1, 24, 0],
                [ret]
            ]
    end,
    Minss = [
        [lbl, Fname],
        ['stp-pre', 29, 30, 31, -2],
        ['mov-rr', 29, 31],
        ['sub-i', 31, 31, 48],
        [movz, 16, 2, 0],
        ['stp-off', 19, 16, 29, -2],
        [movz, 16, 7, 0],
        ['stur-x', 16, 29, -24],
        ['stur-x', 23, 29, -40],
        ['mov-rr', 19, 0],
        [bl, Cnm],
        ['stur-x', 1, 29, -24],
        ['mov-rr', 23, 1],
        ['mov-rr', 0, 19],
        ['mov-rr', 1, 19],
        [bl, "rt_b_cons"],
        ['ldur-x', 1, 29, -24],
        ['mov-rr', 0, 19],
        [bl, "rt_b_cons"],
        ['add-i', 0, 23, 8],
        ['ldur-x', 19, 29, -16],
        ['ldur-x', 23, 29, -40],
        ['mov-rr', 31, 29],
        ['ldp-post', 29, 30, 31, 2],
        [ret]
    ],
    [
        'xa-air-a64-mir-dump-v2',
        "a64-r703mv",
        nil,
        [
            'air-module',
            m,
            [
                func,
                al_sym(Cnm),
                [[p, val], [c, b1]],
                '->',
                [val, val],
                [attrs, 'raw-mv'],
                [block, entry, [[p, val], [c, b1]], [br, c, b1, b0]],
                [
                    block,
                    b0,
                    nil,
                    ['=', [a, val], ['h.const', [i, 1]], [facts, fix]],
                    ['=', [b, val], ['h.const', [i, 2]], [facts, fix]],
                    [ret, a, b]
                ],
                case al_truthy(NonfixP) of
                    true -> [block, b1, nil, ['=', [a2, val], ['h.const', [i, 1]], [facts, fix]], [ret, a2, p]];
                    false ->
                        [
                            block,
                            b1,
                            nil,
                            ['=', [a2, val], ['h.const', [i, 1]], [facts, fix]],
                            ['=', [b2, val], ['h.const', [i, 3]], [facts, fix]],
                            [ret, a2, b2]
                        ]
                end
            ],
            [
                func,
                al_sym(Fname),
                [[x, val], [c, b1]],
                '->',
                [val],
                [attrs],
                [
                    block,
                    entry,
                    [[x, val], [c, b1]],
                    [
                        '=',
                        [[r0, val], [r1, val]],
                        [call, [sym, al_sym(Cnm)], x, c],
                        [attr, 'mv-exact', true],
                        [attr, abi, [['raw-mv'], [params, "val", "b1"], [rets, "val", "val"]]]
                    ],
                    ['=', [b1, i64], ['l.val.bits', r1]],
                    ['=', [k, val], ['call.rt', [sym, rt_b_cons], x, x]],
                    ['=', [k2, val], ['call.rt', [sym, rt_b_cons], x, r1]],
                    ['=', [b2, i64], ['l.add', b1, [i, 8]]],
                    ['=', [v, val], ['l.fix.word', b2], [attr, tag0, true]],
                    [ret, v]
                ]
            ]
        ],
        [
            [
                Cnm,
                0,
                16,
                true,
                Cins,
                nil,
                [
                    ev,
                    1,
                    [
                        'csp-v1',
                        0,
                        -1,
                        ([imap, [fn, Cnm], [0, 0, main, 1, 2], [1, 0, main, 2, 3], [1, 1, main, 3, 4], [1, 2, main, 4, 5]] ++ case al_truthy(NonfixP) of
                            true -> [[2, 0, main, 5, 8], [2, 1, main, 8, 9]];
                            false -> [[2, 0, main, 5, 7], [2, 1, main, 7, 8], [2, 2, main, 8, 9]]
                        end),
                        case al_truthy(NonfixP) of
                            true ->
                                [
                                    def,
                                    ["p", [[main, -2, 0]], "x0"],
                                    ["c", [[main, -2, 0]], "x1"],
                                    ["a", [[main, 2, 0]], "x0"],
                                    ["b", [[main, 3, 0]], "x1"],
                                    ["a2", [[main, 7, 0]], "x0"]
                                ];
                            false ->
                                [
                                    def,
                                    ["p", [[main, -2, 0]], "x0"],
                                    ["c", [[main, -2, 0]], "x1"],
                                    ["a", [[main, 2, 0]], "x0"],
                                    ["b", [[main, 3, 0]], "x1"],
                                    ["a2", [[main, 6, 0]], "x0"],
                                    ["b2", [[main, 7, 0]], "x1"]
                                ]
                        end,
                        [use],
                        [calls]
                    ],
                    ['air-fn', Cnm],
                    [
                        'tier2-v1',
                        [sig, [params, val, b1], [rets, val, val], ['raw-mv']],
                        [layout, [0, val, gpr, 0], [1, b1, gpr, 1]],
                        0,
                        0,
                        ['entry-copy', 0, 0],
                        [calls]
                    ]
                ]
            ],
            [
                Fname,
                2,
                64,
                true,
                Minss,
                nil,
                [
                    ev,
                    1,
                    [
                        'csp-v1',
                        2,
                        7,
                        [
                            imap,
                            [fn, Fname],
                            [0, 0, main, 9, 12],
                            [0, 1, main, 12, 13],
                            [0, 2, main, 13, 16],
                            [0, 3, main, 16, 19],
                            [0, 4, main, 19, 20],
                            [0, 5, main, 20, 20],
                            [0, 6, main, 20, 25]
                        ],
                        [
                            def,
                            ["x", [[main, -2, 0]], "x19"],
                            ["c", [[main, -2, 0]], "x1"],
                            ["r0", [[main, 10, 0]], "x0"],
                            ["r1", [[main, 10, 1]], "x1"],
                            ["b1", [[main, 12, 0]], "x23"],
                            ["k", [[main, 15, 0]], "x0"],
                            ["k2", [[main, 18, 0]], "x0"],
                            ["b2", [[main, 19, 0]], "x0"],
                            ["v", [[main, -1, 0]], "=b2"]
                        ],
                        [use],
                        [calls, [10, [air, 0, 0, main], 0], [15, [air, 0, 2, main], 1], [18, [air, 0, 3, main], 1]]
                    ],
                    ['air-fn', Fname],
                    [
                        'tier2-v1',
                        [sig, [params, val, b1], [rets, val], legacy],
                        [layout, [0, val, gpr, 0], [1, b1, gpr, 1]],
                        0,
                        0,
                        ['entry-copy', 0, 0],
                        [calls]
                    ]
                ]
            ]
        ]
    ].

%% R703 positive fixtures for `N=0` bitmask `orr-bm0`/`and-bm0`, `SP`-adj preserving tag-tests, store between `orr-r`
%% and `tst-bm`, bounds-checked quote-fixvec indexed load, and GFP `raw-mv` fixnum return across safepoint.
% local
% -spec xav_a64_pos_r703_cases() -> list().
xav_a64_pos_r703_cases() ->
    [
        [
            "a64-r703-pos-orrbm0-es32-gcslot",
            nil,
            xav_a64_csp_t_dump(
                "xfn_r703p1",
                2,
                [
                    [lbl, "xfn_r703p1"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['orr-bm0', 16, 31, 29, 0],
                    ['stur-x', 16, 29, -24],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            )
        ],
        [
            "a64-r703-pos-orrbm0-es4-gcslot",
            nil,
            xav_a64_csp_t_dump(
                "xfn_r703p2",
                2,
                [
                    [lbl, "xfn_r703p2"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['orr-bm0', 16, 31, 1, 56],
                    ['stur-x', 16, 29, -24],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            )
        ],
        [
            "a64-r703-pos-andbm0-es32-gcslot",
            nil,
            xav_a64_csp_t_dump(
                "xfn_r703p3",
                2,
                [
                    [lbl, "xfn_r703p3"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['and-bm0', 16, 0, 29, 0],
                    ['stur-x', 16, 29, -24],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            )
        ],
        [
            "a64-r703-pos-sp-adj-keeps-tagtest",
            nil,
            xav_a64_csp_t_dump(
                "xfn_r703p4",
                2,
                [
                    [lbl, "xfn_r703p4"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['and-bm', 12, 0, 0, 2],
                    ['sub-i', 31, 31, 16],
                    ['str-x', 16, 31, 0],
                    ['ldr-x', 16, 31, 0],
                    ['add-i', 31, 31, 16],
                    [cbnz, 12, ".Lskip"],
                    ['add-i', 19, 0, 8],
                    [bl, "rt_b_cons"],
                    [lbl, ".Lskip"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            )
        ],
        [
            "a64-r703-pos-orr-store-tstbm-mul",
            nil,
            xav_a64_csp_t_dump(
                "xfn_r703p5",
                2,
                [
                    [lbl, "xfn_r703p5"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 48],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['orr-r', 16, 0, 1],
                    ['stur-x', 16, 29, -40],
                    ['tst-bm', 16, 0, 2],
                    [bcond, "ne", ".Lskip"],
                    [mul, 16, 0, 1],
                    ['stur-x', 16, 29, -24],
                    [bl, "rt_b_cons"],
                    [lbl, ".Lskip"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            )
        ],
        [
            "a64-r703-pos-fxv-bchk-ldur11",
            nil,
            xav_a64_r703_fxv_dump(
                "xfn_r703p6",
                [
                    ['ldur-x', 2, 0, 3],
                    [movz, 16, 0, 0],
                    ['cmp-r-lsl', 16, 2, 3],
                    [bcond, "cs", ".Lskip"],
                    ['add-r', 16, 0, 16],
                    ['ldur-x', 0, 16, 11],
                    ['add-i', 19, 0, 8],
                    [bl, "rt_b_cons"]
                ]
            )
        ],
        ["a64-r703-pos-rawmv-gfp-x23", nil, xav_a64_r703_rawmv_dump("xfn_r703p7", nil)],
        ["a64-csp-pos-r5ub-fix-step8", nil, xav_a64_csp_r5ub_dump("xfn_r5ub_p1", true, 8, nil)],
        ["a64-csp-pos-r5ub-fix-step1", nil, xav_a64_csp_r5ub_dump("xfn_r5ub_p2", true, 1, nil)],
        [
            "a64-r14-pos-andbm-merge-intp",
            nil,
            xav_a64_csp_t_dump(
                "xfn_intp_p1",
                2,
                [
                    [lbl, "xfn_intp_p1"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['and-bm', 10, 0, 0, 2],
                    [cbz, 10, ".Ljoin"],
                    ['cmp-i', 10, 6],
                    [bcond, "eq", ".Ljoin"],
                    [b, ".Lskip"],
                    [lbl, ".Ljoin"],
                    [cbnz, 10, ".Lskip"],
                    ['add-i', 19, 0, 8],
                    [bl, "rt_b_cons"],
                    [lbl, ".Lskip"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            )
        ],
        [
            "a64-r14-pos-cmpi-cmni-fixconst",
            nil,
            xav_a64_csp_t_dump(
                "xfn_fxc_p1",
                2,
                [
                    [lbl, "xfn_fxc_p1"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['cmp-i', 0, 64],
                    [bcond, "eq", ".Lfx"],
                    ['cmn-i', 0, 32],
                    [bcond, "ne", ".Lskip"],
                    [lbl, ".Lfx"],
                    ['add-i', 19, 0, 8],
                    [bl, "rt_b_cons"],
                    [lbl, ".Lskip"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            )
        ],
        ["a64-csp-pos-andbm-gap-raw-spill", nil, xav_a64_csp_andbm_gap_dump("xfn_abgap_p1", nil)],
        ["a64-csp-pos-nhr-char-code-at", nil, xav_a64_csp_nhr_call_dump("xfn_nhr_ok", "rt_b_char_code_at")]
    ].

%% Build a `csp-v1` dump testing `and-bm r src 0 2` separated from `cbnz r` by unrelated instructions (`clob-src-p` nil)
%% vs a clobber of `src` (`clob-src-p` t), followed by a raw-slot spill of `src` across a safepoint and reload into `x17`.
% local
% -spec xav_a64_csp_andbm_gap_dump(string(), boolean()) -> list().
xav_a64_csp_andbm_gap_dump(Fname, ClobSrcP) ->
    Mid = case al_truthy(ClobSrcP) of
        true -> ['mov-rr', 1, 0];
        false -> ['sub-i', 16, 16, 8]
    end,
    Insts = [
        [lbl, Fname],
        ['stp-pre', 29, 30, 31, -2],
        ['mov-rr', 29, 31],
        ['sub-i', 31, 31, 48],
        [movz, 16, 2, 0],
        ['stp-off', 19, 16, 29, -2],
        [movz, 16, 7, 0],
        ['stur-x', 16, 29, -24],
        ['mov-rr', 19, 0],
        ['and-bm', 10, 1, 0, 2],
        Mid,
        ['stur-x', 16, 29, -40],
        [cbnz, 10, ".Ltrap"],
        ['stur-x', 1, 29, -48],
        ['mov-rr', 0, 19],
        ['mov-rr', 1, 19],
        [bl, "rt_b_cons"],
        ['ldur-x', 17, 29, -48],
        ['add-i', 0, 17, 8],
        ['ldur-x', 19, 29, -16],
        ['mov-rr', 31, 29],
        ['ldp-post', 29, 30, 31, 2],
        [ret],
        [lbl, ".Ltrap"],
        ['mov-rr', 0, 1],
        [bl, "rt_err_i64_val"],
        [brk, 0]
    ],
    [
        'xa-air-a64-mir-dump-v2',
        "a64-abgap",
        nil,
        [
            'air-module',
            m,
            [
                func,
                al_sym(Fname),
                [[a, val], [p, val]],
                '->',
                [val],
                [attrs],
                [
                    block,
                    entry,
                    [[a, val], [p, val]],
                    ['=', [b0, i64], ['l.val.bits', p]],
                    ['=', [t0, i64], ['l.and', b0, [i, 7]]],
                    ['=', [c0, b1], ['l.eq', t0, [i, 0]]],
                    [br, c0, ok, bad]
                ],
                [
                    block,
                    ok,
                    nil,
                    ['=', [r, val], ['call.rt', [sym, rt_b_cons], a, a]],
                    ['=', [s0, i64], ['l.add', b0, [i, 8]]],
                    ['=', [rv, val], ['l.fix.word', s0], [attr, tag0, true]],
                    [ret, rv]
                ],
                [block, bad, nil, [attrs, cold], [trap, [sym, i64], p]]
            ]
        ],
        [
            [
                Fname,
                2,
                64,
                true,
                Insts,
                nil,
                [
                    ev,
                    1,
                    [
                        'csp-v1',
                        2,
                        7,
                        [
                            imap,
                            [fn, Fname],
                            [0, 0, main, 9, 9],
                            [0, 1, main, 9, 12],
                            [0, 2, main, 12, 12],
                            [0, 3, main, 12, 13],
                            [1, 0, main, 13, 17],
                            [1, 1, main, 17, 19],
                            [1, 2, main, 19, 19],
                            [1, 3, main, 19, 23],
                            [2, 0, main, 23, 27]
                        ],
                        [
                            def,
                            ["a", [[main, -2, 0]], "x19"],
                            ["p", [[main, -2, 0]], "x1"],
                            ["b0", [[main, -1, 0]], "=p"],
                            ["t0", [[main, 9, 0]], "x10"],
                            ["r", [[main, 16, 0]], "x0"],
                            ["s0", [[main, 18, 0]], "x0"],
                            ["rv", [[main, -1, 0]], "=s0"]
                        ],
                        [use],
                        [calls, [16, [air, 1, 0, main], 1], [25, [rt, trap], 0]]
                    ],
                    ['air-fn', Fname],
                    [
                        'tier2-v1',
                        [sig, [params, val, val], [rets, val], legacy],
                        [layout, [0, val, gpr, 0], [1, val, gpr, 1]],
                        0,
                        0,
                        ['entry-copy', 0, 0],
                        [calls]
                    ]
                ]
            ]
        ]
    ].

%% Build an AIR-bound `-v2` bottom-test loop dump exercising an R5-unboxed `l.val.bits` param (`fix-p`) carried in `x24`
%% across a safepoint call with step `step` and optional GC-slot store (`spill-gc-p`).
% local
% -spec xav_a64_csp_r5ub_dump(string(), boolean(), integer(), boolean()) -> list().
xav_a64_csp_r5ub_dump(Fname, FixP, Step, SpillGcP) ->
    Pp = case al_truthy(FixP) of
        true -> [p, val, [[range, 0, 1000], fix]];
        false -> [p, val]
    end,
    SpIns = case al_truthy(SpillGcP) of
        true -> [['stur-x', 24, 29, -24]];
        false -> nil
    end,
    Ci = case al_truthy(SpillGcP) of
        true -> 16;
        false -> 15
    end,
    SubI = al_wrap((Ci + 2)),
    HdrI = al_wrap((SubI + 1)),
    DoneI = al_wrap((HdrI + 2)),
    EndI = al_wrap((DoneI + 7)),
    Insts = append(
        [
            [lbl, Fname],
            ['stp-pre', 29, 30, 31, -2],
            ['mov-rr', 29, 31],
            ['sub-i', 31, 31, 48],
            [movz, 16, 2, 0],
            ['stp-off', 19, 16, 29, -2],
            [movz, 16, 7, 0],
            ['stur-x', 16, 29, -24],
            ['stur-x', 24, 29, -40],
            ['mov-rr', 19, 0],
            ['mov-rr', 24, 1],
            [b, ".Lhdr"],
            [lbl, ".Lbody"],
            ['mov-rr', 0, 19],
            ['mov-rr', 1, 19]
        ],
        SpIns,
        [
            [bl, "rt_b_cons"],
            ['mov-rr', 19, 0],
            ['sub-i', 24, 24, Step],
            [lbl, ".Lhdr"],
            [tbz, 24, 63, ".Lbody"],
            [lbl, ".Ldone"],
            ['mov-rr', 0, 19],
            ['ldur-x', 19, 29, -16],
            ['ldur-x', 24, 29, -40],
            ['mov-rr', 31, 29],
            ['ldp-post', 29, 30, 31, 2],
            [ret]
        ]
    ),
    [
        'xa-air-a64-mir-dump-v2',
        "a64-r5ub",
        nil,
        [
            'air-module',
            m,
            [
                func,
                al_sym(Fname),
                [[a, val], Pp],
                '->',
                [val],
                [attrs],
                [
                    block,
                    pre,
                    [[a, val], Pp],
                    ['=', ['_r5ub_0', i64], ['l.val.bits', p]],
                    [jump, entry, a, '_r5ub_0']
                ],
                [block, entry, [[a1, val], [l_0, i64]], ['=', [c, b1], ['l.ge', l_0, [i, 0]]], [br, c, body, done]],
                [
                    block,
                    body,
                    nil,
                    ['=', [r, val], ['call.rt', [sym, rt_b_cons], a1, a1]],
                    ['=', [l_next, i64], ['l.sub', l_0, [i, Step]]],
                    [jump, entry, r, l_next]
                ],
                [block, done, nil, [ret, a1]]
            ]
        ],
        [
            [
                Fname,
                2,
                64,
                true,
                Insts,
                nil,
                [
                    ev,
                    1,
                    [
                        'csp-v1',
                        2,
                        7,
                        [
                            imap,
                            [fn, Fname],
                            [0, 0, main, 10, 11],
                            [0, 1, main, 11, 11],
                            [1, 0, main, 11, 11],
                            [1, 1, main, 11, 12],
                            [2, 0, main, 12, al_wrap((Ci + 2))],
                            [2, 1, main, al_wrap((Ci + 2)), DoneI],
                            [2, 2, main, DoneI, DoneI],
                            [3, 0, main, DoneI, EndI]
                        ],
                        [
                            def,
                            ["a", [[main, -2, 0]], "x19"],
                            ["p", [[main, -2, 0]], "x1"],
                            ["a1", [[main, -2, 0]], "x19"],
                            ["l_0", [[main, -2, 0]], "x24"],
                            ["_r5ub_0", [[main, 10, 0]], "x24"],
                            ["r", [[main, Ci, 0]], "x0"],
                            ["l_next", [[main, SubI, 0]], "x24"]
                        ],
                        [use],
                        [calls, [Ci, [air, 2, 0, main], 1]]
                    ],
                    ['air-fn', Fname],
                    [
                        'tier2-v1',
                        [sig, [params, val, val], [rets, val], legacy],
                        [layout, [0, val, gpr, 0], [1, val, gpr, 1]],
                        0,
                        0,
                        ['entry-copy', 0, 0],
                        [calls]
                    ]
                ]
            ]
        ]
    ].

%% Build an AIR-bound `-v2` dump passing a `gcok`-joined heap pointer in `x24` into a `(fix)` block parameter `tp` across
%% a safepoint call, verifying `c0` never upgrades `gcok` to `tag0`.
% local
% -spec xav_a64_csp_c0_gcok_dump(string()) -> list().
xav_a64_csp_c0_gcok_dump(Fname) ->
    Insts = [
        [lbl, Fname],
        ['stp-pre', 29, 30, 31, -2],
        ['mov-rr', 29, 31],
        ['sub-i', 31, 31, 48],
        [movz, 16, 2, 0],
        ['stp-off', 19, 16, 29, -2],
        [movz, 16, 7, 0],
        ['stur-x', 16, 29, -24],
        ['stur-x', 24, 29, -40],
        ['mov-rr', 19, 0],
        [cbnz, 2, ".Lb1"],
        ['mov-rr', 24, 1],
        [b, ".Lj1"],
        [lbl, ".Lb1"],
        ['mov-rr', 24, 0],
        [lbl, ".Lj1"],
        [b, ".Lj2"],
        [lbl, ".Lj2"],
        ['mov-rr', 0, 19],
        ['mov-rr', 1, 19],
        [bl, "rt_b_cons"],
        ['mov-rr', 0, 24],
        ['ldur-x', 19, 29, -16],
        ['ldur-x', 24, 29, -40],
        ['mov-rr', 31, 29],
        ['ldp-post', 29, 30, 31, 2],
        [ret]
    ],
    [
        'xa-air-a64-mir-dump-v2',
        "a64-c0neg",
        nil,
        [
            'air-module',
            m,
            [
                func,
                al_sym(Fname),
                [[a, val], [b, val], [c, b1]],
                '->',
                [val],
                [attrs],
                [block, entry, [[a, val], [b, val], [c, b1]], [br, c, b1, b2]],
                [block, b1, nil, [jump, j1, a]],
                [block, b2, nil, [jump, j1, b]],
                [block, j1, [[m, val]], [jump, j2, m]],
                [block, j2, [[tp, val, [fix]]], ['=', [r, val], ['call.rt', [sym, rt_b_cons], a, a]], [ret, tp]]
            ]
        ],
        [
            [
                Fname,
                2,
                64,
                true,
                Insts,
                nil,
                [
                    ev,
                    1,
                    [
                        'csp-v1',
                        2,
                        7,
                        [
                            imap,
                            [fn, Fname],
                            [0, 0, main, 10, 11],
                            [2, 0, main, 11, 13],
                            [1, 0, main, 13, 15],
                            [3, 0, main, 15, 17],
                            [4, 0, main, 17, 21],
                            [4, 1, main, 21, 27]
                        ],
                        [
                            def,
                            ["a", [[main, -2, 0]], "x19"],
                            ["b", [[main, -2, 0]], "x1"],
                            ["c", [[main, -2, 0]], "x2"],
                            ["m", [[main, -2, 0]], "x24"],
                            ["tp", [[main, -2, 0]], "x24"],
                            ["r", [[main, 20, 0]], "x0"]
                        ],
                        [use],
                        [calls, [20, [air, 4, 0, main], 1]]
                    ],
                    ['air-fn', Fname],
                    [
                        'tier2-v1',
                        [sig, [params, val, val, b1], [rets, val], legacy],
                        [layout, [0, val, gpr, 0], [1, val, gpr, 1], [2, b1, gpr, 2]],
                        0,
                        0,
                        ['entry-copy', 0, 0],
                        [calls]
                    ]
                ]
            ]
        ]
    ].

%% Build an AIR-bound AArch64 MIR dump testing two-predecessor `(jump join b)` vs `(jump join (i 40))` with optional reload.
% local
% -spec xav_a64_csp_lit_i64_dump(string(), integer(), boolean()) -> list().
xav_a64_csp_lit_i64_dump(Fname, W, ReloadP) ->
    [
        'xa-air-a64-mir-dump-v2',
        "a64-liti64",
        nil,
        [
            'air-module',
            m,
            [
                func,
                al_sym(Fname),
                [[a, val], [b, i64], [c, b1]],
                '->',
                [val],
                [attrs],
                [block, entry, [[a, val], [b, i64], [c, b1]], [br, c, b1, b2]],
                [block, b1, nil, [jump, join, b]],
                [block, b2, nil, [jump, join, [i, 40]]],
                [
                    block,
                    join,
                    [[p, i64]],
                    [attrs, cold],
                    ['=', [v, val], ['l.fix.word', p], [attr, tag0, true]],
                    ['=', [r, val], ['call.rt', [sym, rt_b_cons], a, a]],
                    [ret, v]
                ]
            ]
        ],
        [
            [
                Fname,
                2,
                32,
                true,
                [
                    [lbl, Fname],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    [cbnz, 2, ".Lb1"],
                    [lbl, ".Lb2"],
                    [movz, 3, W, 0],
                    [b, ".Ljoin"],
                    [lbl, ".Lb1"],
                    ['mov-rr', 3, 1],
                    [lbl, ".Ljoin"],
                    ['stur-x', 3, 29, -24],
                    ['mov-rr', 1, 0],
                    [bl, "rt_b_cons"],
                    case al_truthy(ReloadP) of
                        true -> ['ldur-x', 3, 29, -24];
                        false -> [movz, 3, 0, 0]
                    end,
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['mov-rr', 0, 3],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ],
                nil,
                [
                    ev,
                    1,
                    [
                        'csp-v1',
                        2,
                        7,
                        [
                            imap,
                            [fn, Fname],
                            [0, 0, main, 8, 9],
                            [2, 0, main, 9, 12],
                            [1, 0, main, 12, 14],
                            [3, 0, main, 14, 14],
                            [3, 1, main, 14, 21],
                            [3, 2, main, 21, 26]
                        ],
                        [
                            def,
                            ["a", [[main, -2, 0]], "x0"],
                            ["b", [[main, -2, 0]], "x1"],
                            ["c", [[main, -2, 0]], "x2"],
                            ["p", [[main, -2, 0]], "x3"],
                            ["v", [[main, -1, 0]], "=p"],
                            ["r", [[main, 17, 0]], "x0"]
                        ],
                        [use],
                        [calls, [17, [air, 3, 1, main], 1]],
                        [site, 17, [plan, ["x3", val, -24]]]
                    ],
                    ['air-fn', Fname],
                    [
                        'tier2-v1',
                        [sig, [params, val, i64, b1], [rets, val], legacy],
                        [layout, [0, val, gpr, 0], [1, i64, gpr, 1], [2, b1, gpr, 2]],
                        0,
                        0,
                        ['entry-copy', 0, 0],
                        [calls]
                    ]
                ]
            ]
        ]
    ].

%% Build a 2-function AArch64 R1-R4 dump where caller adds 8 to `h`'s return and stores into a GC slot.
%% `mode`: `'ok` (fixnum join), `'nonfix` (mixed edge), `'handler` (`(attrs handler)`), `'entry` (entry backedge), `'switch`.
% local
% -spec xav_a64_r14_phi_dump(string(), atom()) -> list().
xav_a64_r14_phi_dump(Prefix, Mode) ->
    Hnm = (Prefix ++ "_h"),
    Cnm = (Prefix ++ "_c"),
    Hsym = al_sym(Hnm),
    HAir = case (Mode =:= entry) of
        true -> [
            func,
            Hsym,
            [[x, val], [c, b1]],
            '->',
            [val],
            [attrs],
            [
                block,
                entry,
                [[x, val], [c, b1]],
                ['=', [z, val], ['h.const', [i, 0]]],
                [br, c, [done], [entry, z, c]]
            ],
            [block, done, nil, [ret, x]]
        ];
        false -> case (Mode =:= switch) of
            true -> [
                func,
                Hsym,
                [[x, val, [fix]], [y, val], [k, i64], [c, b1]],
                '->',
                [val],
                [attrs],
                [block, entry, [[x, val, [fix]], [y, val], [k, i64], [c, b1]], [br, c, [join, x], swb]],
                [block, swb, nil, [switch, k, [[[i, 1], [join, y]]], [default, [join, x]]]],
                [block, join, [[p, val]], [ret, p]]
            ];
            false -> [
                func,
                Hsym,
                case (Mode =:= nonfix) of
                    true -> [[x, val, [fix]], [y, val], [c, b1]];
                    false -> [[x, val, [fix]], [y, val, [fix]], [c, b1]]
                end,
                '->',
                [val],
                [attrs],
                [block, entry, [[x, val], [y, val], [c, b1]], [br, c, [join, x], [join, y]]],
                case (Mode =:= handler) of
                    true -> [block, join, [[p, val]], [attrs, handler], [ret, p]];
                    false -> [block, join, [[p, val]], [ret, p]]
                end
            ]
        end
    end,
    CAir = case (Mode =:= entry) of
        true -> [
            func,
            al_sym(Cnm),
            [[x, val], [c, b1]],
            '->',
            [val],
            [attrs],
            [block, entry, [[x, val], [c, b1]], ['=', [r, val], [call, [sym, Hsym], x, c]], [ret, r]]
        ];
        false -> case (Mode =:= switch) of
            true -> [
                func,
                al_sym(Cnm),
                [[x, val, [fix]], [y, val], [k, i64], [c, b1]],
                '->',
                [val],
                [attrs],
                [
                    block,
                    entry,
                    [[x, val, [fix]], [y, val], [k, i64], [c, b1]],
                    ['=', [r, val], [call, [sym, Hsym], x, y, k, c]],
                    [ret, r]
                ]
            ];
            false -> [
                func,
                al_sym(Cnm),
                [[x, val, [fix]], [y, val], [c, b1]],
                '->',
                [val],
                [attrs],
                [
                    block,
                    entry,
                    [[x, val, [fix]], [y, val], [c, b1]],
                    ['=', [r, val], [call, [sym, Hsym], x, y, c]],
                    [ret, r]
                ]
            ]
        end
    end,
    HIns = case (Mode =:= entry) of
        true -> [[lbl, Hnm], [cbnz, 1, ".L1"], [movz, 0, 0, 0], [b, Hnm], [lbl, ".L1"], [ret]];
        false -> case (Mode =:= ok) of
            true -> [[lbl, Hnm], [cbnz, 2, ".L1"], [movz, 0, 16, 0], [lbl, ".L1"], [ret]];
            false -> [[lbl, Hnm], [cbnz, 2, ".L1"], ['mov-rr', 0, 1], [lbl, ".L1"], [ret]]
        end
    end,
    CPre = case (Mode =:= ok) of
        true -> [[movz, 0, 8, 0], [movz, 1, 16, 0]];
        false -> nil
    end,
    [
        'xa-air-a64-mir-dump',
        "a64-r14-phi",
        nil,
        ['air-module', m, HAir, CAir],
        [
            [Hnm, 0, 16, true, HIns, nil],
            [
                Cnm,
                2,
                32,
                true,
                append(
                    [
                        [lbl, Cnm],
                        ['stp-pre', 29, 30, 31, -2],
                        ['mov-rr', 29, 31],
                        ['sub-i', 31, 31, 32],
                        [movz, 16, 2, 0],
                        ['stp-off', 19, 16, 29, -2],
                        [movz, 16, 7, 0],
                        ['stur-x', 16, 29, -24]
                    ],
                    CPre,
                    [
                        [bl, Hnm],
                        ['add-i', 1, 0, 8],
                        ['stur-x', 1, 29, -24],
                        [bl, "rt_b_cons"],
                        ['ldur-x', 19, 29, -16],
                        ['mov-rr', 31, 29],
                        ['ldp-post', 29, 30, 31, 2],
                        [ret]
                    ]
                ),
                nil
            ]
        ]
    ].

%% Machine-fault negative with re-derived evidence (`want` the rejecting rule's message).
% local
% -spec xav_a64_csp_mfault(string(), integer(), list(), string()) -> list().
xav_a64_csp_mfault(Nm, Ngc, Insts, Want) ->
    [Nm, nil, xav_a64_csp_t_dump("xfn_cspm", Ngc, Insts), Want].

%% Negative machine-only fixtures: evidence shape, frame and prologue footprint stores (A-CSP-4).
% local
% -spec xav_a64_neg_csp_cases_a() -> list().
xav_a64_neg_csp_cases_a() ->
    F = xav_a64_csp_f_trapu("xfn_cspn"),
    Ev = xav_a64_csp_t_ev(F),
    Fm = xav_a64_csp_f_trapu("xfn_cspm"),
    Pro = fun(Ins) -> xav_a64_csp_subst(Fm, ['stp-off', 17, 17, 29, -6], al_cons(['stp-off', 17, 17, 29, -6], Ins)) end,
    [
        [
            "a64-csp-neg-no-ev",
            nil,
            ['xa-air-a64-mir-dump-v2', "a64-test", nil, nil, [["xfn_cspn", 5, 80, true, F, nil]]],
            "lacks its (ev 1"
        ],
        [
            "a64-csp-neg-no-csp-sec",
            nil,
            xav_a64_csp_v2("xfn_cspn", 5, F, [ev, 1, ['tier2-v1']]),
            "lacks its (csp-v1"
        ],
        [
            "a64-csp-neg-unknown-sec",
            nil,
            xav_a64_csp_v2("xfn_cspn", 5, F, (Ev ++ [['bogus-v9']])),
            "unknown evidence section"
        ],
        [
            "a64-csp-neg-imap-claim",
            nil,
            xav_a64_csp_v2(
                "xfn_cspn",
                5,
                F,
                xav_a64_csp_map_sec(
                    Ev,
                    fun(S) -> xav_a64_csp_subst(S, [imap], [[imap, [fn, "f"], [0, 0, main, 0, 1]]]) end
                )
            ),
            "bindings in a dump without AIR-L"
        ],
        [
            "a64-csp-neg-site-no-air",
            nil,
            xav_a64_csp_v2(
                "xfn_cspn",
                5,
                F,
                xav_a64_csp_map_sec(Ev, fun(S_1) -> (S_1 ++ [[site, 24, [plan]]]) end)
            ),
            "site record on a noreturn trap call"
        ],
        [
            "a64-csp-neg-use-claim",
            nil,
            xav_a64_csp_v2(
                "xfn_cspn",
                5,
                F,
                xav_a64_csp_map_sec(Ev, fun(S_2) -> xav_a64_csp_subst(S_2, [use], [[use, [x]]]) end)
            ),
            "malformed (csp-v1"
        ],
        [
            "a64-csp-neg-delete-call",
            nil,
            xav_a64_csp_v2(
                "xfn_cspn",
                5,
                F,
                xav_a64_csp_map_sec(Ev, fun(S_3) -> xav_a64_csp_subst(S_3, al_nth(6, S_3), [[calls]]) end)
            ),
            "has no call record"
        ],
        [
            "a64-csp-neg-pend",
            nil,
            xav_a64_csp_v2(
                "xfn_cspn",
                5,
                F,
                xav_a64_csp_map_sec(
                    Ev,
                    fun(S_4) -> [al_nth(0, S_4) | [al_nth(1, S_4) | al_cons(3, xav_a64_csp_drop_n(S_4, 3))]] end
                )
            ),
            "differs from the prologue"
        ],
        [
            "a64-csp-neg-ngc",
            nil,
            xav_a64_csp_v2("xfn_cspn", 4, F, Ev),
            "differs from the entry's counted slots"
        ],
        xav_a64_csp_mfault(
            "a64-csp-neg-pro-stur-d",
            5,
            Pro([['stur-d', 8, 29, -24]]),
            "raw, FP or non-root word"
        ),
        xav_a64_csp_mfault(
            "a64-csp-neg-pro-stp-d",
            5,
            Pro([['stp-d-off', 8, 9, 29, -4]]),
            "raw, FP or non-root word"
        ),
        xav_a64_csp_mfault(
            "a64-csp-neg-pro-x23",
            5,
            Pro([['stur-x', 23, 29, -24]]),
            "raw, FP or non-root word"
        ),
        xav_a64_csp_mfault(
            "a64-csp-neg-pro-xzr",
            5,
            Pro([['stur-x', 31, 29, -48]]),
            "raw, FP or non-root word"
        ),
        xav_a64_csp_mfault(
            "a64-csp-neg-prologue-count",
            5,
            xav_a64_csp_subst(Fm, [movz, 16, 5, 0], [[movz, 16, 2, 0]]),
            "differs from the entry's counted slots"
        )
    ].

%% Negative machine-only fixtures: body stores through x29-derived registers, the count header, raw words in GC slots
%% and clobbered scratch reads (A-CSP-4/6).
% local
% -spec xav_a64_neg_csp_cases_b() -> list().
xav_a64_neg_csp_cases_b() ->
    Bd = fun(Ins) -> xav_a64_csp_f_body("xfn_cspm", Ins) end,
    [
        xav_a64_csp_mfault(
            "a64-csp-neg-str-d-top",
            5,
            Bd([['stur-d', 0, 29, -16]]),
            "into the GC slot footprint"
        ),
        xav_a64_csp_mfault(
            "a64-csp-neg-str-d-bottom",
            5,
            Bd([['stur-d', 0, 29, -48]]),
            "into the GC slot footprint"
        ),
        xav_a64_csp_mfault(
            "a64-csp-neg-str-w-slot",
            5,
            Bd([['stur-w', 3, 29, -40]]),
            "into the GC slot footprint"
        ),
        xav_a64_csp_mfault(
            "a64-csp-neg-hdr-store",
            5,
            Bd([['stur-x', 2, 29, -8]]),
            "store to the count header"
        ),
        xav_a64_csp_mfault(
            "a64-csp-neg-mov-x29-d",
            5,
            Bd([['mov-rr', 8, 29], ['stur-d', 0, 8, -16]]),
            "into the GC slot footprint"
        ),
        xav_a64_csp_mfault(
            "a64-csp-neg-sub-i-x29-d",
            5,
            Bd([['sub-i', 8, 29, 16], ['stur-d', 0, 8, 0]]),
            "into the GC slot footprint"
        ),
        xav_a64_csp_mfault(
            "a64-csp-neg-sub-r-hdr",
            5,
            Bd([[movz, 17, 8, 0], ['sub-r', 17, 29, 17], ['stur-x', 0, 17, 0]]),
            "store to the count header"
        ),
        xav_a64_csp_mfault(
            "a64-csp-neg-sub-i12-slot",
            5,
            Bd([['sub-i12', 17, 29, 1], ['add-i', 17, 17, 4080], ['stur-d', 0, 17, 0]]),
            "into the GC slot footprint"
        ),
        xav_a64_csp_mfault(
            "a64-csp-neg-sub-r-unknown",
            5,
            Bd([['sub-r', 17, 29, 9], ['stur-x', 0, 17, 0]]),
            "unknown-offset"
        ),
        xav_a64_csp_mfault(
            "a64-csp-neg-clob-into-slot",
            5,
            xav_a64_csp_f_call("xfn_cspm", [['stur-x', 9, 29, -24]]),
            "a clobbered register"
        ),
        xav_a64_csp_mfault(
            "a64-csp-neg-x16-after-call",
            5,
            xav_a64_csp_f_call("xfn_cspm", [['mov-rr', 3, 16]]),
            "x16 read after a call"
        ),
        xav_a64_csp_mfault(
            "a64-csp-neg-x16-fallthrough-lbl",
            5,
            xav_a64_csp_f_call("xfn_cspm", [[lbl, 99], ['mov-rr', 3, 16]]),
            "x16 read after a call"
        ),
        xav_a64_csp_mfault(
            "a64-csp-neg-x9-after-call",
            5,
            xav_a64_csp_f_call("xfn_cspm", [['mov-rr', 3, 9]]),
            "x9 read after a call"
        )
    ].

%% Negatives over the trap fixtures: forwarding-trap and noreturn-trap origins must match their machine shapes.
% local
% -spec xav_a64_neg_csp_cases_c() -> list().
xav_a64_neg_csp_cases_c() ->
    Tu = xav_a64_csp_f_trapu("xfn_cspt"),
    Dv = xav_a64_csp_f_div("xfn_cspt"),
    EvTu = xav_a64_csp_t_ev(Tu),
    EvDv = xav_a64_csp_t_ev(Dv),
    Ab = xav_a64_csp_f_call("xfn_cspt", nil),
    Cs = fun(Ev, C) -> xav_a64_csp_map_sec(Ev, fun(S) -> xav_a64_csp_subst(S, al_nth(6, S), C) end) end,
    [
        [
            "a64-csp-neg-trap-user-as-trap",
            nil,
            xav_a64_csp_v2("xfn_cspt", 5, Tu, Cs(EvTu, [[calls, [24, [rt, trap], 0]]])),
            "does not match its machine shape"
        ],
        [
            "a64-csp-neg-trap-user-brk",
            nil,
            xav_a64_csp_v2(
                "xfn_cspt",
                5,
                xav_a64_csp_subst(Tu, [movz, 16, 7, 0], [[brk, 0], [movz, 16, 7, 0]]),
                EvTu
            ),
            "does not match its machine shape"
        ],
        [
            "a64-csp-neg-trap-user-no-ret",
            nil,
            xav_a64_csp_v2("xfn_cspt", 5, xav_a64_csp_subst(Tu, [lbl, 10], [[lbl, 10], [b, 10]]), EvTu),
            "does not match its machine shape"
        ],
        [
            "a64-csp-neg-trap-user-bne-target",
            nil,
            xav_a64_csp_v2(
                "xfn_cspt",
                5,
                xav_a64_csp_subst(
                    xav_a64_csp_subst(Tu, [bcond, "ne", 10], [[bcond, "ne", 11]]),
                    [lbl, 10],
                    [[lbl, 10], [lbl, 11]]
                ),
                EvTu
            ),
            "does not match its machine shape"
        ],
        [
            "a64-csp-neg-trap-user-no-forward",
            nil,
            xav_a64_csp_v2("xfn_cspt", 5, xav_a64_csp_subst(Tu, ['str-x', 16, 28, 224], [[nop]]), EvTu),
            "does not match its machine shape"
        ],
        [
            "a64-csp-neg-air-rt-b-error-as-trap-user",
            nil,
            xav_a64_csp_v2("xfn_cspt", 5, Ab, Cs(xav_a64_csp_t_ev(Ab), [[calls, [24, [rt, 'trap-user'], 0]]])),
            "does not match its machine shape"
        ],
        [
            "a64-csp-neg-div-trap-as-call",
            nil,
            xav_a64_csp_v2(
                "xfn_cspt",
                0,
                Dv,
                Cs(EvDv, [[calls, [16, [call, "rt_div_zero"], 1], [21, [rt, trap], 0]]])
            ),
            "does not match its machine shape"
        ],
        [
            "a64-csp-neg-div-trap-as-trap-user",
            nil,
            xav_a64_csp_v2(
                "xfn_cspt",
                0,
                Dv,
                Cs(EvDv, [[calls, [16, [rt, 'trap-user'], 0], [21, [rt, trap], 0]]])
            ),
            "does not match its machine shape"
        ],
        [
            "a64-csp-neg-sp-bit",
            nil,
            xav_a64_csp_v2(
                "xfn_cspt",
                5,
                Ab,
                Cs(xav_a64_csp_t_ev(Ab), [[calls, [24, [call, "rt_b_error"], 0]]])
            ),
            "recorded safepoint bit"
        ],
        [
            "a64-csp-neg-dup-call",
            nil,
            xav_a64_csp_v2(
                "xfn_cspt",
                5,
                Ab,
                Cs(xav_a64_csp_t_ev(Ab), [[calls, [24, [call, "rt_b_error"], 1], [24, [call, "rt_b_error"], 1]]])
            ),
            "duplicate call record"
        ]
    ].

%% Build an unprivileged AIR-bound AArch64 MIR dump with one function `fname` and instruction list `insts`.
% local
% -spec xav_a64_l2_air_dump(string(), list()) -> list().
xav_a64_l2_air_dump(Fname, Insts) ->
    [
        'xa-air-a64-mir-dump-v2',
        "l2-neg",
        nil,
        [
            'air-module',
            m,
            [func, al_sym(Fname), [[a, val]], '->', [val], [attrs], [block, b0, [[a, val]], [ret, a]]]
        ],
        [[Fname, 0, 16, true, Insts, nil, [ev, 1]]]
    ].

%% L2-Opus (privileged D4a/system opcodes in unprivileged AArch64 AIR-bound MIR) and L1-Opus (large rt_alloc > 32768 B).
% local
% -spec xav_a64_neg_l2_cases() -> list().
xav_a64_neg_l2_cases() ->
    [
        [
            "l2-neg-a64-unpriv-air-msr",
            nil,
            xav_a64_l2_air_dump(
                "xfn_a64l2_1",
                [[lbl, "xfn_a64l2_1"], ['msr-sysreg', 0, 24345], [movz, 0, 7, 0], [ret]]
            ),
            "xfn_a64l2_1@1: forbidden privileged/system instruction in unprivileged AIR-bound MIR: msr-sysreg"
        ],
        [
            "l2-neg-a64-unpriv-air-dc-ivac",
            nil,
            xav_a64_l2_air_dump("xfn_a64l2_2", [[lbl, "xfn_a64l2_2"], ['dc-ivac', 0], [movz, 0, 7, 0], [ret]]),
            "xfn_a64l2_2@1: forbidden privileged/system instruction in unprivileged AIR-bound MIR: dc-ivac"
        ],
        [
            "l2-neg-a64-unpriv-air-wfi-dead",
            nil,
            xav_a64_l2_air_dump("xfn_a64l2_3", [[lbl, "xfn_a64l2_3"], [movz, 0, 7, 0], [ret], [wfi]]),
            "xfn_a64l2_3@3: forbidden privileged/system instruction in unprivileged AIR-bound MIR: wfi"
        ],
        [
            "l1-neg-a64-x27-large-rt-alloc",
            nil,
            xav_a64_csp_t_dump(
                "xfn_a64l1_1",
                0,
                [
                    [lbl, "xfn_a64l1_1"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 16],
                    [movz, 0, 16, 1],
                    [bl, "rt_alloc"],
                    ['add-i', 27, 0, 8],
                    [movz, 0, 7, 0],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "xfn_a64l1_1@6: unaligned or unchecked batch bump on x27 after rt_alloc"
        ],
        [
            "a64-neg-x27-unbounded-add-r",
            nil,
            xav_a64_csp_t_dump(
                "xfn_x27_n1",
                0,
                [
                    [lbl, "xfn_x27_n1"],
                    ['add-r', 16, 27, 0],
                    ['cmp-r', 16, 26],
                    [bcond, "hi", ".Lslow"],
                    ['mov-rr', 27, 16],
                    [movz, 0, 0, 0],
                    [ret],
                    [lbl, ".Lslow"],
                    [movz, 0, 0, 0],
                    [ret]
                ]
            ),
            "xfn_x27_n1@4: corrupted heap pointer x27"
        ],
        [
            "a64-neg-x27-neg-const-add-r",
            nil,
            xav_a64_csp_t_dump(
                "xfn_x27_n2",
                0,
                [
                    [lbl, "xfn_x27_n2"],
                    [movn, 1, 7, 0],
                    ['add-r', 16, 27, 1],
                    ['cmp-r', 16, 26],
                    [bcond, "hi", ".Lslow"],
                    ['mov-rr', 27, 16],
                    [movz, 0, 0, 0],
                    [ret],
                    [lbl, ".Lslow"],
                    [movz, 0, 0, 0],
                    [ret]
                ]
            ),
            "xfn_x27_n2@5: corrupted heap pointer x27"
        ],
        [
            "a64-neg-x27-unaligned-add-i",
            nil,
            xav_a64_csp_t_dump(
                "xfn_x27_n3",
                0,
                [
                    [lbl, "xfn_x27_n3"],
                    ['add-i', 16, 27, 3],
                    ['cmp-r', 16, 26],
                    [bcond, "hi", ".Lslow"],
                    ['mov-rr', 27, 16],
                    [movz, 0, 0, 0],
                    [ret],
                    [lbl, ".Lslow"],
                    [movz, 0, 0, 0],
                    [ret]
                ]
            ),
            "xfn_x27_n3@4: corrupted heap pointer x27"
        ],
        [
            "a64-neg-x27-bounded-unaligned-add-r",
            nil,
            xav_a64_csp_t_dump(
                "xfn_x27_n4",
                0,
                [
                    [lbl, "xfn_x27_n4"],
                    [movz, 16, 8192, 1],
                    ['cmp-r', 0, 16],
                    [bcond, "hi", ".Lslow"],
                    ['add-r', 16, 27, 0],
                    ['cmp-r', 16, 26],
                    [bcond, "hi", ".Lslow"],
                    ['mov-rr', 27, 16],
                    [movz, 0, 0, 0],
                    [ret],
                    [lbl, ".Lslow"],
                    [movz, 0, 0, 0],
                    [ret]
                ]
            ),
            "xfn_x27_n4@7: corrupted heap pointer x27"
        ],
        [
            "a64-neg-x27-stale-hp-pre-across-call",
            nil,
            xav_a64_csp_t_dump(
                "xfn_x27_n6",
                0,
                [
                    [lbl, "xfn_x27_n6"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    ['stp-off', 19, 20, 31, 0],
                    ['add-i', 19, 27, 16],
                    [movz, 0, 16, 0],
                    [bl, "rt_alloc"],
                    ['cmp-r', 19, 26],
                    [bcond, "hi", ".Ls"],
                    ['mov-rr', 27, 19],
                    [lbl, ".Ls"],
                    ['ldp-off', 19, 20, 31, 0],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [movz, 0, 7, 0],
                    [ret]
                ]
            ),
            "xfn_x27_n6@10: corrupted heap pointer x27"
        ],
        [
            "a64-neg-x27-stale-dyn-hp-pre-across-call",
            nil,
            xav_a64_csp_t_dump(
                "xfn_x27_n7",
                0,
                [
                    [lbl, "xfn_x27_n7"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    ['stp-off', 19, 20, 31, 0],
                    [movz, 16, 64, 0],
                    ['cmp-r', 0, 16],
                    [bcond, "hi", ".Ls"],
                    ['and-bm', 0, 0, 61, 60],
                    ['add-r', 19, 27, 0],
                    [movz, 0, 16, 0],
                    [bl, "rt_alloc"],
                    ['cmp-r', 19, 26],
                    [bcond, "hi", ".Ls"],
                    ['mov-rr', 27, 19],
                    [lbl, ".Ls"],
                    ['ldp-off', 19, 20, 31, 0],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [movz, 0, 7, 0],
                    [ret]
                ]
            ),
            "xfn_x27_n7@14: corrupted heap pointer x27"
        ],
        [
            "a64-neg-x27-stale-hp-cand-across-call",
            nil,
            xav_a64_csp_t_dump(
                "xfn_x27_n8",
                0,
                [
                    [lbl, "xfn_x27_n8"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    ['stp-off', 19, 20, 31, 0],
                    ['add-i', 19, 27, 16],
                    ['cmp-r', 19, 26],
                    [bcond, "hi", ".Ls"],
                    [movz, 0, 16, 0],
                    [bl, "rt_alloc"],
                    ['mov-rr', 27, 19],
                    [lbl, ".Ls"],
                    ['ldp-off', 19, 20, 31, 0],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [movz, 0, 7, 0],
                    [ret]
                ]
            ),
            "xfn_x27_n8@10: corrupted heap pointer x27"
        ],
        [
            "a64-neg-x27-aligned-unbounded-add-r",
            nil,
            xav_a64_csp_t_dump(
                "xfn_x27_n5",
                0,
                [
                    [lbl, "xfn_x27_n5"],
                    ['and-bm', 0, 0, 61, 60],
                    ['add-r', 16, 27, 0],
                    ['cmp-r', 16, 26],
                    [bcond, "hi", ".Lslow"],
                    ['mov-rr', 27, 16],
                    [movz, 0, 0, 0],
                    [ret],
                    [lbl, ".Lslow"],
                    [movz, 0, 0, 0],
                    [ret]
                ]
            ),
            "xfn_x27_n5@5: corrupted heap pointer x27"
        ],
        [
            "t2-neg-a64-raw-mv-stur-tc216",
            nil,
            [
                'xa-air-a64-mir-dump-v2',
                "a64-t2",
                nil,
                [
                    'air-module',
                    "m",
                    [
                        func,
                        "f_rmv",
                        [[x, val], [y, val]],
                        '->',
                        [val, val],
                        [attrs, [conv, 'raw-mv']],
                        [block, entry, [[x, val], [y, val]], [ret, x, y]]
                    ]
                ],
                [
                    [
                        "xfn_f_rmv",
                        0,
                        16,
                        nil,
                        [[lbl, "xfn_f_rmv"], ['stur-x', 31, 28, 216], [ret]],
                        nil,
                        [
                            ev,
                            1,
                            [
                                'csp-v1',
                                0,
                                -1,
                                [imap, [fn, "f_rmv"], [0, 0, main, 1, 3]],
                                [def, ["x", [[main, -2, 0]], "x0"], ["y", [[main, -2, 0]], "x1"]],
                                [use],
                                [calls]
                            ],
                            ['air-fn', "f_rmv"],
                            [
                                'tier2-v1',
                                [sig, [params, val, val], [rets, val, val], ['raw-mv']],
                                [layout, [0, val, gpr, 0], [1, val, gpr, 1]],
                                0,
                                0,
                                ['entry-copy', 0, 0],
                                [calls]
                            ]
                        ]
                    ]
                ]
            ],
            "xfn_f_rmv@1: raw-mv function must not write TC mv-count/mv-marker/mv-roots (216..263)"
        ]
    ].

%% Pin fixtures for AArch64 x27 bump bounds/alignment/merge, raw-mv TC with call, and non-x28 TC copy stores.
% local
% -spec xav_a64_neg_x27_pin_cases() -> list().
xav_a64_neg_x27_pin_cases() ->
    (xav_a64_neg_nhr_excl_cases() ++ [
    [
        "a64-neg-x27-cmp-r-signed-gt",
        nil,
        xav_a64_csp_t_dump(
            "xfn_x27_c04",
            0,
            [
                [lbl, "xfn_x27_c04"],
                [movz, 16, 64, 0],
                ['cmp-r', 0, 16],
                [bcond, "gt", ".Ls"],
                ['and-bm', 0, 0, 61, 60],
                ['add-r', 16, 27, 0],
                ['cmp-r', 16, 26],
                [bcond, "hi", ".Ls"],
                ['mov-rr', 27, 16],
                [movz, 0, 0, 0],
                [ret],
                [lbl, ".Ls"],
                [movz, 0, 0, 0],
                [ret]
            ]
        ),
        "xfn_x27_c04@8: corrupted heap pointer x27"
    ],
    [
        "a64-neg-x27-cmp-r-1g-hi",
        nil,
        xav_a64_csp_t_dump(
            "xfn_x27_h02",
            0,
            [
                [lbl, "xfn_x27_h02"],
                [movz, 16, 16384, 1],
                ['cmp-r', 0, 16],
                [bcond, "hi", ".Ls"],
                ['and-bm', 0, 0, 61, 60],
                ['add-r', 16, 27, 0],
                ['cmp-r', 16, 26],
                [bcond, "hi", ".Ls"],
                ['mov-rr', 27, 16],
                [movz, 0, 0, 0],
                [ret],
                [lbl, ".Ls"],
                [movz, 0, 0, 0],
                [ret]
            ]
        ),
        "xfn_x27_h02@8: corrupted heap pointer x27"
    ],
    [
        "a64-neg-x27-cmp-r-flag-collision",
        nil,
        xav_a64_csp_t_dump(
            "xfn_x27_c02",
            0,
            [
                [lbl, "xfn_x27_c02"],
                [movz, 16, 4, 0],
                [movk, 16, 32768, 1],
                ['cmp-r', 0, 16],
                [bcond, "hi", ".Ls"],
                ['and-bm', 0, 0, 61, 60],
                ['add-r', 16, 27, 0],
                ['cmp-r', 16, 26],
                [bcond, "hi", ".Ls"],
                ['mov-rr', 27, 16],
                [movz, 0, 0, 0],
                [ret],
                [lbl, ".Ls"],
                [movz, 0, 0, 0],
                [ret]
            ]
        ),
        "xfn_x27_c02@9: corrupted heap pointer x27"
    ],
    [
        "a64-neg-x27-const-unaligned-add-r",
        nil,
        xav_a64_csp_t_dump(
            "xfn_x27_h04",
            0,
            [
                [lbl, "xfn_x27_h04"],
                [movz, 1, 12, 0],
                ['add-r', 16, 27, 1],
                ['cmp-r', 16, 26],
                [bcond, "hi", ".Ls"],
                ['mov-rr', 27, 16],
                [movz, 0, 0, 0],
                [ret],
                [lbl, ".Ls"],
                [movz, 0, 0, 0],
                [ret]
            ]
        ),
        "xfn_x27_h04@5: corrupted heap pointer x27"
    ],
    [
        "a64-neg-x27-chain-unaligned-step",
        nil,
        xav_a64_csp_t_dump(
            "xfn_x27_h10",
            0,
            [
                [lbl, "xfn_x27_h10"],
                ['add-i', 16, 27, 8],
                ['add-i', 17, 16, 7],
                ['cmp-r', 17, 26],
                [bcond, "hi", ".Ls"],
                ['mov-rr', 27, 17],
                [movz, 0, 0, 0],
                [ret],
                [lbl, ".Ls"],
                [movz, 0, 0, 0],
                [ret]
            ]
        ),
        "xfn_x27_h10@5: corrupted heap pointer x27"
    ],
    [
        "a64-neg-x27-aligned-plus-add-i4",
        nil,
        xav_a64_csp_t_dump(
            "xfn_x27_h12",
            0,
            [
                [lbl, "xfn_x27_h12"],
                [movz, 16, 64, 0],
                ['and-bm', 0, 0, 61, 60],
                ['add-i', 0, 0, 4],
                ['cmp-r', 0, 16],
                [bcond, "hi", ".Ls"],
                ['add-r', 16, 27, 0],
                ['cmp-r', 16, 26],
                [bcond, "hi", ".Ls"],
                ['mov-rr', 27, 16],
                [movz, 0, 0, 0],
                [ret],
                [lbl, ".Ls"],
                [movz, 0, 0, 0],
                [ret]
            ]
        ),
        "xfn_x27_h12@9: corrupted heap pointer x27"
    ],
    [
        "a64-neg-x27-ubfm-lsl2",
        nil,
        xav_a64_csp_t_dump(
            "xfn_x27_h14",
            0,
            [
                [lbl, "xfn_x27_h14"],
                [movz, 16, 64, 0],
                ['cmp-r', 0, 16],
                [bcond, "hi", ".Ls"],
                [ubfm, 0, 0, 62, 61],
                ['add-r', 16, 27, 0],
                ['cmp-r', 16, 26],
                [bcond, "hi", ".Ls"],
                ['mov-rr', 27, 16],
                [movz, 0, 0, 0],
                [ret],
                [lbl, ".Ls"],
                [movz, 0, 0, 0],
                [ret]
            ]
        ),
        "xfn_x27_h14@8: corrupted heap pointer x27"
    ],
    [
        "a64-neg-x27-movrr-unaligned",
        nil,
        xav_a64_csp_t_dump(
            "xfn_x27_h15",
            0,
            [
                [lbl, "xfn_x27_h15"],
                ['add-i', 17, 27, 8],
                ['mov-rr', 1, 0],
                [movz, 16, 64, 0],
                ['cmp-r', 1, 16],
                [bcond, "hi", ".Ls"],
                ['add-r', 16, 27, 1],
                ['cmp-r', 16, 26],
                [bcond, "hi", ".Ls"],
                ['mov-rr', 27, 16],
                [movz, 0, 0, 0],
                [ret],
                [lbl, ".Ls"],
                [movz, 0, 0, 0],
                [ret]
            ]
        ),
        "xfn_x27_h15@9: corrupted heap pointer x27"
    ],
    [
        "a64-neg-x27-andbm-lowmask",
        nil,
        xav_a64_csp_t_dump(
            "xfn_x27_h16",
            0,
            [
                [lbl, "xfn_x27_h16"],
                ['add-i', 17, 27, 8],
                ['and-bm', 0, 0, 0, 5],
                ['add-r', 16, 27, 0],
                ['cmp-r', 16, 26],
                [bcond, "hi", ".Ls"],
                ['mov-rr', 27, 16],
                [movz, 0, 0, 0],
                [ret],
                [lbl, ".Ls"],
                [movz, 0, 0, 0],
                [ret]
            ]
        ),
        "xfn_x27_h16@6: corrupted heap pointer x27"
    ],
    [
        "a64-neg-x27-aligned-then-ldrb",
        nil,
        xav_a64_csp_t_dump(
            "xfn_x27_h17",
            0,
            [
                [lbl, "xfn_x27_h17"],
                ['add-i', 17, 27, 8],
                ['and-bm', 0, 0, 61, 60],
                ['ldr-b', 0, 1, 0],
                ['add-r', 16, 27, 0],
                ['cmp-r', 16, 26],
                [bcond, "hi", ".Ls"],
                ['mov-rr', 27, 16],
                [movz, 0, 0, 0],
                [ret],
                [lbl, ".Ls"],
                [movz, 0, 0, 0],
                [ret]
            ]
        ),
        "xfn_x27_h17@7: corrupted heap pointer x27"
    ],
    [
        "a64-neg-x27-merge-nonempty-align",
        nil,
        xav_a64_csp_t_dump(
            "xfn_x27_h18",
            0,
            [
                [lbl, "xfn_x27_h18"],
                ['add-i', 17, 27, 8],
                ['and-bm', 1, 1, 61, 60],
                [movz, 16, 64, 0],
                ['cmp-r', 0, 16],
                [bcond, "hi", ".Ls"],
                [cbz, 2, ".Lj"],
                ['and-bm', 0, 0, 61, 60],
                [lbl, ".Lj"],
                ['add-r', 16, 27, 0],
                ['cmp-r', 16, 26],
                [bcond, "hi", ".Ls"],
                ['mov-rr', 27, 16],
                [movz, 0, 0, 0],
                [ret],
                [lbl, ".Ls"],
                [movz, 0, 0, 0],
                [ret]
            ]
        ),
        "xfn_x27_h18@12: corrupted heap pointer x27"
    ],
    [
        "a64-neg-x27-merge-left-delta",
        nil,
        xav_a64_csp_t_dump(
            "xfn_x27_h19",
            0,
            [
                [lbl, "xfn_x27_h19"],
                [cbz, 2, ".La"],
                ['add-i', 16, 27, 8],
                [b, ".Lj"],
                [lbl, ".La"],
                ['add-i', 17, 27, 8],
                ['sub-i', 16, 27, 64],
                [lbl, ".Lj"],
                ['cmp-r', 16, 26],
                [bcond, "hi", ".Ls"],
                ['mov-rr', 27, 16],
                [movz, 0, 0, 0],
                [ret],
                [lbl, ".Ls"],
                [movz, 0, 0, 0],
                [ret]
            ]
        ),
        "xfn_x27_h19@10: corrupted heap pointer x27"
    ],
    [
        "a64-neg-x27-merge-right-delta",
        nil,
        xav_a64_csp_t_dump(
            "xfn_x27_h19b",
            0,
            [
                [lbl, "xfn_x27_h19b"],
                [cbz, 2, ".La"],
                ['add-i', 17, 27, 8],
                ['sub-i', 16, 27, 64],
                [b, ".Lj"],
                [lbl, ".La"],
                ['add-i', 16, 27, 8],
                [lbl, ".Lj"],
                ['cmp-r', 16, 26],
                [bcond, "hi", ".Ls"],
                ['mov-rr', 27, 16],
                [movz, 0, 0, 0],
                [ret],
                [lbl, ".Ls"],
                [movz, 0, 0, 0],
                [ret]
            ]
        ),
        "xfn_x27_h19b@10: corrupted heap pointer x27"
    ],
    [
        "t2-neg-a64-raw-mv-xzr216-with-call",
        nil,
        [
            'xa-air-a64-mir-dump-v2',
            "a64-t2",
            nil,
            [
                'air-module',
                "m",
                [
                    func,
                    "f_rmv2",
                    [[x, val], [y, val]],
                    '->',
                    [val, val],
                    [attrs, [conv, 'raw-mv']],
                    [block, entry, [[x, val], [y, val]], [ret, x, y]]
                ]
            ],
            [
                [
                    "xfn_f_rmv2",
                    0,
                    16,
                    nil,
                    [
                        [lbl, "xfn_f_rmv2"],
                        ['stp-pre', 29, 30, 31, -2],
                        ['mov-rr', 29, 31],
                        ['sub-i', 31, 31, 16],
                        ['stur-x', 31, 28, 216],
                        [movz, 0, 16, 0],
                        [bl, "rt_alloc"],
                        [movz, 0, 7, 0],
                        [movz, 1, 7, 0],
                        ['add-i', 31, 31, 16],
                        ['ldp-post', 29, 30, 31, 2],
                        [ret]
                    ],
                    nil,
                    [
                        ev,
                        1,
                        [
                            'csp-v1',
                            0,
                            -1,
                            [imap, [fn, "f_rmv2"], [0, 0, main, 1, 12]],
                            [def, ["x", [[main, -2, 0]], "x0"], ["y", [[main, -2, 0]], "x1"]],
                            [use],
                            [calls, [6, [rt, alloc], 1]]
                        ],
                        ['air-fn', "f_rmv2"],
                        [
                            'tier2-v1',
                            [sig, [params, val, val], [rets, val, val], ['raw-mv']],
                            [layout, [0, val, gpr, 0], [1, val, gpr, 1]],
                            0,
                            0,
                            ['entry-copy', 0, 0],
                            [calls]
                        ]
                    ]
                ]
            ]
        ],
        "xfn_f_rmv2@4: raw-mv function must not write TC mv-count/mv-marker/mv-roots (216..263)"
    ],
    [
        "t2-neg-a64-raw-mv-tc232-copy",
        nil,
        [
            'xa-air-a64-mir-dump-v2',
            "a64-t2",
            nil,
            [
                'air-module',
                "m",
                [
                    func,
                    "f_rmv3",
                    [[x, val], [y, val]],
                    '->',
                    [val, val],
                    [attrs, [conv, 'raw-mv']],
                    [block, entry, [[x, val], [y, val]], [ret, x, y]]
                ]
            ],
            [
                [
                    "xfn_f_rmv3",
                    0,
                    16,
                    nil,
                    [[lbl, "xfn_f_rmv3"], ['add-i', 5, 28, 232], ['stur-x', 31, 5, 0], [ret]],
                    nil,
                    [
                        ev,
                        1,
                        [
                            'csp-v1',
                            0,
                            -1,
                            [imap, [fn, "f_rmv3"], [0, 0, main, 1, 4]],
                            [def, ["x", [[main, -2, 0]], "x0"], ["y", [[main, -2, 0]], "x1"]],
                            [use],
                            [calls]
                        ],
                        ['air-fn', "f_rmv3"],
                        [
                            'tier2-v1',
                            [sig, [params, val, val], [rets, val, val], ['raw-mv']],
                            [layout, [0, val, gpr, 0], [1, val, gpr, 1]],
                            0,
                            0,
                            ['entry-copy', 0, 0],
                            [calls]
                        ]
                    ]
                ]
            ]
        ],
        "xfn_f_rmv3@2: raw-mv function must not write TC mv-count/mv-marker/mv-roots through non-x28 TC copy [x28 + 232]"
    ],
    [
        "t2-neg-a64-raw-mv-tc240-strx-copy",
        nil,
        [
            'xa-air-a64-mir-dump-v2',
            "a64-t2",
            nil,
            [
                'air-module',
                "m",
                [
                    func,
                    "f_rmv4",
                    [[x, val], [y, val]],
                    '->',
                    [val, val],
                    [attrs, [conv, 'raw-mv']],
                    [block, entry, [[x, val], [y, val]], [ret, x, y]]
                ]
            ],
            [
                [
                    "xfn_f_rmv4",
                    0,
                    16,
                    nil,
                    [[lbl, "xfn_f_rmv4"], ['add-i', 5, 28, 8], ['str-x', 0, 5, 240], [ret]],
                    nil,
                    [
                        ev,
                        1,
                        [
                            'csp-v1',
                            0,
                            -1,
                            [imap, [fn, "f_rmv4"], [0, 0, main, 1, 4]],
                            [def, ["x", [[main, -2, 0]], "x0"], ["y", [[main, -2, 0]], "x1"]],
                            [use],
                            [calls]
                        ],
                        ['air-fn', "f_rmv4"],
                        [
                            'tier2-v1',
                            [sig, [params, val, val], [rets, val, val], ['raw-mv']],
                            [layout, [0, val, gpr, 0], [1, val, gpr, 1]],
                            0,
                            0,
                            ['entry-copy', 0, 0],
                            [calls]
                        ]
                    ]
                ]
            ]
        ],
        "xfn_f_rmv4@2: raw-mv function must not write TC mv-count/mv-marker/mv-roots through non-x28 TC copy [x28 + 248]"
    ]
]).

%% Build a 2-fn AIR-bound `-v2` dump where callee invokes `(call.rt (sym RT) a b)` and caller claims `sp=0` (NHR demotion).
% local
% -spec xav_a64_csp_nhr_call_dump(string(), string()) -> list().
xav_a64_csp_nhr_call_dump(Fname, RtNm) ->
    Cnm = (Fname ++ "_cal"),
    Cins = [
        [lbl, Cnm],
        ['stp-pre', 29, 30, 31, -2],
        ['mov-rr', 29, 31],
        ['sub-i', 31, 31, 16],
        ['stur-x', 31, 29, -8],
        [bl, RtNm],
        ['mov-rr', 31, 29],
        ['ldp-post', 29, 30, 31, 2],
        [ret]
    ],
    Mins = [
        [lbl, Fname],
        ['stp-pre', 29, 30, 31, -2],
        ['mov-rr', 29, 31],
        ['sub-i', 31, 31, 16],
        ['stur-x', 31, 29, -8],
        [bl, Cnm],
        ['mov-rr', 31, 29],
        ['ldp-post', 29, 30, 31, 2],
        [ret]
    ],
    [
        'xa-air-a64-mir-dump-v2',
        "a64-nhr",
        nil,
        [
            'air-module',
            m,
            [
                func,
                al_sym(Cnm),
                [[a, val], [b, val]],
                '->',
                [val],
                [attrs],
                [
                    block,
                    entry,
                    [[a, val], [b, val]],
                    ['=', [r, val], ['call.rt', [sym, al_sym(RtNm)], a, b]],
                    [ret, r]
                ]
            ],
            [
                func,
                al_sym(Fname),
                [[a, val], [b, val]],
                '->',
                [val],
                [attrs],
                [block, entry, [[a, val], [b, val]], ['=', [r, val], [call, [sym, al_sym(Cnm)], a, b]], [ret, r]]
            ]
        ],
        [
            [
                Cnm,
                0,
                48,
                nil,
                Cins,
                nil,
                [
                    ev,
                    1,
                    [
                        'csp-v1',
                        0,
                        -1,
                        [imap, [fn, Cnm], [0, 0, main, 5, 6], [0, 1, main, 6, 9]],
                        [def, ["a", [[main, -2, 0]], "x0"], ["b", [[main, -2, 0]], "x1"], ["r", [[main, 5, 0]], "x0"]],
                        [use],
                        [calls, [5, [air, 0, 0, main], 0]]
                    ],
                    ['air-fn', Cnm],
                    [
                        'tier2-v1',
                        [sig, [params, val, val], [rets, val], legacy],
                        [layout, [0, val, gpr, 0], [1, val, gpr, 1]],
                        0,
                        0,
                        ['entry-copy', 0, 0],
                        [calls]
                    ]
                ]
            ],
            [
                Fname,
                0,
                48,
                nil,
                Mins,
                nil,
                [
                    ev,
                    1,
                    [
                        'csp-v1',
                        0,
                        -1,
                        [imap, [fn, Fname], [0, 0, main, 5, 6], [0, 1, main, 6, 9]],
                        [def, ["a", [[main, -2, 0]], "x0"], ["b", [[main, -2, 0]], "x1"], ["r", [[main, 5, 0]], "x0"]],
                        [use],
                        [calls, [5, [air, 0, 0, main], 0]]
                    ],
                    ['air-fn', Fname],
                    [
                        'tier2-v1',
                        [sig, [params, val, val], [rets, val], legacy],
                        [layout, [0, val, gpr, 0], [1, val, gpr, 1]],
                        0,
                        0,
                        ['entry-copy', 0, 0],
                        [calls]
                    ]
                ]
            ]
        ]
    ].

%% Negative AArch64 NHR exclusion fixtures (`rt_w1d_has_nan_mmap`-reaching helpers reading `x27`) and `rt_b_bytes_byte` non-fixnum.
% local
% -spec xav_a64_neg_nhr_excl_cases() -> list().
xav_a64_neg_nhr_excl_cases() ->
    SpMsg = "recorded safepoint bit 0 differs from the recomputed 1",
    [
        ["a64-csp-neg-nhr-rt-b-equal", nil, xav_a64_csp_nhr_call_dump("xfn_nhr_n1", "rt_b_equal"), SpMsg],
        [
            "a64-csp-neg-nhr-rt-equal-bool",
            nil,
            xav_a64_csp_nhr_call_dump("xfn_nhr_n2", "rt_equal_bool"),
            SpMsg
        ],
        [
            "a64-csp-neg-nhr-rt-b-map-get",
            nil,
            xav_a64_csp_nhr_call_dump("xfn_nhr_n3", "rt_b_map_get"),
            SpMsg
        ],
        [
            "a64-csp-neg-nhr-rt-b-map-has",
            nil,
            xav_a64_csp_nhr_call_dump("xfn_nhr_n4", "rt_b_map_has"),
            SpMsg
        ],
        [
            "a64-csp-neg-nhr-rt-b-map-get-raw",
            nil,
            xav_a64_csp_nhr_call_dump("xfn_nhr_n5", "rt_b_map_get_raw"),
            SpMsg
        ],
        [
            "a64-csp-neg-nhr-rt-b-map-has-raw",
            nil,
            xav_a64_csp_nhr_call_dump("xfn_nhr_n6", "rt_b_map_has_raw"),
            SpMsg
        ],
        [
            "a64-csp-neg-nhr-rt-b-map-get-sym-raw",
            nil,
            xav_a64_csp_nhr_call_dump("xfn_nhr_n7", "rt_b_map_get_sym_raw"),
            SpMsg
        ],
        [
            "a64-csp-neg-nhr-rt-b-map-has-sym-raw",
            nil,
            xav_a64_csp_nhr_call_dump("xfn_nhr_n8", "rt_b_map_has_sym_raw"),
            SpMsg
        ],
        [
            "a64-r14-neg-bytes-byte-not-fixnum",
            nil,
            xav_a64_csp_t_dump(
                "xfn_bbyte_n1",
                2,
                [
                    [lbl, "xfn_bbyte_n1"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    [movz, 0, 400, 0],
                    [bl, "rt_b_bytes_byte"],
                    ['add-i', 0, 0, 8],
                    ['stur-x', 0, 29, -24],
                    [movz, 0, 7, 0],
                    [movz, 1, 7, 0],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw/uninit value live in GC-root slot [x29-24] at call rt_b_cons"
        ]
    ].

%% Helper building a `-v1` AArch64 MIR dump with explicit `ngc` so `xav-a64-gc-r14-verify-mod` is exercised directly.
% local
% -spec xav_a64_r14_v1(string(), integer(), list()) -> list().
xav_a64_r14_v1(Fname, Ngc, Insts) ->
    ['xa-air-a64-mir-dump', "a64-test", nil, nil, [[Fname, Ngc, 64, true, Insts]]].

%% P9-2 AArch64 GC-root value-kind R1-R4 negative fault-injection fixtures (13 cases covering R1, R2, R3, R4).
% local
% -spec xav_a64_neg_gc_r14_cases() -> list().
xav_a64_neg_gc_r14_cases() ->
    [
        [
            "a64-r14-neg-r1-uninit-slot",
            nil,
            xav_a64_csp_t_dump(
                "xfn_r14n1",
                2,
                [
                    [lbl, "xfn_r14n1"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        [
            "a64-r14-neg-r1-raw-alu-slot",
            nil,
            xav_a64_csp_t_dump(
                "xfn_r14n2",
                2,
                [
                    [lbl, "xfn_r14n2"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    ['add-i', 1, 0, 1],
                    ['stur-x', 1, 29, -24],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        [
            "a64-r14-neg-r1-raw-x19",
            nil,
            xav_a64_csp_t_dump(
                "xfn_r14n3",
                2,
                [
                    [lbl, "xfn_r14n3"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    [sbfm, 19, 0, 3, 63],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        [
            "a64-r14-neg-r1-fmov-x20",
            nil,
            xav_a64_csp_t_dump(
                "xfn_r14n4",
                2,
                [
                    [lbl, "xfn_r14n4"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 20, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['fmov-xd', 20, 0],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 20, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw unboxed value in callee-saved GC root reg x20"
        ],
        [
            "a64-r14-neg-r1-raw-stack-smuggle",
            nil,
            xav_a64_csp_t_dump(
                "xfn_r14n5",
                2,
                [
                    [lbl, "xfn_r14n5"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 48],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['add-i', 1, 0, 1],
                    ['stur-x', 1, 29, -32],
                    ['ldur-x', 2, 29, -32],
                    ['stur-x', 2, 29, -24],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        [
            "a64-r14-neg-r3-post-call-scratch",
            nil,
            xav_a64_csp_t_dump(
                "xfn_r14n6",
                2,
                [
                    [lbl, "xfn_r14n6"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    [bl, "rt_b_cons"],
                    ['stur-x', 1, 29, -24],
                    [movz, 1, 7, 0],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        [
            "a64-r14-neg-r2-fp-in-gc-slot",
            nil,
            xav_a64_r14_v1(
                "xfn_r14n7",
                2,
                [
                    [lbl, "xfn_r14n7"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['str-d', 0, 31, 8],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R2 violation: unboxed float/narrow write"
        ],
        [
            "a64-r14-neg-r2-simd-in-gc-slot",
            nil,
            xav_a64_r14_v1(
                "xfn_r14n8",
                3,
                [
                    [lbl, "xfn_r14n8"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 48],
                    [movz, 16, 3, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stp-off', 16, 16, 29, -4],
                    ['str-q', 0, 31, 16],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R2 violation: unboxed SIMD write"
        ],
        [
            "a64-r14-neg-r2-narrow-in-gc-slot",
            nil,
            xav_a64_r14_v1(
                "xfn_r14n9",
                2,
                [
                    [lbl, "xfn_r14n9"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['str-w', 0, 31, 8],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R2 violation: unboxed float/narrow write"
        ],
        [
            "a64-r14-neg-r3-corrupt-hdr",
            nil,
            xav_a64_r14_v1(
                "xfn_r14n10",
                2,
                [
                    [lbl, "xfn_r14n10"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['str-x', 0, 31, 24],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R3/R4 violation: non-constant or invalid GC frame header"
        ],
        [
            "a64-r14-neg-r4-missing-hdr",
            nil,
            xav_a64_r14_v1(
                "xfn_r14n11",
                2,
                [
                    [lbl, "xfn_r14n11"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [bl, "rt_b_cons"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R4 violation: GC-capable call rt_b_cons without counted frame header"
        ],
        [
            "a64-r14-neg-r4-hdr-too-small",
            nil,
            xav_a64_r14_v1(
                "xfn_r14n12",
                3,
                [
                    [lbl, "xfn_r14n12"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 48],
                    [movz, 16, 1, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R4 violation: GC frame header count N=1 < required 3"
        ],
        [
            "a64-r14-neg-r4-csroot-in-raw",
            nil,
            xav_a64_r14_v1(
                "xfn_r14n13",
                2,
                [
                    [lbl, "xfn_r14n13"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 48],
                    [movz, 16, 2, 0],
                    ['stur-x', 16, 29, -8],
                    [movz, 16, 7, 0],
                    ['stp-off', 16, 16, 29, -3],
                    ['stur-x', 19, 29, -32],
                    ['mov-rr', 19, 0],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -32],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R4 violation: modified callee-saved GC root reg x19 not saved in counted GC slot"
        ],
        [
            "a64-r14-neg-r1-unguarded-param-add",
            nil,
            xav_a64_r14_v1(
                "xfn_r14n14",
                2,
                [
                    [lbl, "xfn_r14n14"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['add-r', 1, 0, 0],
                    ['stur-x', 1, 29, -24],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        [
            "a64-r14-neg-r1-unrelated-cbz-tst",
            nil,
            xav_a64_r14_v1(
                "xfn_r14n15",
                2,
                [
                    [lbl, "xfn_r14n15"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    [movz, 8, 1, 0],
                    [movz, 1, 0, 0],
                    ['tst-bm', 8, 0, 2],
                    [cbz, 1, ".Ltaken"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret],
                    [lbl, ".Ltaken"],
                    ['stur-x', 8, 29, -24],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        [
            "a64-r14-neg-r2-unaligned-stur-gc",
            nil,
            xav_a64_r14_v1(
                "xfn_r14n16",
                3,
                [
                    [lbl, "xfn_r14n16"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 48],
                    [movz, 16, 3, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stp-off', 16, 16, 29, -4],
                    [movz, 8, 1, 0],
                    ['stur-x', 8, 29, -31],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R2/R3 violation: unaligned store (stur-x) overlaps GC-root or header slots"
        ],
        [
            "a64-r14-neg-r4-uncounted-csroot",
            nil,
            xav_a64_r14_v1(
                "xfn_r14n17",
                0,
                [
                    [lbl, "xfn_r14n17"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    ['stur-x', 19, 29, -16],
                    ['mov-rr', 19, 0],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R4 violation: modified callee-saved GC root reg x19 not saved in counted GC slot"
        ],
        [
            "a64-r14-neg-r2-movrr-fp-alias",
            nil,
            xav_a64_r14_v1(
                "xfn_r14n18",
                2,
                [
                    [lbl, "xfn_r14n18"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['mov-rr', 8, 29],
                    ['stur-d', 0, 8, -24],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R2 violation: unboxed float/narrow write"
        ]
    ].

%% Extra P9-2 R1-R4 negative fixtures pinning strict pfix closure on ubfm/lslv/madd/and-r-lsl & killed mod-8 aliases.
% local
% -spec xav_a64_neg_gc_r14_cases_b() -> list().
xav_a64_neg_gc_r14_cases_b() ->
    [
        [
            "a64-r14-neg-r1-copied-fp-alias-kill",
            nil,
            xav_a64_csp_t_dump(
                "xfn_r14n5b",
                2,
                [
                    [lbl, "xfn_r14n5b"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    ['stur-x', 0, 29, -24],
                    ['ldur-x', 10, 29, -24],
                    ['mov-rr', 11, 29],
                    [movz, 12, 7, 0],
                    ['stur-x', 12, 11, -24],
                    ['tst-bm', 10, 0, 2],
                    [bcond, "ne", 1],
                    ['ldur-x', 13, 29, -24],
                    [ubfm, 13, 13, 63, 62],
                    ['stur-x', 13, 29, -24],
                    [bl, "rt_b_cons"],
                    [lbl, 1],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        [
            "a64-r14-neg-r1-cmprlsl-clobbers-tst",
            nil,
            xav_a64_csp_t_dump(
                "xfn_r14n5c",
                2,
                [
                    [lbl, "xfn_r14n5c"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['ldur-x', 10, 29, -24],
                    ['tst-bm', 10, 0, 2],
                    [movz, 11, 0, 0],
                    ['cmp-r-lsl', 11, 11, 1],
                    [bcond, "ne", 1],
                    ['ldur-x', 13, 29, -24],
                    [ubfm, 13, 13, 63, 62],
                    ['stur-x', 13, 29, -24],
                    [bl, "rt_b_cons"],
                    [lbl, 1],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        [
            "a64-r14-neg-r1-ubfm-lsl1-raw",
            nil,
            xav_a64_r14_v1(
                "xfn_r14n17",
                2,
                [
                    [lbl, "xfn_r14n17"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    [movz, 8, 1, 0],
                    [ubfm, 8, 8, 63, 62],
                    ['stur-x', 8, 29, -24],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        [
            "a64-r14-neg-r1-lslv-raw",
            nil,
            xav_a64_r14_v1(
                "xfn_r14n18",
                2,
                [
                    [lbl, "xfn_r14n18"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    [movz, 8, 1, 0],
                    [movz, 1, 3, 0],
                    [lslv, 8, 8, 1],
                    ['stur-x', 8, 29, -24],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        [
            "a64-r14-neg-r1-madd-raw-acc",
            nil,
            xav_a64_r14_v1(
                "xfn_r14n19",
                2,
                [
                    [lbl, "xfn_r14n19"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    [movz, 1, 8, 0],
                    [movz, 2, 3, 0],
                    [movz, 8, 1, 0],
                    [madd, 8, 1, 2, 8],
                    ['stur-x', 8, 29, -24],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        [
            "a64-r14-neg-r1-and-r-lsl-raw",
            nil,
            xav_a64_r14_v1(
                "xfn_r14n20",
                2,
                [
                    [lbl, "xfn_r14n20"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    [movz, 8, 5, 0],
                    [movz, 1, 1, 0],
                    ['and-r-lsl', 8, 8, 1, 2],
                    ['stur-x', 8, 29, -24],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        [
            "a64-r14-neg-r1-mod8-alias-killed",
            nil,
            xav_a64_r14_v1(
                "xfn_r14n21",
                2,
                [
                    [lbl, "xfn_r14n21"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['add-i', 3, 0, 32],
                    [movz, 0, 0, 0],
                    ['tst-bm', 0, 0, 2],
                    [bcond, "ne", ".Ltrap"],
                    ['stur-x', 3, 29, -24],
                    [bl, "rt_b_cons"],
                    [lbl, ".Ltrap"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        [
            "a64-csp-neg-lit-i64-drop-reload",
            nil,
            xav_a64_csp_lit_i64_dump("xfn_liti64_bad", 40, nil),
            "differs from the machine saves"
        ],
        [
            "a64-r14-neg-air-phi-nonfix",
            nil,
            xav_a64_r14_phi_dump("xfn_phin1", nonfix),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        [
            "a64-r14-neg-air-phi-handler",
            nil,
            xav_a64_r14_phi_dump("xfn_phin2", handler),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        [
            "a64-r14-neg-air-entry-backedge",
            nil,
            xav_a64_r14_phi_dump("xfn_phin3", entry),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        [
            "a64-r14-neg-air-switch-nonfix",
            nil,
            xav_a64_r14_phi_dump("xfn_phin4", switch),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        [
            "a64-r14-neg-r1-ubfiz-shift2-raw",
            nil,
            xav_a64_r14_v1(
                "xfn_r525n1",
                2,
                [
                    [lbl, "xfn_r525n1"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    [movz, 8, 1, 0],
                    [ubfm, 8, 8, 62, 0],
                    ['stur-x', 8, 29, -24],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        [
            "a64-r14-neg-r1-ubfx-61-61-raw",
            nil,
            xav_a64_r14_v1(
                "xfn_r525n2",
                2,
                [
                    [lbl, "xfn_r525n2"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    [movz, 8, 1, 0],
                    [ubfm, 8, 8, 61, 61],
                    ['stur-x', 8, 29, -24],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        [
            "a64-r14-neg-r1-sbfm-clobbers-tag",
            nil,
            xav_a64_r14_v1(
                "xfn_r525n3",
                2,
                [
                    [lbl, "xfn_r525n3"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['and-bm', 10, 2, 0, 2],
                    [sbfm, 10, 3, 3, 63],
                    [cbnz, 10, ".Lskip"],
                    ['add-i', 19, 2, 8],
                    [bl, "rt_b_cons"],
                    [lbl, ".Lskip"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        [
            "a64-r14-neg-r1-csel-unverified-mv",
            nil,
            xav_a64_r14_v1(
                "xfn_r525n4",
                2,
                [
                    [lbl, "xfn_r525n4"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    [movz, 5, 8, 0],
                    [movz, 16, 7, 0],
                    [csel, 5, 5, 16, "gt"],
                    ['add-i', 19, 5, 8],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        [
            "a64-r14-neg-r1-ccmp-wrong-nzcv",
            nil,
            xav_a64_r14_v1(
                "xfn_r581n1",
                2,
                [
                    [lbl, "xfn_r581n1"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['mov-rr', 19, 0],
                    ['tst-bm', 19, 0, 2],
                    ['ccmp-i', 19, 0, 0, "eq"],
                    [bcond, "le", ".Lskip"],
                    ['add-i', 19, 19, 8],
                    [bl, "rt_b_cons"],
                    [lbl, ".Lskip"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        [
            "a64-r14-neg-r1-ccmp-wrong-cond",
            nil,
            xav_a64_r14_v1(
                "xfn_r581n2",
                2,
                [
                    [lbl, "xfn_r581n2"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['mov-rr', 19, 0],
                    ['tst-bm', 19, 0, 2],
                    ['ccmp-i', 19, 0, 4, "ne"],
                    [bcond, "le", ".Lskip"],
                    ['add-i', 19, 19, 8],
                    [bl, "rt_b_cons"],
                    [lbl, ".Lskip"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        [
            "a64-r14-neg-r1-x30-lr-fixnum-guard",
            nil,
            xav_a64_r14_v1(
                "xfn_r581n3",
                2,
                [
                    [lbl, "xfn_r581n3"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['tst-bm', 30, 0, 2],
                    [bcond, "ne", ".Lskip"],
                    ['add-i', 19, 30, 8],
                    [bl, "rt_b_cons"],
                    [lbl, ".Lskip"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ]
    ].

%% Negative R1-R4 GC-root fixtures for `csinc`/`csinv`: reject invalid-tag constants (8+1=9, ~8=-9), non-constant r2,
%% and treating a `nil|1` `csinc` result as a fixnum (`pfix`).
% local
% -spec xav_a64_neg_gc_csop_cases() -> list().
xav_a64_neg_gc_csop_cases() ->
    [
        [
            "a64-r14-neg-r1-csinc-bad-tag",
            nil,
            xav_a64_r14_v1(
                "xfn_csopn1",
                2,
                [
                    [lbl, "xfn_csopn1"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    [movz, 5, 8, 0],
                    [csinc, 19, 5, 5, "eq"],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        [
            "a64-r14-neg-r1-csinv-bad-tag",
            nil,
            xav_a64_r14_v1(
                "xfn_csopn2",
                2,
                [
                    [lbl, "xfn_csopn2"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    [movz, 5, 8, 0],
                    [csinv, 19, 5, 5, "eq"],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        [
            "a64-r14-neg-r1-csinc-nonconst",
            nil,
            xav_a64_r14_v1(
                "xfn_csopn3",
                2,
                [
                    [lbl, "xfn_csopn3"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    [csinc, 19, 0, 0, "eq"],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        [
            "a64-r14-neg-r1-csinc-nil-not-pfix",
            nil,
            xav_a64_r14_v1(
                "xfn_csopn4",
                2,
                [
                    [lbl, "xfn_csopn4"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    [movz, 5, 7, 0],
                    [csinc, 5, 5, 5, "eq"],
                    ['add-i', 19, 5, 8],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ]
    ].

%% R672 negative soundness pins for stack-alias kill, wrong `csel` cc after `tst-bm`, and non-tag0 `orr-bm` in GC slot.
% local
% -spec xav_a64_neg_r672_cases() -> list().
xav_a64_neg_r672_cases() ->
    [
        [
            "a64-r672-neg-stk-store-kills-slot-alias",
            nil,
            xav_a64_r14_v1(
                "xfn_r672n1",
                2,
                [
                    [lbl, "xfn_r672n1"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['stur-x', 0, 29, -24],
                    ['ldur-x', 1, 29, -24],
                    [movz, 5, 5, 0],
                    ['stur-x', 5, 29, -24],
                    ['tst-bm', 1, 0, 2],
                    [bcond, "ne", ".Lskip"],
                    [bl, "rt_b_cons"],
                    [lbl, ".Lskip"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        [
            "a64-r672-neg-csel-wrong-cc-raw",
            nil,
            xav_a64_r14_v1(
                "xfn_r672n2",
                2,
                [
                    [lbl, "xfn_r672n2"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['tst-bm', 0, 0, 2],
                    [movz, 2, 0, 0],
                    [csel, 0, 0, 2, "ne"],
                    ['add-i', 19, 0, 8],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        [
            "a64-r672-neg-orrbm-tag7-gcslot",
            nil,
            xav_a64_csp_t_dump(
                "xfn_r672n3",
                2,
                [
                    [lbl, "xfn_r672n3"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['orr-bm', 16, 31, 0, 51],
                    ['stur-x', 16, 29, -24],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "stur-x stores the raw constant 4503599627370495 into a GC slot"
        ],
        [
            "a64-r14-neg-andbm-src-clobber",
            nil,
            xav_a64_r14_v1(
                "xfn_intp_n1",
                2,
                [
                    [lbl, "xfn_intp_n1"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['and-bm', 10, 0, 0, 2],
                    ['mov-rr', 0, 1],
                    [cbnz, 10, ".Lskip"],
                    ['add-i', 19, 0, 8],
                    [bl, "rt_b_cons"],
                    [lbl, ".Lskip"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        [
            "a64-r14-neg-cmpi-nonfixconst",
            nil,
            xav_a64_r14_v1(
                "xfn_fxc_n1",
                2,
                [
                    [lbl, "xfn_fxc_n1"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['cmp-i', 0, 7],
                    [bcond, "ne", ".Lskip"],
                    ['add-i', 19, 0, 8],
                    [bl, "rt_b_cons"],
                    [lbl, ".Lskip"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        [
            "a64-r14-neg-cmpi-fixconst-wrong-pol",
            nil,
            xav_a64_r14_v1(
                "xfn_fxc_n2",
                2,
                [
                    [lbl, "xfn_fxc_n2"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['cmp-i', 0, 64],
                    [bcond, "eq", ".Lskip"],
                    ['add-i', 19, 0, 8],
                    [bl, "rt_b_cons"],
                    [lbl, ".Lskip"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ]
    ].

%% Negative AArch64 GC-root & indirect-call fixtures for `orr-bm0`, fixnum-guarded `csel`, and static-closure `adr-lbl-add`.
% local
% -spec xav_a64_neg_gc_bm0_csel_cases() -> list().
xav_a64_neg_gc_bm0_csel_cases() ->
    [
        [
            "a64-r14-neg-r1-orrbm0-bad-tag",
            nil,
            xav_a64_r14_v1(
                "xfn_bm0n1",
                2,
                [
                    [lbl, "xfn_bm0n1"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['orr-bm0', 19, 31, 0, 0],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        [
            "a64-r14-neg-r1-csel-wrong-cc",
            nil,
            xav_a64_r14_v1(
                "xfn_csfxn1",
                2,
                [
                    [lbl, "xfn_csfxn1"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['tst-bm', 0, 0, 2],
                    [csel, 1, 31, 0, "eq"],
                    ['add-i', 19, 1, 8],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        [
            "a64-r14-neg-r1-csel-untested-reg",
            nil,
            xav_a64_r14_v1(
                "xfn_csfxn2",
                2,
                [
                    [lbl, "xfn_csfxn2"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['tst-bm', 0, 0, 2],
                    [csel, 1, 31, 2, "ne"],
                    ['add-i', 19, 1, 8],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        [
            "a64-neg-adr-lbl-add-nonclo-blr",
            nil,
            xav_a64_r14_v1(
                "xfn_adrcn1",
                0,
                [[lbl, "xfn_adrcn1"], ['adr-lbl-add', 9, "xstr_1", 4], ['ldur-x', 16, 9, 4], [blr, 16], [ret]]
            ),
            "unvalidated indirect call blr x16"
        ],
        [
            "a64-neg-adr-lbl-add-wrong-tag-blr",
            nil,
            xav_a64_r14_v1(
                "xfn_adrcn2",
                0,
                [[lbl, "xfn_adrcn2"], ['adr-lbl-add', 9, "xclo_lam_1", 2], ['ldur-x', 16, 9, 4], [blr, 16], [ret]]
            ),
            "unvalidated indirect call blr x16"
        ]
    ].

%% R703 hostile negative soundness pins for N=0 bitmask masks, SP-adj tag-test clobber, store-skipping clobber,
%% quote-fixvec bounds/offset/cc/clobber attacks, and non-fixnum `raw-mv` lane across safepoint.
% local
% -spec xav_a64_neg_r703_cases() -> list().
xav_a64_neg_r703_cases() ->
    [
        [
            "a64-r703-neg-orrbm0-tag4-gcslot",
            nil,
            xav_a64_r14_v1(
                "xfn_r703n1",
                2,
                [
                    [lbl, "xfn_r703n1"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['orr-bm0', 16, 31, 30, 0],
                    ['stur-x', 16, 29, -24],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        [
            "a64-r703-neg-orrbm0-es4-s1-gcslot",
            nil,
            xav_a64_r14_v1(
                "xfn_r703n2",
                2,
                [
                    [lbl, "xfn_r703n2"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['orr-bm0', 16, 31, 1, 57],
                    ['stur-x', 16, 29, -24],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        [
            "a64-r703-neg-orrbm0-es2-gcslot",
            nil,
            xav_a64_r14_v1(
                "xfn_r703n3",
                2,
                [
                    [lbl, "xfn_r703n3"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['orr-bm0', 16, 31, 1, 60],
                    ['stur-x', 16, 29, -24],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        [
            "a64-r703-neg-orrbm0-nonfix-src",
            nil,
            xav_a64_r14_v1(
                "xfn_r703n4",
                2,
                [
                    [lbl, "xfn_r703n4"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['orr-bm0', 16, 0, 29, 0],
                    ['stur-x', 16, 29, -24],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        [
            "a64-r703-neg-sp-adj-clob-src",
            nil,
            xav_a64_r14_v1(
                "xfn_r703n5",
                2,
                [
                    [lbl, "xfn_r703n5"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['and-bm', 12, 0, 0, 2],
                    ['sub-i', 31, 31, 16],
                    [movz, 0, 5, 0],
                    ['add-i', 31, 31, 16],
                    [cbnz, 12, ".Lskip"],
                    ['add-i', 19, 0, 8],
                    [bl, "rt_b_cons"],
                    [lbl, ".Lskip"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        [
            "a64-r703-neg-orr-movz-tstbm-mul",
            nil,
            xav_a64_csp_t_dump(
                "xfn_r703n6",
                2,
                [
                    [lbl, "xfn_r703n6"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['orr-r', 16, 0, 1],
                    [movz, 1, 5, 0],
                    ['tst-bm', 16, 0, 2],
                    [bcond, "ne", ".Lskip"],
                    [mul, 16, 0, 1],
                    ['stur-x', 16, 29, -24],
                    [bl, "rt_b_cons"],
                    [lbl, ".Lskip"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw/uninit value live in GC-root slot"
        ],
        [
            "a64-r703-neg-fxv-unchecked-add",
            nil,
            xav_a64_r703_fxv_dump(
                "xfn_r703n7",
                [
                    [movn, 16, 7, 0],
                    ['add-r', 16, 0, 16],
                    ['ldur-x', 0, 16, 11],
                    ['add-i', 19, 0, 8],
                    [bl, "rt_b_cons"]
                ]
            ),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        [
            "a64-r703-neg-fxv-wrong-cc",
            nil,
            xav_a64_r703_fxv_dump(
                "xfn_r703n8",
                [
                    ['ldur-x', 2, 0, 3],
                    [movn, 16, 7, 0],
                    ['cmp-r-lsl', 16, 2, 3],
                    [bcond, "cc", ".Lskip"],
                    ['add-r', 16, 0, 16],
                    ['ldur-x', 0, 16, 11],
                    ['add-i', 19, 0, 8],
                    [bl, "rt_b_cons"]
                ]
            ),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        [
            "a64-r703-neg-fxv-wrong-off19",
            nil,
            xav_a64_r703_fxv_dump(
                "xfn_r703n9",
                [
                    ['ldur-x', 2, 0, 3],
                    [movz, 16, 0, 0],
                    ['cmp-r-lsl', 16, 2, 3],
                    [bcond, "cs", ".Lskip"],
                    ['add-r', 16, 0, 16],
                    ['ldur-x', 0, 16, 19],
                    ['add-i', 19, 0, 8],
                    [bl, "rt_b_cons"]
                ]
            ),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        [
            "a64-r703-neg-fxv-movrr-kills-rv",
            nil,
            xav_a64_r703_fxv_dump(
                "xfn_r703n10",
                [
                    ['ldur-x', 2, 0, 3],
                    ['mov-rr', 0, 2],
                    [movz, 16, 0, 0],
                    ['cmp-r-lsl', 16, 0, 3],
                    [bcond, "cs", ".Lskip"],
                    ['add-r', 16, 0, 16],
                    ['ldur-x', 0, 16, 11],
                    ['add-i', 19, 0, 8],
                    [bl, "rt_b_cons"]
                ]
            ),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        [
            "a64-r703-neg-rawmv-nonfix-x23",
            nil,
            xav_a64_r703_rawmv_dump("xfn_r703n11", true),
            "x23 read after a safepoint left it stale"
        ],
        [
            "a64-csp-neg-r5ub-nonfix-stale",
            nil,
            xav_a64_csp_r5ub_dump("xfn_r5ub_n1", nil, 8, nil),
            "x24 read after a safepoint left it stale"
        ],
        [
            "a64-csp-neg-r5ub-step1-gcslot",
            nil,
            xav_a64_csp_r5ub_dump("xfn_r5ub_n2", true, 1, true),
            "stores a word of unproven type"
        ],
        [
            "a64-csp-neg-c0-gcok-tag0-param",
            nil,
            xav_a64_csp_c0_gcok_dump("xfn_r5ub_n3"),
            "val tp live across a cold safepoint is in no root register or GC slot"
        ],
        [
            "a64-csp-neg-andbm-gap-src-clob",
            nil,
            xav_a64_csp_andbm_gap_dump("xfn_abgap_n1", true),
            "x17 read after a safepoint left it stale"
        ]
    ].

%% Build an A-CSP dump testing slot-scoped constant edge-rename: `x1` holds raw `i64` `l_1` refined to `(k . 7)` while
%% `x5` carries `h.const 7` for `val` param `mr`; when `bad-p`, `x5` omits `7` and only `x1` holds `7`.
% local
% -spec xav_a64_csp_r1074_const_ren_dump(string(), boolean()) -> list().
xav_a64_csp_r1074_const_ren_dump(Fname, BadP) ->
    [
        'xa-air-a64-mir-dump-v2',
        "a64-r1074-cren",
        nil,
        [
            'air-module',
            m,
            [
                func,
                al_sym(Fname),
                [[a, val], [x, i64]],
                '->',
                [val],
                [attrs],
                [block, entry, [[a, val], [x, i64]], ['=', [c, b1], ['l.eq', x, [i, 7]]], [br, c, b1, b2]],
                [block, b1, nil, ['=', [k, val], ['h.const', [i, 7]]], [jump, j1, k]],
                [block, b2, nil, [jump, j1, a]],
                [
                    block,
                    j1,
                    [[mr, val]],
                    [attrs, cold],
                    ['=', [r, val], ['call.rt', [sym, rt_b_cons], a, a]],
                    ['=', [sh, i64], ['l.shl', x, [i, 3]]],
                    ['=', [fv, val], ['l.fix.word', sh], [attr, tag0, true]],
                    [ret, fv]
                ]
            ]
        ],
        [
            [
                Fname,
                2,
                48,
                true,
                [
                    [lbl, Fname],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 48],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['cmp-i', 1, 7],
                    [bcond, "eq", ".Lb1"],
                    ['mov-rr', 5, 0],
                    [b, ".Lj1"],
                    [lbl, ".Lb1"],
                    case al_truthy(BadP) of
                        true -> [movz, 5, 0, 0];
                        false -> [movz, 5, 7, 0]
                    end,
                    [lbl, ".Lj1"],
                    ['stur-x', 1, 29, -32],
                    ['stur-x', 5, 29, -24],
                    ['mov-rr', 1, 0],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 1, 29, -32],
                    ['ldur-x', 5, 29, -24],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    [ubfm, 0, 1, 61, 60],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ],
                nil,
                [
                    ev,
                    1,
                    [
                        'csp-v1',
                        2,
                        7,
                        [
                            imap,
                            [fn, Fname],
                            [0, 0, main, 8, 8],
                            [0, 1, main, 8, 10],
                            [2, 0, main, 10, 12],
                            [1, 0, main, 12, 14],
                            [1, 1, main, 14, 14],
                            [3, 0, main, 14, 23],
                            [3, 1, main, 23, 24],
                            [3, 2, main, 24, 24],
                            [3, 3, main, 24, 28]
                        ],
                        [
                            def,
                            ["a", [[main, -2, 0]], "x0"],
                            ["x", [[main, -2, 0]], "x1"],
                            ["mr", [[main, -2, 0]], "x5"],
                            ["k", [[main, 13, 0]], "x5"],
                            ["r", [[main, 18, 0]], "x0"],
                            ["sh", [[main, 23, 0]], "x0"],
                            ["fv", [[main, -1, 0]], "=sh"]
                        ],
                        [use],
                        [calls, [18, [air, 3, 0, main], 1]],
                        [site, 18, [plan, ["x1", raw, -32], ["x5", val, -24]]]
                    ],
                    ['air-fn', Fname],
                    [
                        'tier2-v1',
                        [sig, [params, val, i64], [rets, val], legacy],
                        [layout, [0, val, gpr, 0], [1, i64, gpr, 1]],
                        0,
                        0,
                        ['entry-copy', 0, 0],
                        [calls]
                    ]
                ]
            ]
        ]
    ].

%% Build an A-CSP dump testing empty-range `tj`-clamped watch: `bl rt_b_cons` followed by fused `cbnz 0 ".Lret"` inside
%% block 1's call range before merge label `.Lm` (also reached from block 0 skipping the call); `clob-p` clobbers `x0`.
% local
% -spec xav_a64_csp_r1074_tj_clamp_dump(string(), boolean()) -> list().
xav_a64_csp_r1074_tj_clamp_dump(Fname, ClobP) ->
    Body = case al_truthy(ClobP) of
        true ->
            [
                [lbl, Fname],
                ['stp-pre', 29, 30, 31, -2],
                ['mov-rr', 29, 31],
                ['sub-i', 31, 31, 32],
                [movz, 16, 2, 0],
                ['stp-off', 19, 16, 29, -2],
                [movz, 16, 7, 0],
                ['stur-x', 16, 29, -24],
                [cbnz, 1, ".Lm"],
                ['mov-rr', 1, 0],
                [bl, "rt_b_cons"],
                [movz, 0, 0, 0],
                [cbnz, 0, ".Lret"],
                [lbl, ".Lm"],
                [movz, 0, 7, 0],
                [lbl, ".Lret"],
                ['ldur-x', 19, 29, -16],
                ['mov-rr', 31, 29],
                ['ldp-post', 29, 30, 31, 2],
                [ret]
            ];
        false ->
            [
                [lbl, Fname],
                ['stp-pre', 29, 30, 31, -2],
                ['mov-rr', 29, 31],
                ['sub-i', 31, 31, 32],
                [movz, 16, 2, 0],
                ['stp-off', 19, 16, 29, -2],
                [movz, 16, 7, 0],
                ['stur-x', 16, 29, -24],
                [cbnz, 1, ".Lm"],
                ['mov-rr', 1, 0],
                [bl, "rt_b_cons"],
                [cbnz, 0, ".Lret"],
                [lbl, ".Lm"],
                [movz, 0, 7, 0],
                [lbl, ".Lret"],
                ['ldur-x', 19, 29, -16],
                ['mov-rr', 31, 29],
                ['ldp-post', 29, 30, 31, 2],
                [ret]
            ]
    end,
    Me = case al_truthy(ClobP) of
        true -> 13;
        false -> 12
    end,
    Ee = case al_truthy(ClobP) of
        true -> 20;
        false -> 19
    end,
    [
        'xa-air-a64-mir-dump-v2',
        "a64-r1074-tj",
        nil,
        [
            'air-module',
            m,
            [
                func,
                al_sym(Fname),
                [[a, val], [c, b1]],
                '->',
                [val],
                [attrs],
                [block, entry, [[a, val], [c, b1]], [br, c, bm, b1]],
                [
                    block,
                    b1,
                    nil,
                    ['=', [r, val], ['call.rt', [sym, rt_b_cons], a, a]],
                    ['=', [rb, i64], ['l.val.bits', r]],
                    ['=', [rz, b1], ['l.eq', rb, [i, 0]]],
                    [br, rz, bm, bret]
                ],
                [block, bret, nil, [ret, r]],
                [block, bm, nil, ['=', [z, val], ['h.const', [i, 7]]], [ret, z]]
            ]
        ],
        [
            [
                Fname,
                2,
                32,
                true,
                Body,
                nil,
                [
                    ev,
                    1,
                    [
                        'csp-v1',
                        2,
                        7,
                        [
                            imap,
                            [fn, Fname],
                            [0, 0, main, 8, 9],
                            [1, 0, main, 9, Me],
                            [1, 1, main, Me, Me],
                            [1, 2, main, Me, Me],
                            [1, 3, main, Me, Me],
                            [3, 0, main, Me, al_wrap((Me + 2))],
                            [3, 1, main, al_wrap((Me + 2)), Ee],
                            [2, 0, main, Ee, Ee]
                        ],
                        [
                            def,
                            ["a", [[main, -2, 0]], "x0"],
                            ["c", [[main, -2, 0]], "x1"],
                            ["r", [[main, 10, 0]], "x0"],
                            ["rb", [[main, -1, 0]], "=r"],
                            ["z", [[main, al_wrap((Me + 1)), 0]], "x0"]
                        ],
                        [use],
                        [calls, [10, [air, 1, 0, main], 1]]
                    ],
                    ['air-fn', Fname],
                    [
                        'tier2-v1',
                        [sig, [params, val, b1], [rets, val], legacy],
                        [layout, [0, val, gpr, 0], [1, b1, gpr, 1]],
                        0,
                        0,
                        ['entry-copy', 0, 0],
                        [calls]
                    ]
                ]
            ]
        ]
    ].

%% Build an A-CSP negative twin of `xav-a64-csp-r1074-const-ren-dump`: when `x` is a `val` (not `i64`) saved in raw
%% slot `[x29-32]` across `bl rt_b_cons`, reading `x1` after the safepoint MUST still be rejected as stale.
% local
% -spec xav_a64_csp_r1074_const_val_neg(string()) -> list().
xav_a64_csp_r1074_const_val_neg(Fname) ->
    [
        'xa-air-a64-mir-dump-v2',
        "a64-r1074-cvaln",
        nil,
        [
            'air-module',
            m,
            [
                func,
                al_sym(Fname),
                [[a, val], [x, val]],
                '->',
                [val],
                [attrs],
                [
                    block,
                    entry,
                    [[a, val], [x, val]],
                    ['=', [xb, i64], ['l.val.bits', x]],
                    ['=', [c, b1], ['l.eq', xb, [i, 7]]],
                    [br, c, b1, b2]
                ],
                [block, b1, nil, ['=', [k, val], ['h.const', [i, 7]]], [jump, j1, k]],
                [block, b2, nil, [jump, j1, a]],
                [
                    block,
                    j1,
                    [[mr, val]],
                    [attrs, cold],
                    ['=', [r, val], ['call.rt', [sym, rt_b_cons], a, a]],
                    [ret, x]
                ]
            ]
        ],
        [
            [
                Fname,
                2,
                48,
                true,
                [
                    [lbl, Fname],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 48],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['cmp-i', 1, 7],
                    [bcond, "eq", ".Lb1"],
                    ['mov-rr', 5, 0],
                    [b, ".Lj1"],
                    [lbl, ".Lb1"],
                    [movz, 5, 7, 0],
                    [lbl, ".Lj1"],
                    ['stur-x', 1, 29, -32],
                    ['stur-x', 5, 29, -24],
                    ['mov-rr', 1, 0],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 1, 29, -32],
                    ['ldur-x', 5, 29, -24],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['mov-rr', 0, 1],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ],
                nil,
                [
                    ev,
                    1,
                    [
                        'csp-v1',
                        2,
                        7,
                        [
                            imap,
                            [fn, Fname],
                            [0, 0, main, 8, 8],
                            [0, 1, main, 8, 8],
                            [0, 2, main, 8, 10],
                            [2, 0, main, 10, 12],
                            [1, 0, main, 12, 14],
                            [1, 1, main, 14, 14],
                            [3, 0, main, 14, 23],
                            [3, 1, main, 23, 28]
                        ],
                        [
                            def,
                            ["a", [[main, -2, 0]], "x0"],
                            ["x", [[main, -2, 0]], "x1"],
                            ["xb", [[main, -1, 0]], "=x"],
                            ["mr", [[main, -2, 0]], "x5"],
                            ["k", [[main, 13, 0]], "x5"],
                            ["r", [[main, 18, 0]], "x0"]
                        ],
                        [use],
                        [calls, [18, [air, 3, 0, main], 1]],
                        [site, 18, [plan, ["x1", raw, -32], ["x5", val, -24]]]
                    ],
                    ['air-fn', Fname],
                    [
                        'tier2-v1',
                        [sig, [params, val, val], [rets, val], legacy],
                        [layout, [0, val, gpr, 0], [1, val, gpr, 1]],
                        0,
                        0,
                        ['entry-copy', 0, 0],
                        [calls]
                    ]
                ]
            ]
        ]
    ].

%% Build an A-CSP dump exercising direct constant `(l.load (type val) fv (i off))` on a 4-element all-fixnum vector,
%% keeping `ev` live as a `val` in raw slot `-32` across a cold safepoint (legal only when `l.load` proves `ev` is `tag0`).
% local
% -spec xav_a64_csp_fixvec_ld_dump(string(), integer()) -> list().
xav_a64_csp_fixvec_ld_dump(Fname, Off) ->
    [
        'xa-air-a64-mir-dump-v2',
        "a64-fixvec-ld",
        nil,
        [
            'air-module',
            m,
            [data, vec_fv, vec, al_vec([1, 2, 3, 4])],
            [
                func,
                al_sym(Fname),
                [[a, val]],
                '->',
                [val],
                [attrs],
                [
                    block,
                    entry,
                    [[a, val]],
                    ['=', [fv, val], ['h.const', [data, vec_fv]], [facts, [kind, vec]]],
                    ['=', [ev, val], ['l.load', [type, val], fv, [i, Off]]],
                    [jump, bcold]
                ],
                [block, bcold, nil, [attrs, cold], ['=', [r, val], ['call.rt', [sym, rt_b_cons], a, a]], [ret, ev]]
            ]
        ],
        [
            [
                Fname,
                2,
                48,
                true,
                [
                    [lbl, Fname],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 48],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    ['mov-rr', 19, 0],
                    ['adr-ldr-x', 2, "xq_fv"],
                    ['ldur-x', 0, 2, Off],
                    ['stur-x', 0, 29, -32],
                    ['mov-rr', 0, 19],
                    ['mov-rr', 1, 19],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 0, 29, -32],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ],
                nil,
                [
                    ev,
                    1,
                    [
                        'csp-v1',
                        2,
                        7,
                        [
                            imap,
                            [fn, Fname],
                            [0, 0, main, 8, 10],
                            [0, 1, main, 10, 11],
                            [0, 2, main, 11, 11],
                            [1, 0, main, 11, 15],
                            [1, 1, main, 15, 20]
                        ],
                        [
                            def,
                            ["a", [[main, -2, 0]], "x19"],
                            ["fv", [[main, 9, 0]], "x2"],
                            ["ev", [[main, 10, 0]], "x0"],
                            ["r", [[main, 14, 0]], "x0"]
                        ],
                        [use],
                        [calls, [14, [air, 1, 0, main], 1]],
                        [site, 14, [plan, ["x0", raw, -32]]]
                    ],
                    ['air-fn', Fname],
                    [
                        'tier2-v1',
                        [sig, [params, val], [rets, val], legacy],
                        [layout, [0, val, gpr, 0]],
                        0,
                        0,
                        ['entry-copy', 0, 0],
                        [calls]
                    ]
                ]
            ]
        ]
    ].

%% Build a 20-block backward AIR chain (`entry -> c19 -> ... -> c0` ending in `l.store`) exhausting the 16-sweep fixvec budget.
% local
% -spec xav_a64_csp_fv_chain20_blks(integer(), list()) -> list().
xav_a64_csp_fv_chain20_blks(K, Acc) ->
    case (K < 0) of
        true -> Acc;
        false ->
            Nm = al_sym(("c" ++ al_str(K))),
            Pn = al_sym(("p" ++ al_str(K))),
            xav_a64_csp_fv_chain20_blks(
                al_wrap((K - 1)),
                al_cons(case (K =:= 0) of
                    true -> [block, Nm, [[Pn, val]], ['l.store', [type, val], Pn, [i, 11], a], [ret, a]];
                    false -> [block, Nm, [[Pn, val]], [jump, al_sym(("c" ++ al_str(al_wrap((K - 1))))), Pn]]
                end, Acc)
            )
    end.

%% Return `(values extra-air extra-mir)` companion functions for `xav-a64-csp-fixvec-dump` (FPR v16..v31, sp-reload, ret-escape pins).
% local
% -spec xav_a64_csp_fv_extras_c(atom()) -> {list(), list()}.
xav_a64_csp_fv_extras_c(Mode) ->
    case (Mode =:= 'mir-v16-bl-leak') of
        true -> {values, [
    [
        func,
        fv_v16_1,
        [[x, val]],
        '->',
        [val],
        [attrs],
        [
            block,
            entry,
            [[x, val]],
            ['=', [fv, val], ['h.const', [data, vec_fv]], [facts, [kind, vec]]],
            ['=', [r, val], [call, [sym, fv_v16_2], x]],
            [ret, r]
        ]
    ],
    [func, fv_v16_2, [[x, val]], '->', [val], [attrs], [block, entry, [[x, val]], [ret, x]]]
], [
    [
        "xfn_fv_v16_1",
        0,
        32,
        true,
        [
            [lbl, "xfn_fv_v16_1"],
            ['stp-pre', 29, 30, 31, -2],
            ['mov-rr', 29, 31],
            ['adr-ldr-x', 16, "xq_fv"],
            ['fmov-dx', 16, 16],
            [movz, 16, 7, 0],
            [bl, "xfn_fv_v16_2"],
            ['mov-rr', 31, 29],
            ['ldp-post', 29, 30, 31, 2],
            [ret]
        ],
        nil,
        [
            ev,
            1,
            [
                'csp-v1',
                0,
                -1,
                [imap, [fn, "fv_v16_1"], [0, 0, main, 3, 4], [0, 1, main, 4, 7], [0, 2, main, 7, 10]],
                [def, ["x", [[main, -2, 0]], "x0"], ["fv", [[main, 3, 0]], "x16"], ["r", [[main, 6, 0]], "x0"]],
                [use],
                [calls, [6, [air, 0, 1, main], 0]]
            ],
            ['air-fn', "fv_v16_1"],
            [
                'tier2-v1',
                [sig, [params, val], [rets, val], legacy],
                [layout, [0, val, gpr, 0]],
                0,
                0,
                ['entry-copy', 0, 0],
                [calls]
            ]
        ]
    ],
    [
        "xfn_fv_v16_2",
        0,
        0,
        nil,
        [[lbl, "xfn_fv_v16_2"], ['fmov-xd', 16, 16], ['stur-x', 0, 16, 11], [movz, 0, 7, 0], [ret]],
        nil,
        [
            ev,
            1,
            [
                'csp-v1',
                0,
                -1,
                [imap, [fn, "fv_v16_2"], [0, 0, main, 1, 5]],
                [def, ["x", [[main, -2, 0]], "x0"]],
                [use],
                [calls]
            ],
            ['air-fn', "fv_v16_2"],
            [
                'tier2-v1',
                [sig, [params, val], [rets, val], legacy],
                [layout, [0, val, gpr, 0]],
                0,
                0,
                ['entry-copy', 0, 0],
                [calls]
            ]
        ]
    ]
]};
        false -> case (Mode =:= 'mir-v20-tailb-leak') of
            true -> {values, [
    [
        func,
        fv_v20_1,
        [[x, val]],
        '->',
        [val],
        [attrs],
        [
            block,
            entry,
            [[x, val]],
            ['=', [fv, val], ['h.const', [data, vec_fv]], [facts, [kind, vec]]],
            [tailcall, [sym, fv_v20_2], x]
        ]
    ],
    [func, fv_v20_2, [[x, val]], '->', [val], [attrs], [block, entry, [[x, val]], [ret, x]]]
], [
    [
        "xfn_fv_v20_1",
        0,
        0,
        nil,
        [
            [lbl, "xfn_fv_v20_1"],
            ['adr-ldr-x', 16, "xq_fv"],
            ['fmov-dx', 20, 16],
            [movz, 16, 7, 0],
            [b, "xfn_fv_v20_2"]
        ],
        nil,
        [
            ev,
            1,
            [
                'csp-v1',
                0,
                -1,
                [imap, [fn, "fv_v20_1"], [0, 0, main, 1, 2], [0, 1, main, 2, 5]],
                [def, ["x", [[main, -2, 0]], "x0"], ["fv", [[main, 1, 0]], "x16"]],
                [use],
                [calls]
            ],
            ['air-fn', "fv_v20_1"],
            [
                'tier2-v1',
                [sig, [params, val], [rets, val], legacy],
                [layout, [0, val, gpr, 0]],
                0,
                0,
                ['entry-copy', 0, 0],
                [calls]
            ]
        ]
    ],
    [
        "xfn_fv_v20_2",
        0,
        0,
        nil,
        [[lbl, "xfn_fv_v20_2"], ['fmov-xd', 16, 20], ['stur-x', 0, 16, 11], [movz, 0, 7, 0], [ret]],
        nil,
        [
            ev,
            1,
            [
                'csp-v1',
                0,
                -1,
                [imap, [fn, "fv_v20_2"], [0, 0, main, 1, 5]],
                [def, ["x", [[main, -2, 0]], "x0"]],
                [use],
                [calls]
            ],
            ['air-fn', "fv_v20_2"],
            [
                'tier2-v1',
                [sig, [params, val], [rets, val], legacy],
                [layout, [0, val, gpr, 0]],
                0,
                0,
                ['entry-copy', 0, 0],
                [calls]
            ]
        ]
    ]
]};
            false -> case (Mode =:= 'mir-postcall-sp-leak') of
                true -> {values, [
    [
        func,
        fv_sp_post1,
        [[x, val]],
        '->',
        [val],
        [attrs],
        [
            block,
            entry,
            [[x, val]],
            ['=', [fv, val], ['h.const', [data, vec_fv]], [facts, [kind, vec]]],
            ['=', [r0, val], [call, [sym, fv_sp_nop], x]],
            ['=', [r, val], ['call.rt', [sym, rt_b_cons], r0, r0]],
            [ret, r]
        ]
    ],
    [func, fv_sp_nop, [[x, val]], '->', [val], [attrs], [block, entry, [[x, val]], [ret, x]]]
], [
    [
        "xfn_fv_sp_post1",
        0,
        32,
        true,
        [
            [lbl, "xfn_fv_sp_post1"],
            ['stp-pre', 29, 30, 31, -2],
            ['mov-rr', 29, 31],
            ['sub-i', 31, 31, 32],
            ['adr-ldr-x', 16, "xq_fv"],
            ['stur-x', 16, 29, -32],
            [movz, 16, 7, 0],
            [bl, "xfn_fv_sp_nop"],
            ['ldur-x', 0, 31, 0],
            ['mov-rr', 1, 0],
            [bl, "rt_b_cons"],
            ['mov-rr', 31, 29],
            ['ldp-post', 29, 30, 31, 2],
            [ret]
        ],
        nil,
        [
            ev,
            1,
            [
                'csp-v1',
                0,
                -1,
                [
                    imap,
                    [fn, "fv_sp_post1"],
                    [0, 0, main, 4, 5],
                    [0, 1, main, 5, 8],
                    [0, 2, main, 8, 11],
                    [0, 3, main, 11, 14]
                ],
                [
                    def,
                    ["x", [[main, -2, 0]], "x0"],
                    ["fv", [[main, 4, 0]], "x16"],
                    ["r0", [[main, 7, 0]], "x0"],
                    ["r", [[main, 10, 0]], "x0"]
                ],
                [use],
                [calls, [7, [air, 0, 1, main], 0], [10, [air, 0, 2, main], 1]]
            ],
            ['air-fn', "fv_sp_post1"],
            [
                'tier2-v1',
                [sig, [params, val], [rets, val], legacy],
                [layout, [0, val, gpr, 0]],
                0,
                0,
                ['entry-copy', 0, 0],
                [calls]
            ]
        ]
    ],
    [
        "xfn_fv_sp_nop",
        0,
        0,
        nil,
        [[lbl, "xfn_fv_sp_nop"], [ret]],
        nil,
        [
            ev,
            1,
            [
                'csp-v1',
                0,
                -1,
                [imap, [fn, "fv_sp_nop"], [0, 0, main, 1, 2]],
                [def, ["x", [[main, -2, 0]], "x0"]],
                [use],
                [calls]
            ],
            ['air-fn', "fv_sp_nop"],
            [
                'tier2-v1',
                [sig, [params, val], [rets, val], legacy],
                [layout, [0, val, gpr, 0]],
                0,
                0,
                ['entry-copy', 0, 0],
                [calls]
            ]
        ]
    ]
]};
                false -> case (Mode =:= 'mir-ret-escape') of
                    true -> {values, [
    [
        func,
        fv_ret_g,
        [[x, val]],
        '->',
        [val],
        [attrs],
        [
            block,
            entry,
            [[x, val]],
            ['=', [fv, val], ['h.const', [data, vec_fv]], [facts, [kind, vec]]],
            [ret, x]
        ]
    ],
    [
        func,
        fv_ret_c,
        [[x, val]],
        '->',
        [val],
        [attrs],
        [block, entry, [[x, val]], ['=', [r, val], [call, [sym, fv_ret_g], x]], [ret, r]]
    ]
], [
    [
        "xfn_fv_ret_g",
        0,
        0,
        nil,
        [[lbl, "xfn_fv_ret_g"], ['adr-ldr-x', 0, "xq_fv"], [ret]],
        nil,
        [
            ev,
            1,
            [
                'csp-v1',
                0,
                -1,
                [imap, [fn, "fv_ret_g"], [0, 0, main, 1, 2], [0, 1, main, 2, 3]],
                [def, ["x", [[main, -2, 0]], "x0"], ["fv", [[main, 1, 0]], "x0"]],
                [use],
                [calls]
            ],
            ['air-fn', "fv_ret_g"],
            [
                'tier2-v1',
                [sig, [params, val], [rets, val], legacy],
                [layout, [0, val, gpr, 0]],
                0,
                0,
                ['entry-copy', 0, 0],
                [calls]
            ]
        ]
    ],
    [
        "xfn_fv_ret_c",
        0,
        32,
        true,
        [
            [lbl, "xfn_fv_ret_c"],
            ['stp-pre', 29, 30, 31, -2],
            ['mov-rr', 29, 31],
            [bl, "xfn_fv_ret_g"],
            ['stur-x', 0, 0, 11],
            ['mov-rr', 31, 29],
            ['ldp-post', 29, 30, 31, 2],
            [ret]
        ],
        nil,
        [
            ev,
            1,
            [
                'csp-v1',
                0,
                -1,
                [imap, [fn, "fv_ret_c"], [0, 0, main, 3, 4], [0, 1, main, 4, 8]],
                [def, ["x", [[main, -2, 0]], "x0"], ["r", [[main, 3, 0]], "x0"]],
                [use],
                [calls, [3, [air, 0, 0, main], 0]]
            ],
            ['air-fn', "fv_ret_c"],
            [
                'tier2-v1',
                [sig, [params, val], [rets, val], legacy],
                [layout, [0, val, gpr, 0]],
                0,
                0,
                ['entry-copy', 0, 0],
                [calls]
            ]
        ]
    ]
]};
                    false -> {values, nil, nil}
                end
            end
        end
    end.

%% Return `(values extra-air extra-mir)` companion functions for `xav-a64-csp-fixvec-dump` (HIGH-1 & MED-1 pins).
% local
% -spec xav_a64_csp_fv_extras_b(atom()) -> {list(), list()}.
xav_a64_csp_fv_extras_b(Mode) ->
    case (Mode =:= 'mir-nonx29-store') of
        true -> {values, [
    [
        func,
        fv_nonx29,
        [[x, val]],
        '->',
        [val],
        [attrs],
        [
            block,
            entry,
            [[x, val]],
            ['=', [fv, val], ['h.const', [data, vec_fv]], [facts, [kind, vec]]],
            [ret, x]
        ]
    ]
], [
    [
        "xfn_fv_nonx29",
        0,
        32,
        true,
        [
            [lbl, "xfn_fv_nonx29"],
            ['stp-pre', 29, 30, 31, -2],
            ['mov-rr', 29, 31],
            ['adr-ldr-x', 16, "xq_fv"],
            ['stur-x', 16, 0, 11],
            ['mov-rr', 31, 29],
            ['ldp-post', 29, 30, 31, 2],
            [ret]
        ],
        nil,
        [
            ev,
            1,
            [
                'csp-v1',
                0,
                -1,
                [imap, [fn, "fv_nonx29"], [0, 0, main, 3, 4], [0, 1, main, 4, 8]],
                [def, ["x", [[main, -2, 0]], "x0"], ["fv", [[main, 3, 0]], "x16"]],
                [use],
                [calls]
            ],
            ['air-fn', "fv_nonx29"],
            [
                'tier2-v1',
                [sig, [params, val], [rets, val], legacy],
                [layout, [0, val, gpr, 0]],
                0,
                0,
                ['entry-copy', 0, 0],
                [calls]
            ]
        ]
    ]
]};
        false -> case (Mode =:= 'mir-cs-x19-leak') of
            true -> {values, [
    [
        func,
        fv_cs1,
        [[x, val]],
        '->',
        [val],
        [attrs],
        [
            block,
            entry,
            [[x, val]],
            ['=', [fv, val], ['h.const', [data, vec_fv]], [facts, [kind, vec]]],
            ['=', [r, val], [call, [sym, fv_cs2], x]],
            [ret, r]
        ]
    ],
    [func, fv_cs2, [[x, val]], '->', [val], [attrs], [block, entry, [[x, val]], [ret, x]]]
], [
    [
        "xfn_fv_cs1",
        2,
        32,
        true,
        [
            [lbl, "xfn_fv_cs1"],
            ['stp-pre', 29, 30, 31, -2],
            ['mov-rr', 29, 31],
            ['sub-i', 31, 31, 32],
            [movz, 16, 2, 0],
            ['stp-off', 19, 16, 29, -2],
            [movz, 16, 7, 0],
            ['stur-x', 16, 29, -24],
            ['adr-ldr-x', 19, "xq_fv"],
            [bl, "xfn_fv_cs2"],
            ['ldur-x', 19, 29, -16],
            ['mov-rr', 31, 29],
            ['ldp-post', 29, 30, 31, 2],
            [ret]
        ],
        nil,
        [
            ev,
            1,
            [
                'csp-v1',
                2,
                7,
                [imap, [fn, "fv_cs1"], [0, 0, main, 8, 9], [0, 1, main, 9, 10], [0, 2, main, 10, 14]],
                [def, ["x", [[main, -2, 0]], "x0"], ["fv", [[main, 8, 0]], "x19"], ["r", [[main, 9, 0]], "x0"]],
                [use],
                [calls, [9, [air, 0, 1, main], 0]]
            ],
            ['air-fn', "fv_cs1"],
            [
                'tier2-v1',
                [sig, [params, val], [rets, val], legacy],
                [layout, [0, val, gpr, 0]],
                0,
                0,
                ['entry-copy', 0, 0],
                [calls]
            ]
        ]
    ],
    [
        "xfn_fv_cs2",
        0,
        0,
        nil,
        [[lbl, "xfn_fv_cs2"], ['stur-x', 0, 19, 11], [movz, 0, 7, 0], [ret]],
        nil,
        [
            ev,
            1,
            [
                'csp-v1',
                0,
                -1,
                [imap, [fn, "fv_cs2"], [0, 0, main, 1, 4]],
                [def, ["x", [[main, -2, 0]], "x0"]],
                [use],
                [calls]
            ],
            ['air-fn', "fv_cs2"],
            [
                'tier2-v1',
                [sig, [params, val], [rets, val], legacy],
                [layout, [0, val, gpr, 0]],
                0,
                0,
                ['entry-copy', 0, 0],
                [calls]
            ]
        ]
    ]
]};
            false -> case (Mode =:= 'mir-cs-v8-leak') of
                true -> {values, [
    [
        func,
        fv_v8_1,
        [[x, val]],
        '->',
        [val],
        [attrs],
        [
            block,
            entry,
            [[x, val]],
            ['=', [fv, val], ['h.const', [data, vec_fv]], [facts, [kind, vec]]],
            ['=', [r, val], [call, [sym, fv_v8_2], x]],
            [ret, r]
        ]
    ],
    [func, fv_v8_2, [[x, val]], '->', [val], [attrs], [block, entry, [[x, val]], [ret, x]]]
], [
    [
        "xfn_fv_v8_1",
        0,
        32,
        true,
        [
            [lbl, "xfn_fv_v8_1"],
            ['stp-pre', 29, 30, 31, -2],
            ['mov-rr', 29, 31],
            ['sub-i', 31, 31, 32],
            ['stur-d', 8, 29, -16],
            ['adr-ldr-x', 16, "xq_fv"],
            ['fmov-dx', 8, 16],
            [movz, 16, 7, 0],
            [bl, "xfn_fv_v8_2"],
            ['ldur-d', 8, 29, -16],
            ['mov-rr', 31, 29],
            ['ldp-post', 29, 30, 31, 2],
            [ret]
        ],
        nil,
        [
            ev,
            1,
            [
                'csp-v1',
                0,
                -1,
                [imap, [fn, "fv_v8_1"], [0, 0, main, 5, 6], [0, 1, main, 6, 9], [0, 2, main, 9, 13]],
                [def, ["x", [[main, -2, 0]], "x0"], ["fv", [[main, 5, 0]], "x16"], ["r", [[main, 8, 0]], "x0"]],
                [use],
                [calls, [8, [air, 0, 1, main], 0]]
            ],
            ['air-fn', "fv_v8_1"],
            [
                'tier2-v1',
                [sig, [params, val], [rets, val], legacy],
                [layout, [0, val, gpr, 0]],
                0,
                0,
                ['entry-copy', 0, 0],
                [calls]
            ]
        ]
    ],
    [
        "xfn_fv_v8_2",
        0,
        0,
        nil,
        [[lbl, "xfn_fv_v8_2"], ['fmov-xd', 16, 8], ['stur-x', 0, 16, 11], [movz, 0, 7, 0], [ret]],
        nil,
        [
            ev,
            1,
            [
                'csp-v1',
                0,
                -1,
                [imap, [fn, "fv_v8_2"], [0, 0, main, 1, 5]],
                [def, ["x", [[main, -2, 0]], "x0"]],
                [use],
                [calls]
            ],
            ['air-fn', "fv_v8_2"],
            [
                'tier2-v1',
                [sig, [params, val], [rets, val], legacy],
                [layout, [0, val, gpr, 0]],
                0,
                0,
                ['entry-copy', 0, 0],
                [calls]
            ]
        ]
    ]
]};
                false -> case (Mode =:= 'mir-fp-src-taint') of
                    true -> {values, [
    [
        func,
        fv_fpsrc,
        [[x, val]],
        '->',
        [val],
        [attrs],
        [
            block,
            entry,
            [[x, val]],
            ['=', [fv, val], ['h.const', [data, vec_fv]], [facts, [kind, vec]]],
            [ret, x]
        ]
    ]
], [
    [
        "xfn_fv_fpsrc",
        0,
        32,
        true,
        [
            [lbl, "xfn_fv_fpsrc"],
            ['stp-pre', 29, 30, 31, -2],
            ['mov-rr', 29, 31],
            ['adr-ldr-x', 2, "xq_fv"],
            ['fmov-dx', 0, 2],
            [movz, 2, 7, 0],
            ['fmov-xd', 6, 0],
            ['fmov-dx', 0, 2],
            ['stur-x', 6, 0, 11],
            ['mov-rr', 31, 29],
            ['ldp-post', 29, 30, 31, 2],
            [ret]
        ],
        nil,
        [
            ev,
            1,
            [
                'csp-v1',
                0,
                -1,
                [imap, [fn, "fv_fpsrc"], [0, 0, main, 3, 4], [0, 1, main, 4, 12]],
                [def, ["x", [[main, -2, 0]], "x0"], ["fv", [[main, 3, 0]], "x2"]],
                [use],
                [calls]
            ],
            ['air-fn', "fv_fpsrc"],
            [
                'tier2-v1',
                [sig, [params, val], [rets, val], legacy],
                [layout, [0, val, gpr, 0]],
                0,
                0,
                ['entry-copy', 0, 0],
                [calls]
            ]
        ]
    ]
]};
                    false -> case (Mode =:= 'mir-x29-hi-pos') of
                        true -> {values, [
    [
        func,
        fv_x29hi,
        [[x, val]],
        '->',
        [val],
        [attrs],
        [
            block,
            entry,
            [[x, val]],
            ['=', [fv, val], ['h.const', [data, vec_fv]], [facts, [kind, vec]]],
            [ret, x]
        ]
    ]
], [
    [
        "xfn_fv_x29hi",
        0,
        32,
        true,
        [
            [lbl, "xfn_fv_x29hi"],
            ['stp-pre', 29, 30, 31, -2],
            ['mov-rr', 29, 31],
            ['sub-i', 31, 31, 32],
            ['adr-ldr-x', 16, "xq_fv"],
            ['stp-off', 16, 16, 29, -1],
            ['mov-rr', 31, 29],
            ['ldp-post', 29, 30, 31, 2],
            [ret]
        ],
        nil,
        [
            ev,
            1,
            [
                'csp-v1',
                0,
                -1,
                [imap, [fn, "fv_x29hi"], [0, 0, main, 4, 5], [0, 1, main, 5, 9]],
                [def, ["x", [[main, -2, 0]], "x0"], ["fv", [[main, 4, 0]], "x16"]],
                [use],
                [calls]
            ],
            ['air-fn', "fv_x29hi"],
            [
                'tier2-v1',
                [sig, [params, val], [rets, val], legacy],
                [layout, [0, val, gpr, 0]],
                0,
                0,
                ['entry-copy', 0, 0],
                [calls]
            ]
        ]
    ]
]};
                        false -> case (Mode =:= 'air-chain20') of
                            true -> {values, [
    ([
        func,
        fv_chain20,
        [[a, val]],
        '->',
        [val],
        [attrs],
        [
            block,
            entry,
            [[a, val]],
            ['=', [fv, val], ['h.const', [data, vec_fv]], [facts, [kind, vec]]],
            [jump, c19, fv]
        ]
    ] ++ xav_a64_csp_fv_chain20_blks(19, nil))
], nil};
                            false -> xav_a64_csp_fv_extras_c(Mode)
                        end
                    end
                end
            end
        end
    end.

%% Return `(values extra-air extra-mir)` companion functions for `xav-a64-csp-fixvec-dump` under `mode`.
% local
% -spec xav_a64_csp_fv_extras(atom()) -> {list(), list()}.
xav_a64_csp_fv_extras(Mode) ->
    case (Mode =:= 'ok-dead-get') of
        true -> {values, [
    [
        func,
        fv_dead_get,
        nil,
        '->',
        [val],
        [attrs],
        [block, entry, nil, ['=', [v0, val], ['h.const', [data, vec_fv]], [facts, [kind, vec]]], [ret, v0]]
    ]
], [
    [
        "xfn_fv_dget",
        0,
        0,
        nil,
        [[lbl, "xfn_fv_dget"], ['adr-ldr-x', 0, "xq_fv"], [ret]],
        nil,
        [
            ev,
            1,
            [
                'csp-v1',
                0,
                -1,
                [imap, [fn, "fv_dead_get"], [0, 0, main, 1, 2], [0, 1, main, 2, 3]],
                [def, ["v0", [[main, 1, 0]], "x0"]],
                [use],
                [calls]
            ],
            ['air-fn', "fv_dead_get"],
            ['tier2-v1', [sig, [params], [rets, val], legacy], [layout], 0, 0, ['entry-copy', 0, 0], [calls]]
        ]
    ]
]};
        false -> case (Mode =:= 'mir-leak') of
            true -> {values, [
    [
        func,
        fv_leaker,
        [[x, val]],
        '->',
        [val],
        [attrs],
        [
            block,
            entry,
            [[x, val]],
            ['=', [fv, val], ['h.const', [data, vec_fv]], [facts, [kind, vec]]],
            ['=', [r, val], ['call.rt', [sym, rt_b_cons], x, x]],
            [ret, r]
        ]
    ]
], [
    [
        "xfn_fv_leak",
        0,
        32,
        true,
        [
            [lbl, "xfn_fv_leak"],
            ['stp-pre', 29, 30, 31, -2],
            ['mov-rr', 29, 31],
            ['adr-ldr-x', 0, "xq_fv"],
            ['mov-rr', 1, 0],
            [bl, "rt_b_cons"],
            ['mov-rr', 31, 29],
            ['ldp-post', 29, 30, 31, 2],
            [ret]
        ],
        nil,
        [
            ev,
            1,
            [
                'csp-v1',
                0,
                -1,
                [imap, [fn, "fv_leaker"], [0, 0, main, 3, 4], [0, 1, main, 4, 6], [0, 2, main, 6, 9]],
                [def, ["x", [[main, -2, 0]], "x0"], ["fv", [[main, 3, 0]], "x0"], ["r", [[main, 5, 0]], "x0"]],
                [use],
                [calls, [5, [air, 0, 1, main], 1]]
            ],
            ['air-fn', "fv_leaker"],
            [
                'tier2-v1',
                [sig, [params, val], [rets, val], legacy],
                [layout, [0, val, gpr, 0]],
                0,
                0,
                ['entry-copy', 0, 0],
                [calls]
            ]
        ]
    ]
]};
            false -> case (Mode =:= 'mir-sturd-sp-leak') of
                true -> {values, [
    [
        func,
        fv_spleak,
        [[x, val]],
        '->',
        [val],
        [attrs],
        [
            block,
            entry,
            [[x, val]],
            ['=', [fv, val], ['h.const', [data, vec_fv]], [facts, [kind, vec]]],
            [ret, x]
        ]
    ]
], [
    [
        "xfn_fv_spleak",
        0,
        32,
        true,
        [
            [lbl, "xfn_fv_spleak"],
            ['stp-pre', 29, 30, 31, -2],
            ['mov-rr', 29, 31],
            ['sub-i', 31, 31, 16],
            ['adr-ldr-x', 2, "xq_fv"],
            ['fmov-dx', 0, 2],
            ['stur-d', 0, 31, 0],
            [movz, 0, 7, 0],
            ['fmov-dx', 0, 0],
            ['mov-rr', 31, 29],
            ['ldp-post', 29, 30, 31, 2],
            [ret]
        ],
        nil,
        [
            ev,
            1,
            [
                'csp-v1',
                0,
                -1,
                [imap, [fn, "fv_spleak"], [0, 0, main, 4, 5], [0, 1, main, 5, 12]],
                [def, ["x", [[main, -2, 0]], "x0"], ["fv", [[main, 4, 0]], "x2"]],
                [use],
                [calls]
            ],
            ['air-fn', "fv_spleak"],
            [
                'tier2-v1',
                [sig, [params, val], [rets, val], legacy],
                [layout, [0, val, gpr, 0]],
                0,
                0,
                ['entry-copy', 0, 0],
                [calls]
            ]
        ]
    ]
]};
                false -> case (Mode =:= 'mir-jtbl-leak2') of
                    true -> {values, [
    [
        func,
        fv_jtleak,
        [[x, val]],
        '->',
        [val],
        [attrs],
        [
            block,
            entry,
            [[x, val]],
            ['=', [fv, val], ['h.const', [data, vec_fv]], [facts, [kind, vec]]],
            ['=', [r, val], ['call.rt', [sym, rt_b_cons], x, x]],
            [ret, r]
        ]
    ]
], [
    [
        "xfn_fv_jtleak",
        0,
        32,
        true,
        [
            [lbl, "xfn_fv_jtleak"],
            ['stp-pre', 29, 30, 31, -2],
            ['mov-rr', 29, 31],
            ['adr-ldr-x', 2, "xq_fv"],
            ['and-bm', 6, 0, 0, 0],
            ['adr-lbl', 7, "xjtbl_fvl"],
            ['ldr-rx', 7, 7, 6, 1],
            [br, 7],
            [lbl, ".Ljl0"],
            [movz, 0, 7, 0],
            ['mov-rr', 31, 29],
            ['ldp-post', 29, 30, 31, 2],
            [ret],
            [lbl, ".Ljl1"],
            ['mov-rr', 0, 2],
            ['mov-rr', 1, 2],
            [bl, "rt_b_cons"],
            ['mov-rr', 31, 29],
            ['ldp-post', 29, 30, 31, 2],
            [ret]
        ],
        [["xjtbl_fvl", ".Ljl0", ".Ljl1"]],
        [
            ev,
            1,
            [
                'csp-v1',
                0,
                -1,
                [imap, [fn, "fv_jtleak"], [0, 0, main, 3, 4], [0, 1, main, 4, 17], [0, 2, main, 17, 20]],
                [def, ["x", [[main, -2, 0]], "x0"], ["fv", [[main, 3, 0]], "x2"], ["r", [[main, 16, 0]], "x0"]],
                [use],
                [calls, [16, [air, 0, 1, main], 1]]
            ],
            ['air-fn', "fv_jtleak"],
            [
                'tier2-v1',
                [sig, [params, val], [rets, val], legacy],
                [layout, [0, val, gpr, 0]],
                0,
                0,
                ['entry-copy', 0, 0],
                [calls]
            ]
        ]
    ]
]};
                    false -> xav_a64_csp_fv_extras_b(Mode)
                end
            end
        end
    end.

%% Return the entry-block AIR body of `xav-a64-csp-fixvec-dump` for `mode`.
% local
% -spec xav_a64_csp_fv_entry_body(atom()) -> list().
xav_a64_csp_fv_entry_body(Mode) ->
    case (Mode =:= 'ok-sc8') of
        true -> [
            ['=', [fv, val], ['h.const', [data, vec_fv]], [facts, [kind, vec]]],
            ['=', [i0, i64], ['l.add', k, [i, 0]]],
            ['=', [i1, i64], ['l.shl', k, [i, 3]]],
            ['=', [ln, i64], ['l.load', [type, i64], fv, [i, 3]]],
            ['=', [c, b1], ['l.ult', i0, ln]],
            [br, c, bfast, bcold]
        ];
        false -> case (Mode =:= 'air-lstore') of
            true -> [
                ['=', [fv, val], ['h.const', [data, vec_fv]], [facts, [kind, vec]]],
                ['l.store', [type, val], fv, [i, 11], a],
                ['=', [i0, i64], ['l.shl', k, [i, 3]]],
                ['=', [i1, i64], ['l.add', i0, [i, 8]]],
                ['=', [ln, i64], ['l.load', [type, i64], fv, [i, 3]]],
                ['=', [lb, i64], ['l.shl', ln, [i, 3]]],
                ['=', [c, b1], ['l.ult', i1, lb]],
                [br, c, bfast, bcold]
            ];
            false -> case (Mode =:= 'air-escape') of
                true -> [
                    ['=', [fv, val], ['h.const', [data, vec_fv]], [facts, [kind, vec]]],
                    ['=', [esc, val], ['call.rt', [sym, rt_b_cons], fv, a]],
                    ['=', [i0, i64], ['l.shl', k, [i, 3]]],
                    ['=', [i1, i64], ['l.add', i0, [i, 8]]],
                    ['=', [ln, i64], ['l.load', [type, i64], fv, [i, 3]]],
                    ['=', [lb, i64], ['l.shl', ln, [i, 3]]],
                    ['=', [c, b1], ['l.ult', i1, lb]],
                    [br, c, bfast, bcold]
                ];
                false -> case (Mode =:= 'diff-vec') of
                    true -> [
                        ['=', [fv, val], ['h.const', [data, vec_fv]], [facts, [kind, vec]]],
                        ['=', [fv2, val], ['h.const', [data, vec_fv2]], [facts, [kind, vec]]],
                        ['=', [i0, i64], ['l.shl', k, [i, 3]]],
                        ['=', [i1, i64], ['l.add', i0, [i, 8]]],
                        ['=', [ln, i64], ['l.load', [type, i64], fv2, [i, 3]]],
                        ['=', [lb, i64], ['l.shl', ln, [i, 3]]],
                        ['=', [c, b1], ['l.ult', i1, lb]],
                        [br, c, bfast, bcold]
                    ];
                    false -> case (Mode =:= 'nonfix-idx') of
                        true -> [
                            ['=', [fv, val], ['h.const', [data, vec_fv]], [facts, [kind, vec]]],
                            ['=', [i0, i64], ['l.add', k, [i, 1]]],
                            ['=', [i1, i64], ['l.add', i0, [i, 8]]],
                            ['=', [ln, i64], ['l.load', [type, i64], fv, [i, 3]]],
                            ['=', [lb, i64], ['l.shl', ln, [i, 3]]],
                            ['=', [c, b1], ['l.ult', i1, lb]],
                            [br, c, bfast, bcold]
                        ];
                        false -> case (Mode =:= 'unalign-x') of
                            true -> [
                                ['=', [fv, val], ['h.const', [data, vec_fv]], [facts, [kind, vec]]],
                                ['=', [i0, i64], ['l.shl', k, [i, 3]]],
                                ['=', [i1, i64], ['l.add', i0, [i, 4]]],
                                ['=', [ln, i64], ['l.load', [type, i64], fv, [i, 3]]],
                                ['=', [lb, i64], ['l.shl', ln, [i, 3]]],
                                ['=', [c, b1], ['l.ult', i1, lb]],
                                [br, c, bfast, bcold]
                            ];
                            false -> case (Mode =:= 'two-pred') of
                                true -> [
                                    ['=', [fv, val], ['h.const', [data, vec_fv]], [facts, [kind, vec]]],
                                    ['=', [i0, i64], ['l.shl', k, [i, 3]]],
                                    ['=', [i1, i64], ['l.add', i0, [i, 8]]],
                                    ['=', [ln, i64], ['l.load', [type, i64], fv, [i, 3]]],
                                    ['=', [lb, i64], ['l.shl', ln, [i, 3]]],
                                    ['=', [c, b1], ['l.ult', i1, lb]],
                                    [br, c, bfast, b2]
                                ];
                                false -> [
                                    ['=', [fv, val], ['h.const', [data, vec_fv]], [facts, [kind, vec]]],
                                    ['=', [i0, i64], ['l.shl', k, [i, 3]]],
                                    ['=', [i1, i64], ['l.add', i0, [i, 8]]],
                                    ['=', [ln, i64], ['l.load', [type, i64], fv, [i, 3]]],
                                    ['=', [lb, i64], ['l.shl', ln, [i, 3]]],
                                    ['=', [c, b1], ['l.ult', i1, lb]],
                                    [br, c, bfast, bcold]
                                ]
                            end
                        end
                    end
                end
            end
        end
    end.

%% Build an A-CSP dump exercising an immutable `(data fv vec ...)` diamond (`l.ult`-guarded `l.loadx` + cold
%% `rt_b_vec_ref` joined into `(v val (fix))`, unboxed via `l.val.bits` and spilled raw across a cold safepoint).
% local
% -spec xav_a64_csp_fixvec_dump(string(), atom()) -> list().
xav_a64_csp_fixvec_dump(Fname, Mode) ->
    {values, ExtraAir, ExtraMir} = xav_a64_csp_fv_extras(Mode),
    Dv = case (Mode =:= mix) of
        true -> al_vec([1, "heap", 3, 4]);
        false -> al_vec([1, 2, 3, 4])
    end,
    Lo = case (Mode =:= 'bad-off') of
        true -> 27;
        false -> case (Mode =:= 'ok-sc8') of
            true -> 11;
            false -> case (Mode =:= 'unalign-x') of
                true -> 15;
                false -> 19
            end
        end
    end,
    Sc = case (Mode =:= 'ok-sc8') of
        true -> 8;
        false -> 1
    end,
    Datas = case (Mode =:= 'dup-data') of
        true -> [[data, vec_fv, string, "evil"], [data, vec_fv, vec, Dv]];
        false -> case (Mode =:= 'diff-vec') of
            true -> [[data, vec_fv, vec, Dv], [data, vec_fv2, vec, al_vec([1, 2, 3, 4, 5, 6])]];
            false -> [[data, vec_fv, vec, Dv]]
        end
    end,
    MidBlks = case (Mode =:= 'two-pred') of
        true -> [[block, b2, nil, [br, c, bfast, bcold]]];
        false -> nil
    end,
    AirFn = append(
        [
            func,
            al_sym(Fname),
            [[a, val], [k, i64]],
            '->',
            [val],
            [attrs],
            ([block, entry, [[a, val], [k, i64]]] ++ xav_a64_csp_fv_entry_body(Mode))
        ],
        MidBlks,
        [
            [
                block,
                bfast,
                nil,
                ['=', [e0, val], ['l.loadx', [type, val], fv, i0, [i, Sc], [i, Lo]]],
                [jump, mrg, e0]
            ],
            [
                block,
                bcold,
                nil,
                [attrs, cold],
                ['=', [kf, val], ['l.fix.word', i1], [attr, tag0, true]],
                ['=', [e1, val], ['call.rt', [sym, rt_b_vec_ref], fv, kf]],
                [jump, mrg, e1]
            ],
            [
                block,
                mrg,
                [[ev, val, [fix]]],
                [attrs, cold],
                ['=', [eb, i64], ['l.val.bits', ev]],
                ['=', [r, val], ['call.rt', [sym, rt_b_cons], a, a]],
                ['=', [sh, i64], ['l.shl', eb, [i, 3]]],
                ['=', [res, val], ['l.fix.word', sh], [attr, tag0, true]],
                [ret, res]
            ]
        ]
    ),
    MirPre = [
        [lbl, Fname],
        ['stp-pre', 29, 30, 31, -2],
        ['mov-rr', 29, 31],
        ['sub-i', 31, 31, 48],
        [movz, 16, 2, 0],
        ['stp-off', 19, 16, 29, -2],
        [movz, 16, 7, 0],
        ['stur-x', 16, 29, -24],
        ['mov-rr', 19, 0],
        ['adr-ldr-x', 2, "xq_fv"]
    ],
    MirMid = case (Mode =:= 'mir-sturx') of
        true -> [
            ['stur-x', 19, 2, 11],
            [ubfm, 4, 1, 61, 60],
            ['add-i', 3, 4, 8],
            ['ldur-x', 5, 2, 3],
            ['cmp-r-lsl', 3, 5, 3],
            [bcond, "cs", ".Lcold"]
        ];
        false -> case (Mode =:= 'mir-fmov-sturx') of
            true -> [
                ['fmov-dx', 0, 2],
                ['fmov-xd', 6, 0],
                ['stur-x', 19, 6, 11],
                [ubfm, 4, 1, 61, 60],
                ['add-i', 3, 4, 8],
                ['ldur-x', 5, 2, 3],
                ['cmp-r-lsl', 3, 5, 3],
                [bcond, "cs", ".Lcold"]
            ];
            false -> case (Mode =:= 'mir-ubfm') of
                true -> [
                    [ubfm, 6, 2, 0, 63],
                    ['stur-x', 19, 6, 11],
                    [ubfm, 4, 1, 61, 60],
                    ['add-i', 3, 4, 8],
                    ['ldur-x', 5, 2, 3],
                    ['cmp-r-lsl', 3, 5, 3],
                    [bcond, "cs", ".Lcold"]
                ];
                false -> case (Mode =:= 'mir-eorbm') of
                    true -> [
                        ['eor-bm', 6, 2, 0, 0],
                        ['eor-bm', 6, 6, 0, 0],
                        ['stur-x', 19, 6, 11],
                        [ubfm, 4, 1, 61, 60],
                        ['add-i', 3, 4, 8],
                        ['ldur-x', 5, 2, 3],
                        ['cmp-r-lsl', 3, 5, 3],
                        [bcond, "cs", ".Lcold"]
                    ];
                    false -> case (Mode =:= 'mir-mul') of
                        true -> [
                            [movz, 7, 1, 0],
                            [mul, 6, 2, 7],
                            ['stur-x', 19, 6, 11],
                            [ubfm, 4, 1, 61, 60],
                            ['add-i', 3, 4, 8],
                            ['ldur-x', 5, 2, 3],
                            ['cmp-r-lsl', 3, 5, 3],
                            [bcond, "cs", ".Lcold"]
                        ];
                        false -> case (Mode =:= 'mir-vumovs') of
                            true -> [
                                ['fmov-dx', 0, 2],
                                ['v-umov-s', 6, 0, 0],
                                ['stur-x', 19, 6, 11],
                                [ubfm, 4, 1, 61, 60],
                                ['add-i', 3, 4, 8],
                                ['ldur-x', 5, 2, 3],
                                ['cmp-r-lsl', 3, 5, 3],
                                [bcond, "cs", ".Lcold"]
                            ];
                            false -> case (Mode =:= 'mir-sturd-sp') of
                                true -> [
                                    ['fmov-dx', 0, 2],
                                    ['stur-d', 0, 31, 0],
                                    ['ldur-x', 6, 31, 0],
                                    ['stur-x', 19, 6, 11],
                                    [ubfm, 4, 1, 61, 60],
                                    ['add-i', 3, 4, 8],
                                    ['ldur-x', 5, 2, 3],
                                    ['cmp-r-lsl', 3, 5, 3],
                                    [bcond, "cs", ".Lcold"]
                                ];
                                false -> case (Mode =:= 'mir-jtbl-slot2') of
                                    true -> [
                                        ['and-bm', 6, 1, 0, 0],
                                        ['adr-lbl', 7, "xjtbl_fv"],
                                        ['ldr-rx', 7, 7, 6, 1],
                                        [br, 7],
                                        [lbl, ".Ljt0"],
                                        [b, ".Ljt_ok"],
                                        [lbl, ".Ljt1"],
                                        ['stur-x', 19, 2, 11],
                                        [lbl, ".Ljt_ok"],
                                        [ubfm, 4, 1, 61, 60],
                                        ['add-i', 3, 4, 8],
                                        ['ldur-x', 5, 2, 3],
                                        ['cmp-r-lsl', 3, 5, 3],
                                        [bcond, "cs", ".Lcold"]
                                    ];
                                    false -> case (Mode =:= 'ok-sc8') of
                                        true -> [
                                            ['mov-rr', 4, 1],
                                            [ubfm, 3, 1, 61, 60],
                                            ['ldur-x', 5, 2, 3],
                                            ['cmp-r', 4, 5],
                                            [bcond, "cs", ".Lcold"]
                                        ];
                                        false -> [
                                            [ubfm, 4, 1, 61, 60],
                                            ['add-i', 3, 4, 8],
                                            ['ldur-x', 5, 2, 3],
                                            ['cmp-r-lsl', 3, 5, 3],
                                            [bcond, "cs", ".Lcold"]
                                        ]
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end,
    Jtbls = case (Mode =:= 'mir-jtbl-slot2') of
        true -> [["xjtbl_fv", ".Ljt0", ".Ljt1"]];
        false -> nil
    end,
    MirPost = [
        ['add-i', 16, 2, Lo],
        [
            'ldr-rx',
            0,
            16,
            4,
            case (Mode =:= 'ok-sc8') of
                true -> 1;
                false -> 0
            end
        ],
        [b, ".Lmrg"],
        [lbl, ".Lcold"],
        ['mov-rr', 0, 2],
        ['mov-rr', 1, 3],
        [bl, "rt_b_vec_ref"],
        [lbl, ".Lmrg"],
        ['stur-x', 0, 29, -32],
        ['mov-rr', 0, 19],
        ['mov-rr', 1, 19],
        [bl, "rt_b_cons"],
        ['ldur-x', 0, 29, -32],
        [ubfm, 0, 0, 61, 60],
        ['ldur-x', 19, 29, -16],
        ['mov-rr', 31, 29],
        ['ldp-post', 29, 30, 31, 2],
        [ret]
    ],
    Insts = (MirPre ++ (MirMid ++ MirPost)),
    D = al_wrap((xav_list_len(MirMid) - 5)),
    C1 = al_wrap((21 + D)),
    C2 = al_wrap((26 + D)),
    EbI = case ((Mode =:= 'air-lstore') orelse (Mode =:= 'air-escape') orelse (Mode =:= 'diff-vec')) of
        true -> 1;
        false -> 0
    end,
    B0 = case (Mode =:= 'two-pred') of
        true -> 2;
        false -> 1
    end,
    Im = case (Mode =:= 'ok-sc8') of
        true ->
            [
                imap,
                [fn, Fname],
                [0, 0, main, 8, 10],
                [0, 1, main, 10, 11],
                [0, 2, main, 11, 12],
                [0, 3, main, 12, 13],
                [0, 4, main, 13, 14],
                [0, 5, main, 14, 15],
                [1, 0, main, 15, 17],
                [1, 1, main, 17, 18],
                [2, 0, main, 18, 19],
                [2, 1, main, 19, 22],
                [2, 2, main, 22, 22],
                [3, 0, main, 22, 23],
                [3, 1, main, 23, 28],
                [3, 2, main, 28, 29],
                [3, 3, main, 29, 29],
                [3, 4, main, 29, 33]
            ];
        false ->
            append(
                [imap, [fn, Fname], [0, 0, main, 8, al_wrap((10 + D))]],
                case (EbI =:= 1) of
                    true -> [[0, 1, main, al_wrap((10 + D)), al_wrap((10 + D))]];
                    false -> nil
                end,
                [
                    [0, al_wrap((1 + EbI)), main, al_wrap((10 + D)), al_wrap((11 + D))],
                    [0, al_wrap((2 + EbI)), main, al_wrap((11 + D)), al_wrap((12 + D))],
                    [0, al_wrap((3 + EbI)), main, al_wrap((12 + D)), al_wrap((13 + D))],
                    [0, al_wrap((4 + EbI)), main, al_wrap((13 + D)), al_wrap((13 + D))],
                    [0, al_wrap((5 + EbI)), main, al_wrap((13 + D)), al_wrap((14 + D))],
                    [0, al_wrap((6 + EbI)), main, al_wrap((14 + D)), al_wrap((15 + D))]
                ],
                case (Mode =:= 'two-pred') of
                    true -> [[1, 0, main, al_wrap((15 + D)), al_wrap((15 + D))]];
                    false -> nil
                end,
                [
                    [B0, 0, main, al_wrap((15 + D)), al_wrap((17 + D))],
                    [B0, 1, main, al_wrap((17 + D)), al_wrap((18 + D))],
                    [al_wrap((B0 + 1)), 0, main, al_wrap((18 + D)), al_wrap((19 + D))],
                    [al_wrap((B0 + 1)), 1, main, al_wrap((19 + D)), al_wrap((22 + D))],
                    [al_wrap((B0 + 1)), 2, main, al_wrap((22 + D)), al_wrap((22 + D))],
                    [al_wrap((B0 + 2)), 0, main, al_wrap((22 + D)), al_wrap((23 + D))],
                    [al_wrap((B0 + 2)), 1, main, al_wrap((23 + D)), al_wrap((28 + D))],
                    [al_wrap((B0 + 2)), 2, main, al_wrap((28 + D)), al_wrap((29 + D))],
                    [al_wrap((B0 + 2)), 3, main, al_wrap((29 + D)), al_wrap((29 + D))],
                    [al_wrap((B0 + 2)), 4, main, al_wrap((29 + D)), al_wrap((33 + D))]
                ]
            )
    end,
    MainMir = [
        Fname,
        2,
        48,
        true,
        Insts,
        Jtbls,
        [
            ev,
            1,
            [
                'csp-v1',
                2,
                7,
                Im,
                [
                    def,
                    ["a", [[main, -2, 0]], "x19"],
                    ["k", [[main, -2, 0]], "x1"],
                    ["fv", [[main, 9, 0]], "x2"],
                    ["i0", [[main, al_wrap((10 + D)), 0]], "x4"],
                    ["i1", [[main, al_wrap((11 + D)), 0]], "x3"],
                    ["ln", [[main, al_wrap((12 + D)), 0]], "x5"],
                    ["e0", [[main, al_wrap((16 + D)), 0]], "x0"],
                    ["kf", [[main, -1, 0]], "=i1"],
                    ["e1", [[main, C1, 0]], "x0"],
                    ["ev", [[main, -2, 0]], "x0"],
                    ["eb", [[main, -1, 0]], "=ev"],
                    ["r", [[main, C2, 0]], "x0"],
                    ["sh", [[main, al_wrap((28 + D)), 0]], "x0"],
                    ["res", [[main, -1, 0]], "=sh"]
                ],
                [use],
                [calls, [C1, [air, al_wrap((B0 + 1)), 1, main], 1], [C2, [air, al_wrap((B0 + 2)), 1, main], 1]],
                [site, C1, [plan]],
                [site, C2, [plan, ["x0", raw, -32]]]
            ],
            ['air-fn', Fname],
            [
                'tier2-v1',
                [sig, [params, val, i64], [rets, val], legacy],
                [layout, [0, val, gpr, 0], [1, i64, gpr, 1]],
                0,
                0,
                ['entry-copy', 0, 0],
                [calls]
            ]
        ]
    ],
    [
        'xa-air-a64-mir-dump-v2',
        "a64-fixvec",
        nil,
        (['air-module', m] ++ (Datas ++ (ExtraAir ++ [AirFn]))),
        case (Mode =:= 'mir-x29-hi-pos') of
            true -> al_cons(MainMir, ExtraMir);
            false -> (ExtraMir ++ [MainMir])
        end
    ].

%% Positive A-CSP fixtures (slot-scoped constant edge-rename, empty-range `tj`-clamped watches, and immutable fixvec loads).
% local
% -spec xav_a64_csp_pos_r1074_cases() -> list().
xav_a64_csp_pos_r1074_cases() ->
    [
        ["a64-csp-pos-r1074-const-ren-scoped", nil, xav_a64_csp_r1074_const_ren_dump("xfn_r1074crp", nil)],
        ["a64-csp-pos-r1074-empty-use-tj-clamp", nil, xav_a64_csp_r1074_tj_clamp_dump("xfn_r1074tjp", nil)],
        ["a64-csp-pos-fixvec-diamond", nil, xav_a64_csp_fixvec_dump("xfn_fvp1", ok)],
        ["a64-csp-pos-fixvec-loadx-sc8", nil, xav_a64_csp_fixvec_dump("xfn_fvp2", 'ok-sc8')],
        ["a64-csp-pos-fixvec-dead-getter", nil, xav_a64_csp_fixvec_dump("xfn_fvp3", 'ok-dead-get')],
        ["a64-csp-pos-fixvec-load-elem0", nil, xav_a64_csp_fixvec_ld_dump("xfn_fvp4", 11)],
        ["a64-csp-pos-fixvec-load-elem3", nil, xav_a64_csp_fixvec_ld_dump("xfn_fvp5", 35)]
    ].

%% Negative A-CSP fixtures (val-in-raw-slot, clobbered `tj`-clamped watch, and fixvec mutability/guard/alignment pins).
% local
% -spec xav_a64_csp_neg_r1074_cases() -> list().
xav_a64_csp_neg_r1074_cases() ->
    [
        [
            "a64-csp-neg-r1074-const-ren-val-stale",
            nil,
            xav_a64_csp_r1074_const_val_neg("xfn_r1074crn"),
            "val x live across a cold safepoint is in no root register or GC slot"
        ],
        [
            "a64-csp-neg-r1074-empty-use-clob-tj",
            nil,
            xav_a64_csp_r1074_tj_clamp_dump("xfn_r1074tjn", true),
            "no longer held anywhere"
        ],
        [
            "a64-csp-neg-fixvec-mixed-data",
            nil,
            xav_a64_csp_fixvec_dump("xfn_fvn1", mix),
            "x0 read after a safepoint left it stale"
        ],
        [
            "a64-csp-neg-fixvec-unguarded-loadx",
            nil,
            xav_a64_csp_fixvec_dump("xfn_fvn2", 'bad-off'),
            "x0 read after a safepoint left it stale"
        ],
        [
            "a64-csp-neg-fixvec-air-lstore",
            nil,
            xav_a64_csp_fixvec_dump("xfn_fvn3", 'air-lstore'),
            "x0 read after a safepoint left it stale"
        ],
        [
            "a64-csp-neg-fixvec-air-escape",
            nil,
            xav_a64_csp_fixvec_dump("xfn_fvn4", 'air-escape'),
            "x0 read after a safepoint left it stale"
        ],
        [
            "a64-csp-neg-fixvec-mir-sturx",
            nil,
            xav_a64_csp_fixvec_dump("xfn_fvn5", 'mir-sturx'),
            "forbidden store through immutable static quote pointer x2"
        ],
        [
            "a64-csp-neg-fixvec-mir-fmov-sturx",
            nil,
            xav_a64_csp_fixvec_dump("xfn_fvn6", 'mir-fmov-sturx'),
            "forbidden store through immutable static quote pointer x6"
        ],
        [
            "a64-csp-neg-fixvec-mir-ubfm",
            nil,
            xav_a64_csp_fixvec_dump("xfn_fvn16", 'mir-ubfm'),
            "forbidden store through immutable static quote pointer x6"
        ],
        [
            "a64-csp-neg-fixvec-mir-eorbm",
            nil,
            xav_a64_csp_fixvec_dump("xfn_fvn17", 'mir-eorbm'),
            "forbidden store through immutable static quote pointer x6"
        ],
        [
            "a64-csp-neg-fixvec-mir-mul",
            nil,
            xav_a64_csp_fixvec_dump("xfn_fvn18", 'mir-mul'),
            "forbidden store through immutable static quote pointer x6"
        ],
        [
            "a64-csp-neg-fixvec-mir-vumovs",
            nil,
            xav_a64_csp_fixvec_dump("xfn_fvn19", 'mir-vumovs'),
            "forbidden store through immutable static quote pointer x6"
        ],
        [
            "a64-csp-neg-fixvec-mir-sturd-sp",
            nil,
            xav_a64_csp_fixvec_dump("xfn_fvn20", 'mir-sturd-sp'),
            "forbidden store through immutable static quote pointer x6"
        ],
        [
            "a64-csp-neg-fixvec-mir-sturd-sp-leak",
            nil,
            xav_a64_csp_fixvec_dump("xfn_fvn21", 'mir-sturd-sp-leak'),
            "x0 read after a safepoint left it stale"
        ],
        [
            "a64-csp-neg-fixvec-jtbl-slot2",
            nil,
            xav_a64_csp_fixvec_dump("xfn_fvn22", 'mir-jtbl-slot2'),
            "forbidden store through immutable static quote pointer x2"
        ],
        [
            "a64-csp-neg-fixvec-mir-jtbl-leak-slot2",
            nil,
            xav_a64_csp_fixvec_dump("xfn_fvn23", 'mir-jtbl-leak2'),
            "x0 read after a safepoint left it stale"
        ],
        [
            "a64-csp-neg-fixvec-mir-leak-call",
            nil,
            xav_a64_csp_fixvec_dump("xfn_fvn7", 'mir-leak'),
            "x0 read after a safepoint left it stale"
        ],
        [
            "a64-csp-neg-fixvec-dup-data",
            nil,
            xav_a64_csp_fixvec_dump("xfn_fvn8", 'dup-data'),
            "x0 read after a safepoint left it stale"
        ],
        [
            "a64-csp-neg-fixvec-diff-vec-guard",
            nil,
            xav_a64_csp_fixvec_dump("xfn_fvn9", 'diff-vec'),
            "x0 read after a safepoint left it stale"
        ],
        [
            "a64-csp-neg-fixvec-two-pred-guard",
            nil,
            xav_a64_csp_fixvec_dump("xfn_fvn10", 'two-pred'),
            "x0 read after a safepoint left it stale"
        ],
        [
            "a64-csp-neg-fixvec-loadx-unaligned",
            nil,
            xav_a64_csp_fixvec_dump("xfn_fvn11", 'unalign-x'),
            "x0 read after a safepoint left it stale"
        ],
        [
            "a64-csp-neg-fixvec-loadx-nonfix-idx",
            nil,
            xav_a64_csp_fixvec_dump("xfn_fvn12", 'nonfix-idx'),
            "x0 read after a safepoint left it stale"
        ],
        [
            "a64-csp-neg-fixvec-load-oob",
            nil,
            xav_a64_csp_fixvec_ld_dump("xfn_fvn13", 43),
            "val ev live across a cold safepoint is in no root register or GC slot"
        ],
        [
            "a64-csp-neg-fixvec-load-unaligned",
            nil,
            xav_a64_csp_fixvec_ld_dump("xfn_fvn14", 15),
            "val ev live across a cold safepoint is in no root register or GC slot"
        ],
        [
            "a64-csp-neg-fixvec-mir-nonx29-store",
            nil,
            xav_a64_csp_fixvec_dump("xfn_fvn24", 'mir-nonx29-store'),
            "x0 read after a safepoint left it stale"
        ],
        [
            "a64-csp-neg-fixvec-mir-cs-x19-leak",
            nil,
            xav_a64_csp_fixvec_dump("xfn_fvn25", 'mir-cs-x19-leak'),
            "x0 read after a safepoint left it stale"
        ],
        [
            "a64-csp-neg-fixvec-mir-cs-v8-leak",
            nil,
            xav_a64_csp_fixvec_dump("xfn_fvn26", 'mir-cs-v8-leak'),
            "x0 read after a safepoint left it stale"
        ],
        [
            "a64-csp-neg-fixvec-mir-fp-src-taint",
            nil,
            xav_a64_csp_fixvec_dump("xfn_fvn27", 'mir-fp-src-taint'),
            "x0 read after a safepoint left it stale"
        ],
        [
            "a64-csp-neg-fixvec-mir-x29-hi-pos",
            nil,
            xav_a64_csp_fixvec_dump("xfn_fvn28", 'mir-x29-hi-pos'),
            "x0 read after a safepoint left it stale"
        ],
        [
            "a64-csp-neg-fixvec-air-chain20-exhaust",
            nil,
            xav_a64_csp_fixvec_dump("xfn_fvn29", 'air-chain20'),
            "x0 read after a safepoint left it stale"
        ],
        [
            "a64-csp-neg-fixvec-gc-strict-esc",
            nil,
            xav_a64_r703_fxv_gc_esc_dump("xfn_fvn30"),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        [
            "a64-csp-neg-fixvec-mir-v16-bl-leak",
            nil,
            xav_a64_csp_fixvec_dump("xfn_fvn31", 'mir-v16-bl-leak'),
            "x0 read after a safepoint left it stale"
        ],
        [
            "a64-csp-neg-fixvec-mir-v20-tailb-leak",
            nil,
            xav_a64_csp_fixvec_dump("xfn_fvn32", 'mir-v20-tailb-leak'),
            "x0 read after a safepoint left it stale"
        ],
        [
            "a64-csp-neg-fixvec-mir-postcall-sp-leak",
            nil,
            xav_a64_csp_fixvec_dump("xfn_fvn33", 'mir-postcall-sp-leak'),
            "x0 read after a safepoint left it stale"
        ],
        [
            "a64-csp-neg-fixvec-mir-ret-escape",
            nil,
            xav_a64_csp_fixvec_dump("xfn_fvn34", 'mir-ret-escape'),
            "x0 read after a safepoint left it stale"
        ],
        [
            "a64-csp-neg-xq-x29-sp-reload",
            nil,
            xav_a64_csp_t_dump(
                "xfn_xq_29sp",
                0,
                [
                    [lbl, "xfn_xq_29sp"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    ['adr-ldr-x', 16, "xq_s"],
                    ['stur-x', 16, 29, -32],
                    [movz, 16, 7, 0],
                    ['ldur-x', 10, 31, 0],
                    ['stur-x', 0, 10, 11],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "forbidden store through immutable static quote pointer x10"
        ],
        [
            "a64-csp-neg-xq-postcall-sp-reload",
            nil,
            xav_a64_csp_t_dump(
                "xfn_xq_pcsp",
                0,
                [
                    [lbl, "xfn_xq_pcsp"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    ['adr-ldr-x', 16, "xq_s"],
                    ['stur-x', 16, 29, -32],
                    [movz, 16, 7, 0],
                    [movz, 0, 7, 0],
                    [movz, 1, 7, 0],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 10, 31, 0],
                    ['stur-x', 0, 10, 11],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "forbidden store through immutable static quote pointer x10"
        ],
        [
            "a64-csp-neg-xq-sp-store-x29-reload",
            nil,
            xav_a64_csp_t_dump(
                "xfn_xq_sp29",
                0,
                [
                    [lbl, "xfn_xq_sp29"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    ['adr-ldr-x', 16, "xq_s"],
                    ['stur-x', 16, 31, 0],
                    [movz, 16, 7, 0],
                    ['ldur-x', 10, 29, -32],
                    ['stur-x', 0, 10, 11],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "forbidden store through immutable static quote pointer x10"
        ],
        [
            "a64-csp-neg-fixvec-load-hdr",
            nil,
            xav_a64_csp_fixvec_ld_dump("xfn_fvn15", 3),
            "val ev live across a cold safepoint is in no root register or GC slot"
        ]
    ].

%% Build an A-CSP dump testing `l.select` tag0 propagation and `f0` preservation across a loop phi merge: `w0`/`w1`/`w2`
%% are `(fix)` params (`w0` in `x19`), `brc` selects `w1`/`w2` (or an unproven heap `val` when `bad-p`), and a loop
%% back-edge passes `w0` into `mr` via `mov-rr 1 19` before a cold `rt_b_cons` safepoint.
% local
% -spec xav_a64_csp_tag0_sel_dump(string(), boolean()) -> list().
xav_a64_csp_tag0_sel_dump(Fname, BadP) ->
    W2p = case al_truthy(BadP) of
        true -> [w2, val];
        false -> [w2, val, [fix]]
    end,
    [
        'xa-air-a64-mir-dump-v2',
        "a64-tag0-sel",
        nil,
        [
            'air-module',
            m,
            [
                func,
                al_sym(Fname),
                [[w0, val, [fix]], [w1, val, [fix]], W2p, [c, b1]],
                '->',
                [val],
                [attrs],
                [
                    block,
                    entry,
                    [[w0, val, [fix]], [w1, val, [fix]], W2p, [c, b1]],
                    [attrs, 'loop-header'],
                    ['=', [r, val], ['call.rt', [sym, rt_b_cons], w0, w1]],
                    [br, c, b1, b2]
                ],
                [block, b1, nil, [jump, mrg, w0]],
                [block, b2, nil, ['=', [brc, val], ['l.select', c, w1, w2]], [jump, mrg, brc]],
                [
                    block,
                    mrg,
                    [[mr, val]],
                    [attrs, cold],
                    ['=', [r2, val], ['call.rt', [sym, rt_b_cons], r, mr]],
                    [br, c, done, [entry, w0, w1, w2, c]]
                ],
                [block, done, nil, [ret, mr]]
            ]
        ],
        [
            [
                Fname,
                4,
                64,
                true,
                [
                    [lbl, Fname],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 64],
                    [movz, 16, 4, 0],
                    ['stp-off', 19, 16, 29, -2],
                    ['stp-off', 21, 20, 29, -4],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -40],
                    ['stur-x', 23, 29, -48],
                    ['mov-rr', 19, 0],
                    ['mov-rr', 20, 1],
                    ['mov-rr', 21, 2],
                    ['mov-rr', 23, 3],
                    [lbl, ".Lent"],
                    ['mov-rr', 0, 19],
                    ['mov-rr', 1, 20],
                    [bl, "rt_b_cons"],
                    ['stur-x', 0, 29, -40],
                    [cbnz, 23, ".Lb1"],
                    ['cmp-i', 23, 0],
                    [csel, 1, 20, 21, "eq"],
                    [b, ".Lmrg"],
                    [lbl, ".Lb1"],
                    ['mov-rr', 1, 19],
                    [lbl, ".Lmrg"],
                    ['ldur-x', 0, 29, -40],
                    ['stur-x', 1, 29, -56],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 1, 29, -56],
                    [cbnz, 23, ".Ldone"],
                    [b, ".Lent"],
                    [lbl, ".Ldone"],
                    ['mov-rr', 0, 1],
                    ['ldur-x', 23, 29, -48],
                    ['ldp-off', 21, 20, 29, -4],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ],
                nil,
                [
                    ev,
                    1,
                    [
                        'csp-v1',
                        4,
                        8,
                        [
                            imap,
                            [fn, Fname],
                            [0, 0, main, 14, 19],
                            [0, 1, main, 19, 20],
                            [2, 0, main, 20, 22],
                            [2, 1, main, 22, 23],
                            [1, 0, main, 23, 25],
                            [3, 0, main, 25, 30],
                            [3, 1, main, 30, 32],
                            [4, 0, main, 32, 40]
                        ],
                        [
                            def,
                            ["w0", [[main, -2, 0]], "x19"],
                            ["w1", [[main, -2, 0]], "x20"],
                            ["w2", [[main, -2, 0]], "x21"],
                            ["c", [[main, -2, 0]], "x23"],
                            ["mr", [[main, -2, 0]], "x1"],
                            ["r", [[main, 17, 0]], "x0"],
                            ["brc", [[main, 21, 0]], "x1"],
                            ["r2", [[main, 28, 0]], "x0"]
                        ],
                        [use],
                        [calls, [17, [air, 0, 0, main], 1], [28, [air, 3, 0, main], 1]],
                        [site, 28, [plan, ["x1", raw, -56]]]
                    ],
                    ['air-fn', Fname],
                    [
                        'tier2-v1',
                        [sig, [params, val, val, val, b1], [rets, val], legacy],
                        [layout, [0, val, gpr, 0], [1, val, gpr, 1], [2, val, gpr, 2], [3, b1, gpr, 3]],
                        0,
                        0,
                        ['entry-copy', 0, 0],
                        [calls]
                    ]
                ]
            ]
        ]
    ].

%% Build an A-CSP dump testing `l.shl` of a `tag0` masked `i64` by 1 stored into a GC slot (positive), vs shifting an
%% unproven raw `i64` by 1 into a GC slot (negative when `bad-p`).
% local
% -spec xav_a64_csp_tag0_shl_dump(string(), boolean()) -> list().
xav_a64_csp_tag0_shl_dump(Fname, BadP) ->
    [
        'xa-air-a64-mir-dump-v2',
        "a64-tag0-shl",
        nil,
        [
            'air-module',
            m,
            [
                func,
                al_sym(Fname),
                [[a, val], [x, i64]],
                '->',
                [val],
                [attrs],
                [
                    block,
                    entry,
                    [[a, val], [x, i64]],
                    case al_truthy(BadP) of
                        true -> ['=', [m, i64], ['l.and', x, [i, 2097145]]];
                        false -> ['=', [m, i64], ['l.and', x, [i, 2097144]]]
                    end,
                    ['=', [s, i64], ['l.shl', m, [i, 1]]],
                    ['=', [r, val], ['call.rt', [sym, rt_b_cons], a, a]],
                    [ret, r]
                ]
            ]
        ],
        [
            [
                Fname,
                2,
                32,
                true,
                [
                    [lbl, Fname],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    case al_truthy(BadP) of
                        true -> ['and-bm', 2, 1, 0, 10];
                        false -> ['and-bm', 2, 1, 61, 17]
                    end,
                    [ubfm, 2, 2, 63, 62],
                    ['stur-x', 2, 29, -24],
                    ['mov-rr', 1, 0],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ],
                nil,
                [
                    ev,
                    1,
                    [
                        'csp-v1',
                        2,
                        7,
                        [
                            imap,
                            [fn, Fname],
                            [0, 0, main, 8, 9],
                            [0, 1, main, 9, 11],
                            [0, 2, main, 11, 13],
                            [0, 3, main, 13, 17]
                        ],
                        [
                            def,
                            ["a", [[main, -2, 0]], "x0"],
                            ["x", [[main, -2, 0]], "x1"],
                            ["m", [[main, 8, 0]], "x2"],
                            ["s", [[main, 9, 0]], "x2"],
                            ["r", [[main, 12, 0]], "x0"]
                        ],
                        [use],
                        [calls, [12, [air, 0, 2, main], 1]]
                    ],
                    ['air-fn', Fname],
                    [
                        'tier2-v1',
                        [sig, [params, val, i64], [rets, val], legacy],
                        [layout, [0, val, gpr, 0], [1, i64, gpr, 1]],
                        0,
                        0,
                        ['entry-copy', 0, 0],
                        [calls]
                    ]
                ]
            ]
        ]
    ].

%% Positive A-CSP fixtures for `l.select`/`l.shl` tag0 propagation and `f0` preservation on loop-phi edge renames.
% local
% -spec xav_a64_csp_pos_tag0_cases() -> list().
xav_a64_csp_pos_tag0_cases() ->
    [
        ["a64-csp-pos-tag0-lselect-phi", nil, xav_a64_csp_tag0_sel_dump("xfn_t0sel_p", nil)],
        ["a64-csp-pos-tag0-lshl-masked", nil, xav_a64_csp_tag0_shl_dump("xfn_t0shl_p", nil)]
    ].

%% Negative A-CSP fixtures proving unproven `l.select` heap-val arms and unmasked `l.shl` raw i64s are still rejected.
% local
% -spec xav_a64_csp_neg_tag0_cases() -> list().
xav_a64_csp_neg_tag0_cases() ->
    [
        [
            "a64-csp-neg-tag0-lselect-heap-arm",
            nil,
            xav_a64_csp_tag0_sel_dump("xfn_t0sel_n", true),
            "val mr live across a cold safepoint is in no root register or GC slot"
        ],
        [
            "a64-csp-neg-tag0-lshl-raw-gcslot",
            nil,
            xav_a64_csp_tag0_shl_dump("xfn_t0shl_n", true),
            "stores the raw i64 value s into a GC slot"
        ]
    ].

%% Positive A-CSP/GC fixture for legitimate 64-bit `hw = 3` tagged fixnum constants (`movz`/`movk`) in GC slots and roots.
% local
% -spec xav_a64_csp_pos_movw_cases() -> list().
xav_a64_csp_pos_movw_cases() ->
    [
        [
            "a64-csp-pos-movw-hw3-64bit-fixnum",
            true,
            xav_a64_csp_t_dump(
                "xfn_movw_p1",
                2,
                [
                    [lbl, "xfn_movw_p1"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -24],
                    [movz, 1, 57080, 0],
                    [movk, 1, 39612, 1],
                    [movk, 1, 22136, 2],
                    [movk, 1, 4660, 3],
                    ['stur-x', 1, 29, -24],
                    [movz, 19, 32768, 3],
                    [movz, 0, 0, 0],
                    [movz, 1, 7, 0],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            )
        ]
    ].

%% Negative A-CSP/GC fixtures for Wave S1 `rt_b_str_eq`: enforces arity 2 (rejects dead `x1` and frame-pointer `x0`)
%% and treats `rt_b_str_eq` fail-closed as a GC safepoint (rejects an uninitialized GC-root slot).
% local
% -spec xav_a64_csp_neg_str_eq_cases() -> list().
xav_a64_csp_neg_str_eq_cases() ->
    [
        [
            "a64-csp-neg-rt-b-str-eq-clob-x1",
            true,
            xav_a64_csp_t_dump(
                "xfn_streq_a64n1",
                3,
                [
                    [lbl, "xfn_streq_a64n1"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 48],
                    [movz, 16, 3, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stp-off', 16, 16, 29, -4],
                    [movz, 0, 7, 0],
                    [bl, "rt_b_str"],
                    [movz, 0, 7, 0],
                    [bl, "rt_b_str_eq"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "call-clobbered dead register passed in x1 to rt_b_str_eq"
        ],
        [
            "a64-csp-neg-rt-b-str-eq-fp-x0",
            true,
            xav_a64_csp_t_dump(
                "xfn_streq_a64n2",
                3,
                [
                    [lbl, "xfn_streq_a64n2"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 48],
                    [movz, 16, 3, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stp-off', 16, 16, 29, -4],
                    ['mov-rr', 0, 29],
                    [movz, 1, 7, 0],
                    [bl, "rt_b_str_eq"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "frame/stack/TC pointer passed in x0 to rt_b_str_eq"
        ],
        [
            "a64-csp-neg-rt-b-str-eq-uninit-gc-root",
            true,
            xav_a64_csp_t_dump(
                "xfn_streq_a64n3",
                3,
                [
                    [lbl, "xfn_streq_a64n3"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 48],
                    [movz, 16, 3, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['stur-x', 16, 29, -32],
                    [movz, 0, 7, 0],
                    [movz, 1, 7, 0],
                    [bl, "rt_b_str_eq"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw/uninit value live in GC-root slot [x29-24]"
        ]
    ].

%% Negative A-CSP/GC fixtures proving `hw = 3` `movz`/`movn`/`movk` never wrap at 61 bits to forge GC headers or tag-3/7 roots.
% local
% -spec xav_a64_csp_neg_movw_cases() -> list().
xav_a64_csp_neg_movw_cases() ->
    [
        [
            "a64-csp-neg-movz-hw3-hdr-wrap",
            true,
            xav_a64_csp_v2(
                "xfn_movw_n1",
                0,
                [
                    [lbl, "xfn_movw_n1"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 8192, 3],
                    ['stur-x', 16, 29, -8],
                    [movz, 0, 0, 0],
                    [movz, 1, 7, 0],
                    [bl, "rt_b_cons"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ],
                [ev, 1, ['csp-v1', 0, -1, [imap], [def], [use], [calls, [8, [call, "rt_b_cons"], 1]]]]
            ),
            "store to the count header [x29 - 8] outside the prologue"
        ],
        [
            "a64-csp-neg-movk-hw3-hdr-nil-wrap",
            true,
            xav_a64_csp_v2(
                "xfn_movw_n2",
                1,
                [
                    [lbl, "xfn_movw_n2"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 1, 0],
                    [movk, 16, 8192, 3],
                    ['stur-x', 16, 29, -8],
                    [movz, 17, 7, 0],
                    [movk, 17, 8192, 3],
                    ['stur-x', 17, 29, -16],
                    [movz, 0, 0, 0],
                    [movz, 1, 7, 0],
                    [bl, "rt_b_cons"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ],
                [ev, 1, ['csp-v1', 1, 9, [imap], [def], [use], [calls, [12, [call, "rt_b_cons"], 1]]]]
            ),
            "differs from the prologue"
        ],
        [
            "a64-csp-neg-movk-hw3-neon-nil-wrap",
            true,
            xav_a64_csp_v2(
                "xfn_movw_n3",
                5,
                [
                    [lbl, "xfn_movw_n3"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 64],
                    [movz, 16, 5, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    [movk, 16, 8192, 3],
                    ['v-dup-gpr', d2, 31, 16],
                    ['stp-q-off', 31, 31, 29, -3],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ],
                [ev, 1, ['csp-v1', 5, 9, [imap], [def], [use], [calls, [10, [call, "rt_b_cons"], 1]]]]
            ),
            "differs from the prologue"
        ],
        [
            "a64-r14-neg-movk-hw3-postpro-tag7",
            true,
            xav_a64_csp_t_dump(
                "xfn_movw_n4",
                1,
                [
                    [lbl, "xfn_movw_n4"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 1, 0],
                    ['stur-x', 16, 29, -8],
                    [movz, 17, 7, 0],
                    ['stur-x', 17, 29, -16],
                    [movz, 1, 7, 0],
                    [movk, 1, 8192, 3],
                    ['stur-x', 1, 29, -16],
                    [movz, 0, 0, 0],
                    [movz, 1, 7, 0],
                    [bl, "rt_b_cons"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw/uninit value live in GC-root slot [x29-16]"
        ],
        [
            "a64-r14-neg-movk-hw3-x19-tag3",
            true,
            xav_a64_csp_t_dump(
                "xfn_movw_n5",
                1,
                [
                    [lbl, "xfn_movw_n5"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 1, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 19, 3, 0],
                    [movk, 19, 32768, 3],
                    [movz, 0, 0, 0],
                    [movz, 1, 7, 0],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw unboxed value in callee-saved GC root reg x19"
        ],
        [
            "a64-r14-neg-movn-movk-hw3-tag3",
            true,
            xav_a64_csp_t_dump(
                "xfn_movw_n6",
                1,
                [
                    [lbl, "xfn_movw_n6"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 1, 0],
                    ['stur-x', 16, 29, -8],
                    [movz, 17, 7, 0],
                    ['stur-x', 17, 29, -16],
                    [movn, 1, 0, 0],
                    [movk, 1, 3, 0],
                    [movk, 1, 0, 1],
                    [movk, 1, 0, 2],
                    [movk, 1, 8192, 3],
                    ['stur-x', 1, 29, -16],
                    [movz, 0, 0, 0],
                    [movz, 1, 7, 0],
                    [bl, "rt_b_cons"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw/uninit value live in GC-root slot [x29-16]"
        ],
        [
            "a64-r14-neg-movk-hw3-csinc-nil",
            true,
            xav_a64_csp_t_dump(
                "xfn_movw_n7",
                1,
                [
                    [lbl, "xfn_movw_n7"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 1, 0],
                    ['stur-x', 16, 29, -8],
                    [movz, 17, 7, 0],
                    ['stur-x', 17, 29, -16],
                    [movz, 16, 6, 0],
                    [movk, 16, 8192, 3],
                    ['cmp-i', 0, 0],
                    [csinc, 17, 31, 16, "eq"],
                    ['stur-x', 17, 29, -16],
                    [movz, 0, 0, 0],
                    [movz, 1, 7, 0],
                    [bl, "rt_b_cons"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw/uninit value live in GC-root slot [x29-16]"
        ],
        [
            "a64-r14-neg-movk-hw3-hdr-neg-2p63",
            true,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    [
                        "xfn_movw_n8",
                        1,
                        32,
                        true,
                        [
                            [lbl, "xfn_movw_n8"],
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            ['sub-i', 31, 31, 32],
                            [movz, 16, 1, 0],
                            [movk, 16, 32768, 3],
                            ['stur-x', 16, 29, -8],
                            ['stur-x', 31, 29, -16],
                            [movz, 0, 0, 0],
                            [movz, 1, 7, 0],
                            [bl, "rt_b_cons"],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ]
                ]
            ],
            "R4 violation: GC-capable call rt_b_cons without counted frame header [x29-8]"
        ],
        [
            "a64-r14-neg-movk-hw3-postpro-tag15",
            true,
            xav_a64_csp_t_dump(
                "xfn_movw_n9",
                1,
                [
                    [lbl, "xfn_movw_n9"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 1, 0],
                    ['stur-x', 16, 29, -8],
                    [movz, 17, 7, 0],
                    ['stur-x', 17, 29, -16],
                    [movz, 1, 15, 0],
                    [movk, 1, 8192, 3],
                    ['stur-x', 1, 29, -16],
                    [movz, 0, 0, 0],
                    [movz, 1, 7, 0],
                    [bl, "rt_b_cons"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw/uninit value live in GC-root slot [x29-16]"
        ],
        [
            "a64-neg-movz-hw3-alloc-clo-arity",
            true,
            [
                'xa-air-a64-mir-dump',
                "a64-test",
                nil,
                nil,
                [
                    [
                        "xfn_movw_n10",
                        0,
                        32,
                        true,
                        [
                            [lbl, "xfn_movw_n10"],
                            ['stp-pre', 29, 30, 31, -2],
                            ['mov-rr', 29, 31],
                            ['adr-lbl', 0, "xfn_lam_movw10"],
                            [movz, 1, 1, 3],
                            [movz, 2, 0, 0],
                            [movz, 3, 7, 0],
                            [bl, "rt_alloc_clo"],
                            ['mov-rr', 31, 29],
                            ['ldp-post', 29, 30, 31, 2],
                            [ret]
                        ]
                    ],
                    ["xfn_lam_movw10", 0, 32, true, [[lbl, "xfn_lam_movw10"], ['add-r', 0, 0, 1], [ret]]]
                ]
            ],
            "declares arity <no same-block constant> in x1, but its body reads 2"
        ]
    ].

%% Negative AArch64 MIR and A-CSP fixtures sealing 61-bit fixnum wraparound in `tc`/`stk` pointer offsets,
%% `sub-ext` stack-frame sizing, and A-CSP `add-r-lsl`/`add-r`/`and-bm` constant folding.
% local
% -spec xav_a64_neg_wrap_cases() -> list().
xav_a64_neg_wrap_cases() ->
    [
        [
            "a64-neg-subext-sp-140tb",
            true,
            xav_a64_csp_t_dump(
                "xfn_wrap_sp",
                0,
                [
                    [lbl, "xfn_wrap_sp"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    [movz, 1, 32768, 2],
                    ['sub-ext', 31, 31, 1],
                    ['add-ext', 31, 31, 1],
                    [movz, 0, 7, 0],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "unaligned or out-of-range sp ext adjustment"
        ],
        [
            "a64-neg-tc-add-k48-overflow",
            true,
            xav_a64_csp_t_dump(
                "xfn_wrap_tc",
                0,
                [
                    [lbl, "xfn_wrap_tc"],
                    ['mov-rr', 0, 28],
                    [movz, 1, 65535, 2],
                    ['add-r', 0, 0, 1],
                    [movz, 3, 0, 0],
                    ['str-x', 3, 0, 232],
                    [movz, 0, 7, 0],
                    [ret]
                ]
            ),
            "store through unknown-offset frame/TC pointer x0"
        ],
        [
            "a64-neg-stk-sub-k48-overflow",
            true,
            xav_a64_csp_t_dump(
                "xfn_wrap_stk",
                0,
                [
                    [lbl, "xfn_wrap_stk"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 16],
                    ['mov-rr', 0, 29],
                    [movz, 1, 65535, 2],
                    ['sub-r', 0, 0, 1],
                    [movz, 3, 7, 0],
                    ['stur-x', 3, 0, -16],
                    [movz, 0, 7, 0],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "store through unknown-offset frame/TC pointer x0"
        ],
        [
            "a64-csp-neg-addrlsl-61bit-wrap-tag3",
            true,
            xav_a64_csp_t_dump(
                "xfn_wrap_lsl3",
                1,
                [
                    [lbl, "xfn_wrap_lsl3"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 1, 0],
                    ['stur-x', 16, 29, -8],
                    [movz, 17, 7, 0],
                    ['stur-x', 17, 29, -16],
                    [movz, 0, 3, 0],
                    [movz, 1, 1, 2],
                    ['add-r-lsl', 16, 0, 1, 29],
                    ['stur-x', 16, 29, -16],
                    [movz, 0, 7, 0],
                    [movz, 1, 7, 0],
                    [bl, "rt_b_cons"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw/uninit value live in GC-root slot [x29-16]"
        ],
        [
            "a64-csp-neg-addrlsl-61bit-wrap-nil",
            true,
            xav_a64_csp_t_dump(
                "xfn_wrap_lsl7",
                1,
                [
                    [lbl, "xfn_wrap_lsl7"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 1, 0],
                    ['stur-x', 16, 29, -8],
                    [movz, 17, 7, 0],
                    ['stur-x', 17, 29, -16],
                    [movz, 0, 7, 0],
                    [movz, 1, 1, 2],
                    ['add-r-lsl', 16, 0, 1, 29],
                    ['stur-x', 16, 29, -16],
                    [movz, 0, 7, 0],
                    [movz, 1, 7, 0],
                    [bl, "rt_b_cons"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw/uninit value live in GC-root slot [x29-16]"
        ],
        [
            "a64-csp-neg-addr-dbl-61bit-wrap-nil",
            true,
            xav_a64_csp_t_dump(
                "xfn_wrap_dbl7",
                1,
                [
                    [lbl, "xfn_wrap_dbl7"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 1, 0],
                    ['stur-x', 16, 29, -8],
                    [movz, 17, 7, 0],
                    ['stur-x', 17, 29, -16],
                    [movz, 1, 32768, 2],
                    ['add-r', 1, 1, 1],
                    ['add-r', 1, 1, 1],
                    ['add-r', 1, 1, 1],
                    ['add-r', 1, 1, 1],
                    ['add-r', 1, 1, 1],
                    ['add-r', 1, 1, 1],
                    ['add-r', 1, 1, 1],
                    ['add-r', 1, 1, 1],
                    ['add-r', 1, 1, 1],
                    ['add-r', 1, 1, 1],
                    ['add-r', 1, 1, 1],
                    ['add-r', 1, 1, 1],
                    ['add-r', 1, 1, 1],
                    ['add-r', 1, 1, 1],
                    ['add-i', 1, 1, 7],
                    ['stur-x', 1, 29, -16],
                    [movz, 0, 7, 0],
                    [movz, 1, 7, 0],
                    [bl, "rt_b_cons"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw/uninit value live in GC-root slot [x29-16]"
        ],
        [
            "a64-csp-neg-andbm-imms59-wrap-nil",
            true,
            xav_a64_csp_t_dump(
                "xfn_wrap_bm7",
                1,
                [
                    [lbl, "xfn_wrap_bm7"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 1, 0],
                    ['stur-x', 16, 29, -8],
                    [movz, 17, 7, 0],
                    ['stur-x', 17, 29, -16],
                    [movz, 1, 0, 0],
                    ['orr-bm', 1, 1, 0, 59],
                    ['add-i', 1, 1, 1],
                    ['add-r', 1, 1, 1],
                    ['add-i', 1, 1, 7],
                    ['stur-x', 1, 29, -16],
                    [movz, 0, 7, 0],
                    [movz, 1, 7, 0],
                    [bl, "rt_b_cons"],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            "R1 violation: raw/uninit value live in GC-root slot [x29-16]"
        ]
    ].

%% Build an AIR-bound `-v2` dump running `pre` before `bl rt_b_cons`, `mid` before storing `x4` into `[x29-24]`, and `post` before epilogue.
% local
% -spec xav_a64_csp_neon_q2_dump(string(), list(), list(), list()) -> list().
xav_a64_csp_neon_q2_dump(Fname, Pre, Mid, Post) ->
    P = xav_list_len(Pre),
    Pro = [
        [lbl, Fname],
        ['stp-pre', 29, 30, 31, -2],
        ['mov-rr', 29, 31],
        ['sub-i', 31, 31, 64],
        [movz, 16, 2, 0],
        ['stp-off', 19, 16, 29, -2],
        [movz, 16, 7, 0],
        ['stur-x', 16, 29, -24]
    ],
    CallSeq = [['mov-rr', 1, 0], [bl, "rt_b_cons"]],
    Ep = [['ldur-x', 19, 29, -16], ['mov-rr', 31, 29], ['ldp-post', 29, 30, 31, 2], [ret]],
    Insts = (Pro ++ (Pre ++ (CallSeq ++ (Mid ++ al_cons(['stur-x', 4, 29, -24], (Post ++ Ep)))))),
    N = xav_list_len(Insts),
    [
        'xa-air-a64-mir-dump-v2',
        "a64-neon-q",
        nil,
        [
            'air-module',
            m,
            [
                func,
                al_sym(Fname),
                [[a, val]],
                '->',
                [val],
                [attrs],
                [block, entry, [[a, val]], ['=', [r, val], ['call.rt', [sym, rt_b_cons], a, a]], [ret, r]]
            ]
        ],
        [
            [
                Fname,
                2,
                64,
                true,
                Insts,
                nil,
                [
                    ev,
                    1,
                    [
                        'csp-v1',
                        2,
                        7,
                        [imap, [fn, Fname], [0, 0, main, 8, al_wrap((10 + P))], [0, 1, main, al_wrap((10 + P)), N]],
                        [def, ["a", [[main, -2, 0]], "x0"], ["r", [[main, al_wrap((9 + P)), 0]], "x0"]],
                        [use],
                        [calls, [al_wrap((9 + P)), [air, 0, 0, main], 1]]
                    ],
                    ['air-fn', Fname],
                    [
                        'tier2-v1',
                        [sig, [params, val], [rets, val], legacy],
                        [layout, [0, val, gpr, 0]],
                        0,
                        0,
                        ['entry-copy', 0, 0],
                        [calls]
                    ]
                ]
            ]
        ]
    ].

%% Build an AIR-bound `-v2` dump executing `mid` after `bl rt_b_cons` and storing `x4` into GC slot `[x29-24]`.
% local
% -spec xav_a64_csp_neon_q_dump(string(), list()) -> list().
xav_a64_csp_neon_q_dump(Fname, Mid) ->
    xav_a64_csp_neon_q2_dump(Fname, nil, Mid, nil).

%% Negative A-CSP fixtures: sub-64-bit `v-dup-gpr` forgery, scalar FP to 128-bit `stur-q` forgery, and `v8..v15` call-clobber.
% local
% -spec xav_a64_csp_neg_vdup_q_cases() -> list().
xav_a64_csp_neg_vdup_q_cases() ->
    [
        [
            "a64-csp-neg-vdup-b16-nil-fmovxd",
            nil,
            xav_a64_csp_neon_q_dump("xfn_vq_n1", [[movz, 5, 7, 0], ['v-dup-gpr', b16, 0, 5], ['fmov-xd', 4, 0]]),
            "stores a word of unproven type"
        ],
        [
            "a64-csp-neg-vdup-b8-nil-fmovxd",
            nil,
            xav_a64_csp_neon_q_dump("xfn_vq_n2", [[movz, 5, 7, 0], ['v-dup-gpr', b8, 0, 5], ['fmov-xd', 4, 0]]),
            "stores a word of unproven type"
        ],
        [
            "a64-csp-neg-vdup-h8-nil-fmovxd",
            nil,
            xav_a64_csp_neon_q_dump("xfn_vq_n3", [[movz, 5, 7, 0], ['v-dup-gpr', h8, 0, 5], ['fmov-xd', 4, 0]]),
            "stores a word of unproven type"
        ],
        [
            "a64-csp-neg-vdup-s4-nil-fmovxd",
            nil,
            xav_a64_csp_neon_q_dump("xfn_vq_n4", [[movz, 5, 7, 0], ['v-dup-gpr', s4, 0, 5], ['fmov-xd', 4, 0]]),
            "stores a word of unproven type"
        ],
        [
            "a64-csp-neg-fmovdx-sturq-hi64-tag1",
            nil,
            xav_a64_csp_neon_q_dump(
                "xfn_vq_n5",
                [
                    [movz, 5, 7, 0],
                    ['fmov-dx', 0, 5],
                    ['stur-q', 0, 29, -64],
                    ['ldur-x', 4, 29, -56],
                    ['add-i', 4, 4, 1]
                ]
            ),
            "stores a word of unproven type"
        ],
        [
            "a64-csp-neg-vdup-d2-fmovdd-sturq-hi64-tag1",
            nil,
            xav_a64_csp_neon_q_dump(
                "xfn_vq_n6",
                [
                    [movz, 5, 7, 0],
                    ['v-dup-gpr', d2, 0, 5],
                    ['fmov-dd', 1, 0],
                    ['stur-q', 1, 29, -64],
                    ['ldur-x', 4, 29, -56],
                    ['add-i', 4, 4, 1]
                ]
            ),
            "stores a word of unproven type"
        ],
        [
            "a64-csp-neg-ldurd-sturq-hi64-tag1",
            nil,
            xav_a64_csp_neon_q_dump(
                "xfn_vq_n7",
                [
                    [movz, 5, 7, 0],
                    ['stur-x', 5, 29, -48],
                    ['ldur-d', 0, 29, -48],
                    ['stur-q', 0, 29, -64],
                    ['ldur-x', 4, 29, -56],
                    ['add-i', 4, 4, 1]
                ]
            ),
            "stores a word of unproven type"
        ],
        [
            "a64-csp-neg-pro-vdup-b16-nil",
            true,
            xav_a64_csp_v2(
                "xfn_vq_n8",
                5,
                [
                    [lbl, "xfn_vq_n8"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 64],
                    [movz, 16, 5, 0],
                    ['stp-off', 19, 16, 29, -2],
                    [movz, 16, 7, 0],
                    ['v-dup-gpr', b16, 31, 16],
                    ['stp-q-off', 31, 31, 29, -3],
                    [bl, "rt_b_cons"],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ],
                [ev, 1, ['csp-v1', 5, 8, [imap], [def], [use], [calls, [9, [call, "rt_b_cons"], 1]]]]
            ),
            "differs from the prologue"
        ],
        [
            "a64-csp-neg-vdup-s4-256-fmovxd",
            nil,
            xav_a64_csp_neon_q_dump(
                "xfn_vq_n9",
                [[movz, 5, 256, 0], ['v-dup-gpr', s4, 0, 5], ['fmov-xd', 4, 0]]
            ),
            "stores a word of unproven type"
        ],
        [
            "a64-csp-neg-call-v8-qk-sturq-hi64-tag1",
            nil,
            xav_a64_csp_neon_q2_dump(
                "xfn_vq_nc8",
                [['stur-d', 8, 29, -32], [movz, 5, 7, 0], ['v-dup-gpr', d2, 8, 5]],
                [['stur-q', 8, 29, -64], ['ldur-x', 4, 29, -56], ['add-i', 4, 4, 1]],
                [['ldur-d', 8, 29, -32]]
            ),
            "stores a word of unproven type"
        ],
        [
            "a64-csp-neg-call-v15-qk-sturq-hi64-tag1",
            nil,
            xav_a64_csp_neon_q2_dump(
                "xfn_vq_nc15",
                [['stur-d', 15, 29, -32], [movz, 5, 7, 0], ['v-dup-gpr', d2, 15, 5]],
                [['stur-q', 15, 29, -64], ['ldur-x', 4, 29, -56], ['add-i', 4, 4, 1]],
                [['ldur-d', 15, 29, -32]]
            ),
            "stores a word of unproven type"
        ],
        [
            "a64-csp-neg-vdup-d2-fmovxd-fmovdx-sturq-hi64-tag1",
            nil,
            xav_a64_csp_neon_q_dump(
                "xfn_vq_n10",
                [
                    [movz, 5, 7, 0],
                    ['v-dup-gpr', d2, 0, 5],
                    ['fmov-xd', 6, 0],
                    ['fmov-dx', 1, 6],
                    ['stur-q', 1, 29, -64],
                    ['ldur-x', 4, 29, -56],
                    ['add-i', 4, 4, 1]
                ]
            ),
            "stores a word of unproven type"
        ],
        [
            "a64-csp-neg-vdup-d2-sturd-ldurd-sturq-hi64-tag1",
            nil,
            xav_a64_csp_neon_q_dump(
                "xfn_vq_n11",
                [
                    [movz, 5, 7, 0],
                    ['v-dup-gpr', d2, 0, 5],
                    ['stur-d', 0, 29, -40],
                    ['ldur-d', 1, 29, -40],
                    ['stur-q', 1, 29, -64],
                    ['ldur-x', 4, 29, -56],
                    ['add-i', 4, 4, 1]
                ]
            ),
            "stores a word of unproven type"
        ],
        [
            "a64-csp-neg-vdup-d2-stpd-lane2-sturq-hi64-tag1",
            nil,
            xav_a64_csp_neon_q_dump(
                "xfn_vq_n12",
                [
                    [movz, 5, 7, 0],
                    ['v-dup-gpr', d2, 0, 5],
                    ['stp-d-off', 0, 0, 29, -6],
                    ['ldp-d-off', 1, 2, 29, -6],
                    ['stur-q', 2, 29, -64],
                    ['ldur-x', 4, 29, -56],
                    ['add-i', 4, 4, 1]
                ]
            ),
            "stores a word of unproven type"
        ],
        [
            "a64-csp-neg-vdup-d2-stpd-lane1-sturq-hi64-tag1",
            nil,
            xav_a64_csp_neon_q_dump(
                "xfn_vq_n13",
                [
                    [movz, 5, 7, 0],
                    ['v-dup-gpr', d2, 0, 5],
                    ['stp-d-off', 0, 0, 29, -6],
                    ['ldp-d-off', 1, 2, 29, -6],
                    ['stur-q', 1, 29, -64],
                    ['ldur-x', 4, 29, -56],
                    ['add-i', 4, 4, 1]
                ]
            ),
            "stores a word of unproven type"
        ],
        [
            "a64-csp-neg-vdup-d2-tc-strd-sturq-hi64-tag1",
            nil,
            xav_a64_csp_neon_q_dump(
                "xfn_vq_n14",
                [
                    [movz, 5, 7, 0],
                    ['v-dup-gpr', d2, 0, 5],
                    ['str-d', 0, 28, 520],
                    ['ldr-d', 1, 28, 520],
                    ['stur-q', 1, 29, -64],
                    ['ldur-x', 4, 29, -56],
                    ['add-i', 4, 4, 1]
                ]
            ),
            "stores a word of unproven type"
        ],
        [
            "a64-csp-neg-vdup-d2-tc-stpd-lane1-sturq-hi64-tag1",
            nil,
            xav_a64_csp_neon_q_dump(
                "xfn_vq_n15",
                [
                    [movz, 5, 7, 0],
                    ['v-dup-gpr', d2, 0, 5],
                    ['add-i', 9, 28, 512],
                    ['stp-d-off', 0, 0, 9, 1],
                    ['ldp-d-off', 1, 2, 9, 1],
                    ['stur-q', 1, 29, -64],
                    ['ldur-x', 4, 29, -56],
                    ['add-i', 4, 4, 1]
                ]
            ),
            "stores a word of unproven type"
        ],
        [
            "a64-csp-neg-vdup-d2-tc-stpd-lane2-sturq-hi64-tag1",
            nil,
            xav_a64_csp_neon_q_dump(
                "xfn_vq_n16",
                [
                    [movz, 5, 7, 0],
                    ['v-dup-gpr', d2, 0, 5],
                    ['add-i', 9, 28, 512],
                    ['stp-d-off', 0, 0, 9, 1],
                    ['ldp-d-off', 2, 1, 9, 1],
                    ['stur-q', 1, 29, -64],
                    ['ldur-x', 4, 29, -56],
                    ['add-i', 4, 4, 1]
                ]
            ),
            "stores a word of unproven type"
        ]
    ].

%% Build an AArch64 framed fixture that calls `rt-nm`, adds 8 to `x0`, and stores `x0` in GC slot `[x29-24]` across `rt_b_cons`.
% local
% -spec xav_a64_csp_fx_cmp_dump(string(), string()) -> list().
xav_a64_csp_fx_cmp_dump(Fname, RtNm) ->
    xav_a64_csp_t_dump(
        Fname,
        2,
        [
            [lbl, Fname],
            ['stp-pre', 29, 30, 31, -2],
            ['mov-rr', 29, 31],
            ['sub-i', 31, 31, 32],
            [movz, 16, 2, 0],
            ['stp-off', 19, 16, 29, -2],
            [movz, 16, 7, 0],
            ['stur-x', 16, 29, -24],
            [bl, RtNm],
            ['add-i', 0, 0, 8],
            ['stur-x', 0, 29, -24],
            [movz, 0, 7, 0],
            [movz, 1, 7, 0],
            [bl, "rt_b_cons"],
            ['ldur-x', 19, 29, -16],
            ['mov-rr', 31, 29],
            ['ldp-post', 29, 30, 31, 2],
            [ret]
        ]
    ).

%% Negative AArch64 GC-R14 fixtures: boolean `rt_b_fx_{eq,lt,gt,le,ge}` (nil/t) and `rt_b_bytes_byte` (cached 1-byte string) never return fixnums, so `add-i 0 0 8` is raw.
% local
% -spec xav_a64_csp_neg_fx_cmp_cases() -> list().
xav_a64_csp_neg_fx_cmp_cases() ->
    Msg = "R1 violation: raw/uninit value live in GC-root slot [x29-24] at call rt_b_cons",
    [
        ["a64-r14-neg-fx-eq-not-fixnum", nil, xav_a64_csp_fx_cmp_dump("xfn_fxc_n1", "rt_b_fx_eq"), Msg],
        ["a64-r14-neg-fx-lt-not-fixnum", nil, xav_a64_csp_fx_cmp_dump("xfn_fxc_n2", "rt_b_fx_lt"), Msg],
        ["a64-r14-neg-fx-gt-not-fixnum", nil, xav_a64_csp_fx_cmp_dump("xfn_fxc_n3", "rt_b_fx_gt"), Msg],
        ["a64-r14-neg-fx-le-not-fixnum", nil, xav_a64_csp_fx_cmp_dump("xfn_fxc_n4", "rt_b_fx_le"), Msg],
        ["a64-r14-neg-fx-ge-not-fixnum", nil, xav_a64_csp_fx_cmp_dump("xfn_fxc_n5", "rt_b_fx_ge"), Msg],
        [
            "a64-r14-neg-bytes-byte-not-fixnum",
            nil,
            xav_a64_csp_fx_cmp_dump("xfn_fxc_n6", "rt_b_bytes_byte"),
            Msg
        ]
    ].

%% Build a counted-frame AArch64 GC-R14 dump exercising `(tst-bm 3 ...)` on stack slot `[x29-24]` followed by `mid`,
%% `br`, and a reload-plus-`add-i 8` store back into `[x29-24]` before `(bl "rt_b_cons")`.
% local
% -spec xav_a64_gc_tstbm_slot_dump(string(), list(), list(), list(), list()) -> list().
xav_a64_gc_tstbm_slot_dump(Fname, Pre, Mid, Br, Post) ->
    xav_a64_csp_t_dump(
        Fname,
        2,
        ([
            [lbl, Fname],
            ['stp-pre', 29, 30, 31, -2],
            ['mov-rr', 29, 31],
            ['sub-i', 31, 31, 32],
            [movz, 16, 2, 0],
            ['stp-off', 19, 16, 29, -2]
        ] ++ (Pre ++ (Mid ++ (Br ++ (Post ++ [[lbl, ".Lskip"], ['ldur-x', 19, 29, -16], ['mov-rr', 31, 29], ['ldp-post', 29, 30, 31, 2], [ret]])))))
    ).

%% Positive AArch64 GC-R14 fixtures for `tst-bm rn 0 2` stack-slot `om[850]` and `cset eq/ne` `om[900+rd]`/`om[800+rd]`.
% local
% -spec xav_a64_csp_pos_tstbm_slot_cases() -> list().
xav_a64_csp_pos_tstbm_slot_cases() ->
    Pre = [['stur-x', 0, 29, -24], ['ldur-x', 3, 29, -24], ['tst-bm', 3, 0, 2]],
    Use = [
        ['ldur-x', 17, 29, -24],
        ['add-i', 17, 17, 8],
        ['stur-x', 17, 29, -24],
        [movz, 0, 7, 0],
        [movz, 1, 7, 0],
        [bl, "rt_b_cons"]
    ],
    [
        [
            "a64-r14-pos-tstbm-cset-eq-slot-cbz",
            nil,
            xav_a64_gc_tstbm_slot_dump(
                "xfn_tbm_p1",
                Pre,
                [[cset, 3, "eq"], [movz, 4, 7, 0]],
                [[cbz, 3, ".Lskip"]],
                Use
            )
        ],
        [
            "a64-r14-pos-tstbm-cset-ne-slot-cbnz",
            nil,
            xav_a64_gc_tstbm_slot_dump("xfn_tbm_p2", Pre, [[cset, 3, "ne"]], [[cbnz, 3, ".Lskip"]], Use)
        ],
        [
            "a64-r14-pos-tstbm-cset-eq-slot-cbnz-taken",
            nil,
            xav_a64_gc_tstbm_slot_dump(
                "xfn_tbm_p3",
                Pre,
                [[cset, 3, "eq"]],
                [[cbnz, 3, ".Lfx"], [b, ".Lskip"], [lbl, ".Lfx"]],
                Use
            )
        ],
        [
            "a64-r14-pos-tstbm-clob-reg-bcond-slot",
            nil,
            xav_a64_gc_tstbm_slot_dump("xfn_tbm_p4", Pre, [[movz, 3, 7, 0]], [[bcond, "ne", ".Lskip"]], Use)
        ]
    ].

%% Negative AArch64 GC-R14 fixtures pinning soundness of `tst-bm` `om[850]` and `cset` `om[900+rd]`/`om[800+rd]`.
% local
% -spec xav_a64_csp_neg_tstbm_slot_cases() -> list().
xav_a64_csp_neg_tstbm_slot_cases() ->
    Pre = [['stur-x', 0, 29, -24], ['ldur-x', 3, 29, -24], ['tst-bm', 3, 0, 2]],
    Use = [
        ['ldur-x', 17, 29, -24],
        ['add-i', 17, 17, 8],
        ['stur-x', 17, 29, -24],
        [movz, 0, 7, 0],
        [movz, 1, 7, 0],
        [bl, "rt_b_cons"]
    ],
    Msg = "R1 violation: raw/uninit value live in GC-root slot [x29-24] at call rt_b_cons",
    [
        [
            "a64-r14-neg-tstbm-wrong-mask",
            nil,
            xav_a64_gc_tstbm_slot_dump(
                "xfn_tbm_n1",
                [['stur-x', 0, 29, -24], ['ldur-x', 3, 29, -24], ['tst-bm', 3, 0, 1]],
                [[cset, 3, "eq"]],
                [[cbz, 3, ".Lskip"]],
                Use
            ),
            Msg
        ],
        [
            "a64-r14-neg-tstbm-non-alias-reg",
            nil,
            xav_a64_gc_tstbm_slot_dump(
                "xfn_tbm_n2",
                [['stur-x', 0, 29, -24], ['ldur-x', 3, 29, -24], ['mov-rr', 3, 1], ['tst-bm', 3, 0, 2]],
                [[cset, 3, "eq"]],
                [[cbz, 3, ".Lskip"]],
                Use
            ),
            Msg
        ],
        [
            "a64-r14-neg-tstbm-store-before-cset",
            nil,
            xav_a64_gc_tstbm_slot_dump(
                "xfn_tbm_n3",
                Pre,
                [['stur-x', 1, 29, -24], [cset, 3, "eq"]],
                [[cbz, 3, ".Lskip"]],
                Use
            ),
            Msg
        ],
        [
            "a64-r14-neg-tstbm-store-after-cset",
            nil,
            xav_a64_gc_tstbm_slot_dump(
                "xfn_tbm_n4",
                Pre,
                [[cset, 3, "eq"], ['stur-x', 1, 29, -24]],
                [[cbz, 3, ".Lskip"]],
                Use
            ),
            Msg
        ],
        [
            "a64-r14-neg-tstbm-heap-store-after-cset",
            nil,
            xav_a64_gc_tstbm_slot_dump(
                "xfn_tbm_n5",
                Pre,
                [[cset, 3, "eq"], ['stur-x', 1, 2, 0]],
                [[cbz, 3, ".Lskip"]],
                Use
            ),
            Msg
        ],
        [
            "a64-r14-neg-tstbm-reg-clob-after-cset",
            nil,
            xav_a64_gc_tstbm_slot_dump(
                "xfn_tbm_n6",
                Pre,
                [[cset, 3, "eq"], [movz, 3, 1, 0]],
                [[cbz, 3, ".Lskip"]],
                Use
            ),
            Msg
        ],
        [
            "a64-r14-neg-tstbm-flags-clob-before-cset",
            nil,
            xav_a64_gc_tstbm_slot_dump(
                "xfn_tbm_n7",
                Pre,
                [['cmp-i', 1, 0], [cset, 3, "eq"]],
                [[cbz, 3, ".Lskip"]],
                Use
            ),
            Msg
        ],
        [
            "a64-r14-neg-tstbm-adds-xzr-clob-before-cset",
            nil,
            xav_a64_gc_tstbm_slot_dump(
                "xfn_tbm_n8",
                Pre,
                [['adds-i', 31, 1, 0], [cset, 3, "eq"]],
                [[cbz, 3, ".Lskip"]],
                Use
            ),
            Msg
        ],
        [
            "a64-r14-neg-tstbm-second-tstbm-clears-850",
            nil,
            xav_a64_gc_tstbm_slot_dump(
                "xfn_tbm_n15",
                Pre,
                [['tst-bm', 1, 0, 2], [cset, 3, "eq"]],
                [[cbz, 3, ".Lskip"]],
                Use
            ),
            Msg
        ],
        [
            "a64-r14-neg-tstbm-cset-wrong-cc",
            nil,
            xav_a64_gc_tstbm_slot_dump("xfn_tbm_n9", Pre, [[cset, 3, "gt"]], [[cbz, 3, ".Lskip"]], Use),
            Msg
        ],
        [
            "a64-r14-neg-tstbm-cset-eq-wrong-pol",
            nil,
            xav_a64_gc_tstbm_slot_dump("xfn_tbm_n10", Pre, [[cset, 3, "eq"]], [[cbnz, 3, ".Lskip"]], Use),
            Msg
        ],
        [
            "a64-r14-neg-tstbm-cset-ne-wrong-pol",
            nil,
            xav_a64_gc_tstbm_slot_dump("xfn_tbm_n11", Pre, [[cset, 3, "ne"]], [[cbz, 3, ".Lskip"]], Use),
            Msg
        ],
        [
            "a64-r14-neg-tstbm-cset-eq-cmp0-inv",
            nil,
            xav_a64_gc_tstbm_slot_dump(
                "xfn_tbm_n12",
                Pre,
                [[cset, 3, "eq"], ['cmp-i', 3, 0]],
                [[bcond, "ne", ".Lskip"]],
                Use
            ),
            Msg
        ],
        [
            "a64-r14-neg-tstbm-call-kills-cset",
            nil,
            xav_a64_csp_t_dump(
                "xfn_tbm_n13",
                2,
                [
                    [lbl, "xfn_tbm_n13"],
                    ['stp-pre', 29, 30, 31, -2],
                    ['mov-rr', 29, 31],
                    ['sub-i', 31, 31, 32],
                    [movz, 16, 2, 0],
                    ['stp-off', 19, 16, 29, -2],
                    ['stur-x', 23, 29, -32],
                    ['stur-x', 0, 29, -24],
                    ['ldur-x', 3, 29, -24],
                    ['tst-bm', 3, 0, 2],
                    [cset, 23, "eq"],
                    [movz, 0, 7, 0],
                    [movz, 1, 7, 0],
                    [bl, "rt_b_cons"],
                    [cbz, 23, ".Lskip"],
                    ['ldur-x', 17, 29, -24],
                    ['add-i', 17, 17, 8],
                    ['stur-x', 17, 29, -24],
                    [movz, 0, 7, 0],
                    [movz, 1, 7, 0],
                    [bl, "rt_b_cons"],
                    [lbl, ".Lskip"],
                    ['ldur-x', 23, 29, -32],
                    ['ldur-x', 19, 29, -16],
                    ['mov-rr', 31, 29],
                    ['ldp-post', 29, 30, 31, 2],
                    [ret]
                ]
            ),
            Msg
        ],
        [
            "a64-r14-neg-tstbm-raw-slot-not-upgraded",
            nil,
            xav_a64_gc_tstbm_slot_dump(
                "xfn_tbm_n14",
                [['add-i', 3, 0, 1], ['stur-x', 3, 29, -24], ['tst-bm', 3, 0, 2]],
                [[cset, 3, "eq"]],
                [[cbz, 3, ".Lskip"]],
                [[movz, 0, 7, 0], [movz, 1, 7, 0], [bl, "rt_b_cons"]]
            ),
            Msg
        ]
    ].

%% Negative A-CSP fixture pinning `xav-a64-csp-tmap-join` against cross-join copy-ID collision (double-diamond):
%% Diamond 1 links `x23 == x24` under canonical id `cid = 201000323`; Diamond 2 keeps `x24 = cid` while merging
%% `(x23, x25)` from `(cid, x2)` (`min_k = 323` -> same `cid`). Guarding `x24` must never mark `x23` as `tag0`.
% local
% -spec xav_a64_csp_neg_tmap_cid_cases() -> list().
xav_a64_csp_neg_tmap_cid_cases() ->
    [
        [
            "a64-csp-neg-tmap-join-cid-collision",
            nil,
            xav_a64_csp_r1574_dump(
                "xfn_tmcol_n1",
                [
                    [cbnz, 3, ".Ld1b"],
                    ['mov-rr', 23, 0],
                    ['mov-rr', 24, 0],
                    [b, ".Lj1"],
                    [lbl, ".Ld1b"],
                    ['mov-rr', 23, 1],
                    ['mov-rr', 24, 1],
                    [lbl, ".Lj1"],
                    [cbnz, 4, ".Ld2b"],
                    ['mov-rr', 25, 23],
                    [b, ".Lj2"],
                    [lbl, ".Ld2b"],
                    ['mov-rr', 23, 2],
                    ['mov-rr', 25, 2],
                    [lbl, ".Lj2"],
                    ['and-bm', 11, 24, 0, 2],
                    [cbnz, 11, ".Ldone"]
                ]
            ),
            "x23 read after a safepoint left it stale"
        ]
    ].

%% All machine-only csp-v1, P9-2 R1-R4 GC-root, and L2-Opus AIR-bound negative fixtures.
% local
% -spec xav_a64_neg_csp_cases() -> list().
xav_a64_neg_csp_cases() ->
    (xav_a64_neg_csp_cases_a() ++ (xav_a64_neg_csp_cases_b() ++ (xav_a64_neg_csp_cases_c() ++ (xav_a64_neg_gc_r14_cases() ++ (xav_a64_neg_gc_r14_cases_b() ++ (xav_a64_neg_gc_csop_cases() ++ (xav_a64_neg_r672_cases() ++ (xav_a64_neg_gc_bm0_csel_cases() ++ (xav_a64_neg_r703_cases() ++ (xav_a64_neg_l2_cases() ++ (xav_a64_csp_neg_r1074_cases() ++ (xav_a64_csp_neg_tag0_cases() ++ (xav_a64_csp_neg_movw_cases() ++ (xav_a64_csp_neg_str_eq_cases() ++ (xav_a64_csp_neg_vdup_q_cases() ++ (xav_a64_csp_neg_fx_cmp_cases() ++ (xav_a64_csp_neg_tstbm_slot_cases() ++ (xav_a64_csp_neg_tmap_cid_cases() ++ (xav_a64_neg_wrap_cases() ++ xav_a64_neg_x27_pin_cases()))))))))))))))))))).

%% `xs` without its first `k` elements.
% local
% -spec xav_a64_csp_drop_n(list(), integer()) -> list().
xav_a64_csp_drop_n(Xs, K) ->
    case ((K =< 0) orelse (Xs =:= nil orelse Xs =:= [])) of
        true -> Xs;
        false -> xav_a64_csp_drop_n(al_cdr(Xs), al_wrap((K - 1)))
    end.

%% Cold-call kernel compiled for the real-dump csp fixtures: `val` values live across cold `call.rt` slow paths.
% local
% -spec xav_a64_csp_real_src() -> string().
xav_a64_csp_real_src() ->
    ("(def walk (xs k acc big)\n" ++ "  (if (null xs) (list acc big k)\n" ++ "    (let* ((s (car xs)) (b2 (+ big (* big 3))) (k2 (+ k (len s))))\n" ++ "      (walk (cdr xs) k2 (+ acc (len s)) (if (> b2 100000000000000000000000000000) 7 b2)))))\n" ++ "(def main () !io (print (walk (list \"a\" \"bb\") 0 0 4611686018427387000)) 0)\n(main)\n").

%% Far-offset kernel: 48 `val` values live across a cold `rt_mul2` call, so its save slots lie below `x29 - 256`; `usemv`
%% keeps two `val`s across the cold slow path of an argument and receives eight results of a branching `values` call.
% local
% -spec xav_a64_csp_far_src() -> string().
xav_a64_csp_far_src() ->
    ("(def big (a b) (let* (" ++ xav_a64_csp_far_binds(0, nil) ++ " (s (+ b (* b 3)))) (list " ++ xav_a64_csp_far_uses(0, nil) ++ " s)))\n" ++ "(def mv8 (a) (if (> a 5) (values a 1 2 3 4 5 6 7) (values 7 6 5 4 3 2 1 a)))\n" ++ "(def usemv (a b) (let* ((x (cons a b)) (y (cons b a)))\n" ++ "  (bind (p0 p1 p2 p3 p4 p5 p6 p7) (mv8 (+ a (* b 4611686018427387000))) (list x y p0 p7))))\n" ++ "(def main () !io (print (len (big 1 4611686018427387000))) (print (usemv 3 4)) 0)\n(main)\n").

%% Binding text `(v0 (cons a 0)) ...` of the far-offset kernel from `i` to 47.
% local
% -spec xav_a64_csp_far_binds(integer(), list()) -> string().
xav_a64_csp_far_binds(I, Acc) ->
    case (I >= 48) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            xav_a64_csp_far_binds(
                al_wrap((I + 1)),
                al_cons((" (v" ++ al_str(I) ++ " (cons a " ++ al_str(I) ++ "))"), Acc)
            )
    end.

%% Use text `v0 v1 ...` of the far-offset kernel from `i` to 47.
% local
% -spec xav_a64_csp_far_uses(integer(), list()) -> string().
xav_a64_csp_far_uses(I, Acc) ->
    case (I >= 48) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> xav_a64_csp_far_uses(al_wrap((I + 1)), al_cons((" v" ++ al_str(I)), Acc))
    end.

%% `(e k (REG CLASS OFF))` of the first site of `fents` with a plan entry below `x29 - 256`, or nil.
% local
% -spec xav_a64_csp_pick_far(list(), integer()) -> any().
xav_a64_csp_pick_far(Fents, E) ->
    case (Fents =:= nil orelse Fents =:= []) of
        true -> nil;
        false ->
            Hit = xav_list_fold(
                fun(Acc, St) -> case (not (Acc =:= nil orelse Acc =:= [])) of
                        true -> Acc;
                        false ->
                            P = xav_list_fold(
                                fun(A, Q) -> case ((A =:= nil orelse A =:= []) andalso (al_nth(2, Q) < -256)) of
                                        true -> Q;
                                        false -> A
                                    end end,
                                nil,
                                al_cdr(al_nth(2, St))
                            ),
                            case (P =:= nil orelse P =:= []) of
                                true -> nil;
                                false -> [E, al_nth(1, St), P]
                            end
                    end end,
                nil,
                xav_a64_csp_drop_n(al_nth(2, al_nth(6, al_car(Fents))), 7)
            ),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> xav_a64_csp_pick_far(al_cdr(Fents), al_wrap((E + 1)));
                false -> Hit
            end
    end.

%% Far-offset real-dump cases of dump `form`: `(pos negs)`; the negatives drop the far nil scrub of one save slot and
%% reload one saved register from the neighbouring slot.
% local
% -spec xav_a64_csp_far_muts(list(), list()) -> list().
xav_a64_csp_far_muts(Form, Pick) ->
    E = al_nth(0, Pick),
    K = al_nth(1, Pick),
    Ent = al_nth(2, Pick),
    V = al_apply(vec, al_nth(4, al_nth(E, al_nth(4, Form)))),
    R = xav_a64_csp_rnum(al_nth(0, Ent)),
    No = al_wrap((0 - al_nth(2, Ent))),
    Ri = xav_a64_csp_find(V, al_wrap((K + 1)), 1, fun(X) -> (X =:= ['sub-i', R, 29, No]) end),
    Sc = xav_a64_csp_find(V, al_wrap((K + 1)), 1, fun(X_1) -> (X_1 =:= ['sub-i', 17, 29, No]) end),
    InsF = fun(G) -> xav_a64_csp_upd_ent(Form, E, fun(X_2) -> xav_a64_csp_set_nth(X_2, 4, G(al_nth(4, X_2))) end) end,
    [
        [["a64-csp-real-pos-far", nil, Form]],
        case ((Ri < 0) orelse (Sc < 0)) of
            true -> [["a64-csp-real-far-shape", nil, "far-offset kernel lacks its reload or scrub"]];
            false ->
                [
                    [
                        "a64-csp-real-neg-far-drop-scrub",
                        InsF(fun(Xs) -> xav_a64_csp_set_nth(xav_a64_csp_set_nth(Xs, Sc, [nop]), al_wrap((Sc + 1)), [nop]) end),
                        "without a nil scrub"
                    ],
                    [
                        "a64-csp-real-neg-far-wrong-reload",
                        InsF(fun(Xs_1) -> xav_a64_csp_set_nth(Xs_1, Ri, ['sub-i', R, 29, al_wrap((No + 8))]) end),
                        "differs from the machine saves"
                    ]
                ]
        end
    ].

%% `xs` with element `i` replaced by `x`.
% local
% -spec xav_a64_csp_set_nth(list(), integer(), any()) -> list().
xav_a64_csp_set_nth(Xs, I, X) ->
    xav_a64_csp_set_nth_acc(Xs, I, X, nil).

%% Tail loop of xav-a64-csp-set-nth.
% local
% -spec xav_a64_csp_set_nth_acc(list(), integer(), any(), list()) -> list().
xav_a64_csp_set_nth_acc(Xs, I, X, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (I =:= 0) of
            true -> (lists:reverse(Acc) ++ al_cons(X, al_cdr(Xs)));
            false -> xav_a64_csp_set_nth_acc(al_cdr(Xs), al_wrap((I - 1)), X, al_cons(al_car(Xs), Acc))
        end
    end.

%% `xs` with `x` inserted before element `i`.
% local
% -spec xav_a64_csp_ins_nth(list(), integer(), any()) -> list().
xav_a64_csp_ins_nth(Xs, I, X) ->
    (xav_a64_csp_take_n(Xs, I) ++ al_cons(X, xav_a64_csp_drop_n(Xs, I))).

%% The first `k` elements of `xs`.
% local
% -spec xav_a64_csp_take_n(list(), integer()) -> list().
xav_a64_csp_take_n(Xs, K) ->
    case ((K =< 0) orelse (Xs =:= nil orelse Xs =:= [])) of
        true -> nil;
        false -> al_cons(al_car(Xs), xav_a64_csp_take_n(al_cdr(Xs), al_wrap((K - 1))))
    end.

%% Dump `form` with entry `e` transformed by `f`.
% local
% -spec xav_a64_csp_upd_ent(list(), integer(), fun((list()) -> list())) -> list().
xav_a64_csp_upd_ent(Form, E, F) ->
    xav_a64_csp_set_nth(Form, 4, xav_a64_csp_set_nth(al_nth(4, Form), E, F(al_nth(E, al_nth(4, Form))))).

%% Entry `fe` with its csp-v1 section transformed by `f`.
% local
% -spec xav_a64_csp_upd_sec(list(), fun((list()) -> list())) -> list().
xav_a64_csp_upd_sec(Fe, F) ->
    Ev = al_nth(6, Fe),
    xav_a64_csp_set_nth(Fe, 6, xav_a64_csp_set_nth(Ev, 2, F(al_nth(2, Ev)))).

%% Index `x` shifted for an instruction inserted before index `j`.
% local
% -spec xav_a64_csp_sh(any(), integer()) -> any().
xav_a64_csp_sh(X, J) ->
    case (al_truthy(fixnump(X)) andalso (X >= J)) of
        true -> al_wrap((X + 1));
        false -> X
    end.

%% csp-v1 section `s` with every machine index shifted for an instruction inserted before `j`.
% local
% -spec xav_a64_csp_shift_sec(list(), integer()) -> list().
xav_a64_csp_shift_sec(S, J) ->
    Im = al_nth(3, S),
    ([
    al_nth(0, S),
    al_nth(1, S),
    al_nth(2, S),
    [imap | al_cons(al_nth(1, Im), xav_a64_csp_lmap(
        fun(R) -> [
                al_nth(0, R),
                al_nth(1, R),
                al_nth(2, R),
                case (al_nth(3, R) > J) of
                    true -> al_wrap((al_nth(3, R) + 1));
                    false -> al_nth(3, R)
                end,
                case (al_nth(4, R) > J) of
                    true -> al_wrap((al_nth(4, R) + 1));
                    false -> al_nth(4, R)
                end
            ] end,
        al_cdr(al_cdr(Im))
    ))],
    al_cons(def, xav_a64_csp_lmap(
        fun(D) -> [
                al_nth(0, D),
                xav_a64_csp_lmap(
                    fun(A) -> [al_nth(0, A), xav_a64_csp_sh(al_nth(1, A), J), al_nth(2, A)] end,
                    al_nth(1, D)
                ),
                al_nth(2, D)
            ] end,
        al_cdr(al_nth(4, S))
    )),
    al_nth(5, S),
    al_cons(calls, xav_a64_csp_lmap(
        fun(R_1) -> al_cons(xav_a64_csp_sh(al_nth(0, R_1), J), al_cdr(R_1)) end,
        al_cdr(al_nth(6, S))
    ))
] ++ xav_a64_csp_lmap(
    fun(X) -> [site, xav_a64_csp_sh(al_nth(1, X), J), al_nth(2, X)] end,
    xav_a64_csp_drop_n(S, 7)
)).

%% Entry `fe` with `ins` inserted before instruction `j` and its evidence shifted.
% local
% -spec xav_a64_csp_insert(list(), integer(), list()) -> list().
xav_a64_csp_insert(Fe, J, Ins) ->
    xav_a64_csp_upd_sec(
        xav_a64_csp_set_nth(Fe, 4, xav_a64_csp_ins_nth(al_nth(4, Fe), J, Ins)),
        fun(S) -> xav_a64_csp_shift_sec(S, J) end
    ).

%% `(e k ent)` of the first entry with a site on an AIR-origin call whose plan holds the one `val` entry `ent` (a
%% single-register save, reload and scrub), or nil.
% local
% -spec xav_a64_csp_pick_site(list(), integer()) -> any().
xav_a64_csp_pick_site(Fents, E) ->
    case (Fents =:= nil orelse Fents =:= []) of
        true -> nil;
        false ->
            S = al_nth(2, al_nth(6, al_car(Fents))),
            Calls = al_cdr(al_nth(6, S)),
            Hit = xav_list_fold(
                fun(Acc, St) -> case ((not (Acc =:= nil orelse Acc =:= [])) orelse
                        al_null(al_cdr(al_nth(2, St))) orelse
                        al_pairp(al_cdr(al_cdr(al_nth(2, St))))) of
                        true -> Acc;
                        false ->
                            Rec = xav_list_fold(
                                fun(A, R) -> case (al_nth(0, R) =:= al_nth(1, St)) of
                                        true -> R;
                                        false -> A
                                    end end,
                                nil,
                                Calls
                            ),
                            case ((is_list(Rec) andalso Rec =/= []) andalso (xav_a64_csp_head(al_nth(1, Rec)) =:= "air")) of
                                true -> [E, al_nth(1, St), al_car(al_cdr(al_nth(2, St)))];
                                false -> nil
                            end
                    end end,
                nil,
                xav_a64_csp_drop_n(S, 7)
            ),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> xav_a64_csp_pick_site(al_cdr(Fents), al_wrap((E + 1)));
                false -> Hit
            end
    end.

%% Index of the first instruction of `insts` from `i` satisfying `p`, or -1 (scanning toward `step`).
% local
% -spec xav_a64_csp_find(list(), integer(), integer(), fun((list()) -> boolean())) -> integer().
xav_a64_csp_find(V, I, Step, P) ->
    case ((I < 0) orelse (I >= al_len(V))) of
        true -> -1;
        false -> case al_truthy(P(al_at(V, I))) of
            true -> I;
            false -> xav_a64_csp_find(V, al_wrap((I + Step)), Step, P)
        end
    end.

%% `f` applied to every element of `xs`, in order.
% local
% -spec xav_a64_csp_lmap(fun((any()) -> any()), any()) -> list().
xav_a64_csp_lmap(F, Xs) ->
    lists:reverse(xav_list_fold(
    fun(Acc, X) -> al_cons(F(X), Acc) end,
    nil,
    case (is_list(Xs) andalso Xs =/= []) of
        true -> Xs;
        false -> nil
    end
)).

%% Register number of a plan register name ("x3" -> 3).
% local
% -spec xav_a64_csp_rnum(string()) -> integer().
xav_a64_csp_rnum(S) ->
    al_int(al_sub(S, 1, al_len(S))).

%% Real-dump mutations around the site `(e k (REG CLASS OFF))` of dump `form`: `(name dump want)` cases (nil when the
%% machine shape a mutation needs is absent).
% local
% -spec xav_a64_csp_site_muts(list(), list()) -> list().
xav_a64_csp_site_muts(Form, Pick) ->
    E = al_nth(0, Pick),
    K = al_nth(1, Pick),
    Ent = al_nth(2, Pick),
    Fe = al_nth(E, al_nth(4, Form)),
    V = al_apply(vec, al_nth(4, Fe)),
    R = xav_a64_csp_rnum(al_nth(0, Ent)),
    Off = al_nth(2, Ent),
    Si = xav_a64_csp_find(V, al_wrap((K - 1)), -1, fun(X) -> (al_cdr(X) =:= [R, 29, Off]) end),
    Ri = xav_a64_csp_find(
        V,
        al_wrap((K + 1)),
        1,
        fun(X_1) -> case al_truthy(member(al_car(X_1), ['ldur-x', 'ldr-x'])) of
                true ->
                    (al_cdr(X_1) =:= [R, 29, Off]);
                false -> nil
            end end
    ),
    Sc = case (Ri < 0) of
        true -> -1;
        false -> xav_a64_csp_find(V, al_wrap((Ri + 1)), 1, fun(X_2) -> (al_cdr(X_2) =:= [16, 29, Off]) end)
    end,
    SecF = fun(F) -> xav_a64_csp_upd_ent(Form, E, fun(X_3) -> xav_a64_csp_upd_sec(X_3, F) end) end,
    InsF = fun(G) -> xav_a64_csp_upd_ent(Form, E, fun(X_4) -> xav_a64_csp_set_nth(X_4, 4, G(al_nth(4, X_4))) end) end,
    Nop3 = fun(Xs) -> xav_a64_csp_set_nth(xav_a64_csp_set_nth(xav_a64_csp_set_nth(Xs, Si, [nop]), Ri, [nop]), Sc, [nop]) end,
    NoSite = fun(S) -> xav_list_fold(
            fun(A, X_5) -> case ((is_list(X_5) andalso X_5 =/= []) andalso
                    (xav_a64_csp_head(X_5) =:= "site") andalso
                    (al_nth(1, X_5) =:= K)) of
                    true -> A;
                    false -> (A ++ [X_5])
                end end,
            nil,
            S
        ) end,
    ([
    ["a64-csp-real-neg-delete-site", SecF(NoSite), "has no site record"],
    [
        "a64-csp-real-neg-sp-bit",
        SecF(fun(S_1) -> xav_a64_csp_set_nth(
                S_1,
                6,
                al_cons(calls, xav_a64_csp_lmap(
                    fun(C) -> case (al_nth(0, C) =:= K) of
                            true -> [K, al_nth(1, C), 0];
                            false -> C
                        end end,
                    al_cdr(al_nth(6, S_1))
                ))
            ) end),
        "recorded safepoint bit"
    ],
    [
        "a64-csp-real-neg-relabel",
        SecF(fun(S_2) -> xav_a64_csp_set_nth(
                S_2,
                6,
                al_cons(calls, xav_a64_csp_lmap(
                    fun(C_1) -> case (al_nth(0, C_1) =:= K) of
                            true -> [K, [call, al_nth(1, al_at(V, K))], 1];
                            false -> C_1
                        end end,
                    al_cdr(al_nth(6, S_2))
                ))
            ) end),
        "carries the backend origin"
    ],
    [
        "a64-csp-real-neg-plan-class",
        SecF(fun(S_3) -> xav_a64_csp_lmap(
                fun(X_6) -> case ((is_list(X_6) andalso X_6 =/= []) andalso
                        (xav_a64_csp_head(X_6) =:= "site") andalso
                        (al_nth(1, X_6) =:= K)) of
                        true ->
                            [
                                site,
                                K,
                                al_cons(plan, xav_a64_csp_lmap(
                                    fun(P) -> case (P =:= Ent) of
                                            true -> [al_nth(0, P), raw, al_nth(2, P)];
                                            false -> P
                                        end end,
                                    al_cdr(al_nth(2, X_6))
                                ))
                            ];
                        false -> X_6
                    end end,
                S_3
            ) end),
        "differs from the machine saves"
    ],
    [
        "a64-csp-real-neg-plan-delete",
        SecF(fun(S_4) -> xav_a64_csp_lmap(
                fun(X_7) -> case ((is_list(X_7) andalso X_7 =/= []) andalso
                        (xav_a64_csp_head(X_7) =:= "site") andalso
                        (al_nth(1, X_7) =:= K)) of
                        true ->
                            [
                                site,
                                K,
                                al_cons(plan, xav_list_fold(
                                    fun(A_1, P_1) -> case (P_1 =:= Ent) of
                                            true -> A_1;
                                            false -> (A_1 ++ [P_1])
                                        end end,
                                    nil,
                                    al_cdr(al_nth(2, X_7))
                                ))
                            ];
                        false -> X_7
                    end end,
                S_4
            ) end),
        "differs from the machine saves"
    ]
] ++ case ((Si < 0) orelse (Ri < 0) orelse (Sc < 0)) of
    true -> nil;
    false ->
        [
            [
                "a64-csp-real-neg-clob-into-slot",
                xav_a64_csp_upd_ent(
                    Form,
                    E,
                    fun(X_8) -> xav_a64_csp_insert(X_8, al_wrap((Sc + 1)), ['stur-x', 9, 29, Off]) end
                ),
                "a clobbered register"
            ],
            [
                "a64-csp-real-neg-x16-across-lbl",
                xav_a64_csp_upd_ent(
                    Form,
                    E,
                    fun(X_9) -> Li = xav_a64_csp_find(V, al_wrap((Sc + 1)), 1, fun(Y) -> (al_car(Y) =:= lbl) end),
                        xav_a64_csp_insert(
                            xav_a64_csp_insert(X_9, al_wrap((Li + 1)), ['mov-rr', 16, 16]),
                            Li,
                            [movz, 16, 9, 0]
                        ) end
                ),
                "x16 read after a call clobbered it (live across the call or a label)"
            ],
            [
                "a64-csp-real-neg-drop-scrub",
                InsF(fun(Xs_1) -> xav_a64_csp_set_nth(Xs_1, Sc, [nop]) end),
                "without a nil scrub"
            ],
            [
                "a64-csp-real-neg-delete-site-and-saves",
                xav_a64_csp_upd_ent(
                    SecF(NoSite),
                    E,
                    fun(X_10) -> xav_a64_csp_set_nth(X_10, 4, Nop3(al_nth(4, X_10))) end
                ),
                "has no site record"
            ],
            [
                "a64-csp-real-neg-wrong-reload-slot",
                InsF(fun(Xs_2) -> xav_a64_csp_set_nth(Xs_2, Ri, [al_car(al_at(V, Ri)), R, 29, al_wrap((Off - 8))]) end),
                "differs from the machine saves"
            ],
            [
                "a64-csp-real-neg-saved-reg-clobbered",
                xav_a64_csp_upd_ent(
                    SecF(fun(S_5) -> xav_a64_csp_lmap(
                            fun(X_11) -> case ((is_list(X_11) andalso X_11 =/= []) andalso
                                    (xav_a64_csp_head(X_11) =:= "site") andalso
                                    (al_nth(1, X_11) =:= K)) of
                                    true ->
                                        [
                                            site,
                                            K,
                                            al_cons(plan, xav_a64_csp_lmap(
                                                fun(P_2) -> case (P_2 =:= Ent) of
                                                        true -> ["x9", al_nth(1, P_2), al_nth(2, P_2)];
                                                        false -> P_2
                                                    end end,
                                                al_cdr(al_nth(2, X_11))
                                            ))
                                        ];
                                    false -> X_11
                                end end,
                            S_5
                        ) end),
                    E,
                    fun(X_12) -> xav_a64_csp_insert(
                            xav_a64_csp_set_nth(
                                X_12,
                                4,
                                xav_a64_csp_set_nth(
                                    xav_a64_csp_set_nth(al_nth(4, X_12), Si, [al_car(al_at(V, Si)), 9, 29, Off]),
                                    Ri,
                                    [al_car(al_at(V, Ri)), 9, 29, Off]
                                )
                            ),
                            al_wrap((K + 1)),
                            [movz, 9, 0, 0]
                        ) end
                ),
                "written between the call and its reload"
            ]
        ]
end).

%% The reload-before-capture mutation of the site `(e k ...)`: when `x0` is saved and the call's result is captured by
%% `mov Xd, x0` before the `x0` reload, the reload and the capture swap places (the result token is lost).
% local
% -spec xav_a64_csp_capture_mut(list(), list()) -> list().
xav_a64_csp_capture_mut(Form, Pick) ->
    E = al_nth(0, Pick),
    K = al_nth(1, Pick),
    Fe = al_nth(E, al_nth(4, Form)),
    V = al_apply(vec, al_nth(4, Fe)),
    Site = xav_list_fold(
        fun(A, X) -> case ((is_list(X) andalso X =/= []) andalso
                (xav_a64_csp_head(X) =:= "site") andalso
                (al_nth(1, X) =:= K)) of
                true -> X;
                false -> A
            end end,
        nil,
        xav_a64_csp_drop_n(al_nth(2, al_nth(6, Fe)), 7)
    ),
    X0 = xav_list_fold(
        fun(A_1, P) -> case (al_nth(0, P) =:= "x0") of
                true -> P;
                false -> A_1
            end end,
        nil,
        al_cdr(al_nth(2, Site))
    ),
    Ri = case (X0 =:= nil orelse X0 =:= []) of
        true -> -1;
        false ->
            xav_a64_csp_find(
                V,
                al_wrap((K + 1)),
                1,
                fun(X_1) -> case al_truthy(member(al_car(X_1), ['ldur-x', 'ldr-x'])) of
                        true ->
                            (al_cdr(X_1) =:= [0, 29, al_nth(2, X0)]);
                        false -> nil
                    end end
            )
    end,
    Ci = case (Ri < 0) of
        true -> -1;
        false ->
            xav_a64_csp_find(
                V,
                al_wrap((K + 1)),
                1,
                fun(X_2) -> ((al_car(X_2) =:= 'mov-rr') andalso (al_nth(2, X_2) =:= 0)) end
            )
    end,
    case ((Ci < 0) orelse (Ci > Ri)) of
        true -> nil;
        false ->
            [
                [
                    "a64-csp-real-neg-reload-before-capture",
                    xav_a64_csp_upd_ent(
                        Form,
                        E,
                        fun(X_3) -> xav_a64_csp_set_nth(
                                X_3,
                                4,
                                xav_a64_csp_set_nth(xav_a64_csp_set_nth(al_nth(4, X_3), Ci, al_at(V, Ri)), Ri, al_at(V, Ci))
                            ) end
                    ),
                    "no longer held anywhere"
                ]
            ]
    end.

%% Binding mutations of entry `e` of dump `form`: a deleted or shifted imap range, a def bound outside its range, an
%% unknown AIR function, a moved call origin.
% local
% -spec xav_a64_csp_bind_muts(list(), integer()) -> list().
xav_a64_csp_bind_muts(Form, E) ->
    Fe = al_nth(E, al_nth(4, Form)),
    S = al_nth(2, al_nth(6, Fe)),
    Rs = al_cdr(al_cdr(al_nth(3, S))),
    SecF = fun(F) -> xav_a64_csp_upd_ent(Form, E, fun(X) -> xav_a64_csp_upd_sec(X, F) end) end,
    Ds = al_cdr(al_nth(4, S)),
    D0 = xav_list_fold(
        fun(A, D) -> case ((A =:= nil orelse A =:= []) andalso (not al_truthy(xav_str_starts_with_p(al_nth(2, D), "=")))) of
                true -> D;
                false -> A
            end end,
        nil,
        Ds
    ),
    Ds_1 = xav_list_fold(
        fun(A_1, D_1) -> case (D_1 =:= D0) of
                true -> A_1;
                false -> (A_1 ++ [D_1])
            end end,
        nil,
        Ds
    ),
    Far = xav_list_fold(
        fun(A_2, R) -> case ((A_2 =:= nil orelse A_2 =:= []) andalso (al_nth(4, R) < al_nth(3, al_car(Rs)))) of
                true -> R;
                false -> A_2
            end end,
        nil,
        lists:reverse(Rs)
    ),
    [
        [
            "a64-csp-real-neg-imap-delete",
            SecF(fun(X_1) -> xav_a64_csp_set_nth(X_1, 3, [imap | al_cons(al_nth(1, al_nth(3, X_1)), al_cdr(Rs))]) end),
            "imap"
        ],
        [
            "a64-csp-real-neg-imap-shift",
            SecF(fun(X_2) -> R0 = al_car(Rs),
                xav_a64_csp_set_nth(
                    X_2,
                    3,
                    [imap | [al_nth(1, al_nth(3, X_2)) | al_cons([al_nth(0, R0), al_nth(1, R0), al_nth(2, R0), al_nth(3, R0), al_wrap((al_nth(4, R0) + 1))], al_cdr(Rs))]]
                ) end),
            "imap"
        ],
        [
            "a64-csp-real-neg-imap-fn",
            SecF(fun(X_3) -> xav_a64_csp_set_nth(X_3, 3, [imap | al_cons([fn, "no_such_fn"], Rs)]) end),
            "names no AIR-L function"
        ],
        [
            "a64-csp-real-neg-def-anchor",
            SecF(fun(X_4) -> xav_a64_csp_set_nth(
                    X_4,
                    4,
                    [def | al_cons([al_nth(0, D0), [[main, al_wrap((al_nth(1, al_car(al_nth(1, D0))) + 1)), 0]], al_nth(2, D0)], al_cdr(Ds_1))]
                ) end),
            "def"
        ]
    ].

%% Kernel exercising -O2 PTW cold range traps (`rt_err_i32_rng`, `rt_err_u8_rng`) and nogc `u8-vec-u16-at` under [A-CSP].
% local
% -spec xav_a64_csp_ptw_rng_src() -> string().
xav_a64_csp_ptw_rng_src() ->
    ("(def noinl-id ((x i64)) -> i64 (if (fx= x 999999999) (fx+ x 1) x))\n" ++ "(def i32-fill ((v !i32-vec) (i i64) (n i64) (b i64)) -> !i32-vec\n" ++ "  (if (fx>= i n) v (i32-fill (i32-vec-set v i (fx- b (fx* i 17))) (fx+ i 1) n b)))\n" ++ "(def u8-fill ((v !u8-vec) (i i64) (n i64) (b i64)) -> !u8-vec\n" ++ "  (if (fx>= i n) v (u8-fill (u8-vec-set v i (fx+ b i)) (fx+ i 1) n b)))\n" ++ "(def main () -> i64\n" ++ "  (let ((a (i32-fill (i32-vec-make 8 0) 0 8 (noinl-id 77)))\n" ++ "        (u (u8-fill (u8-vec-make 8 0) 0 8 (noinl-id 7))))\n" ++ "    (fx+ (i32-vec-ref a 0) (u8-vec-u16-at u 0))))\n" ++ "(main)\n").

%% Kernel exercising -O2 R5-unboxed `(fix)` loop IV (`_r5ub_0` in `x24`) across a cold `rt_fbip_i32_vec_set` safepoint.
% local
% -spec xav_a64_csp_r5ub_shift_src() -> string().
xav_a64_csp_r5ub_shift_src() ->
    ("(def- shift-loop ((a !i32-vec) (ub i64) (j i64) (key i64) (ks i64)) -> !i32-vec\n" ++ "  (if (and (fx>= j 0) (fx> (i32-vec-ref a (fx+ ub j)) ks))\n" ++ "    (let ((uj (i32-vec-ref a (fx+ ub j))))\n" ++ "      (shift-loop (i32-vec-set a (fx+ ub (fx+ j 1)) uj) ub (fx- j 1) key ks))\n" ++ "    (i32-vec-set a (fx+ ub (fx+ j 1)) key)))\n" ++ "(def main () -> i64\n" ++ "  (let* (((a !i32-vec) (i32-vec-make 16 5))\n" ++ "         ((b !i32-vec) (shift-loop a 0 10 1 2)))\n" ++ "    (i32-vec-ref b 0)))\n" ++ "(main)\n").

%% Kernel exercising back-to-back fused `l.<cmp>` + `l.select` chains reusing `x0` under [A-CSP] (`xa-be-a64-ev-anchor`).
% local
% -spec xav_a64_csp_fused_sel_chain_src() -> string().
xav_a64_csp_fused_sel_chain_src() ->
    ("(def sink (ok a b) (if ok (len a) (len b)))\n" ++ "(def probe ((s str) (n i64)) -> i64 (if (fx= n 999999999) 0 (fx+ (len s) n)))\n" ++ "(def check-chain ((s str) b0 b1 b2)\n" ++ "  (let* ((m (if (fx>= (len s) 4) (probe s (fx- (len s) 4)) -1))\n" ++ "         (a8 (and (fx>= m 0) (fx= (fxand m 7) 0))))\n" ++ "    (sink (and b0 b1 b2 a8) (cat \"x=\" (str m)) (cat (str b0) (str b1) (str b2) (str m)))))\n" ++ "(def main () (check-chain \"0123456789\" t t t))\n" ++ "(main)\n").

%% Kernel exercising an SLP-vectorized function (`has-simd = t`, `ldur-q` + `v-dup-d`) whose `f64` call result is saved
%% into a callee-saved FPR via `v-mov` across a second call and used afterwards under [A-CSP].
% local
% -spec xav_a64_csp_simd_vmov_src() -> string().
xav_a64_csp_simd_vmov_src() ->
    ("(struct Pose (x f64) (y f64) (th f64))\n" ++ "(def fcos-w (x)\n" ++ "  (if (f64> x 100.0) (fcos-w (f64- x 1.0)) (f64- 1.0 (f64* 0.5 (f64* x x)))))\n" ++ "(def fsin-w (x)\n" ++ "  (if (f64> x 100.0) (fsin-w (f64- x 1.0)) (f64- x (f64* 0.16666666666666666 (f64* x (f64* x x))))))\n" ++ "(def- wrap ((x f64)) -> f64 (if (f64> x 3.14) (wrap (f64- x 6.28)) x))\n" ++ "(def- compose ((a Pose) (b Pose)) -> Pose\n" ++ "  (let* ((u (wrap (Pose-th a))) (v (wrap (Pose-th b)))\n" ++ "         (c (fcos-w u)) (s (fsin-w u)) (x (Pose-x b)) (y (Pose-y b)))\n" ++ "    (make-Pose (f64+ (Pose-x a) (f64- (f64* c x) (f64* s y)))\n" ++ "               (f64+ (Pose-y a) (f64+ (f64* s x) (f64* c y))) (wrap (f64+ u v)))))\n" ++ "(def se2-compose ((a Pose) (b Pose)) -> Pose (compose a b))\n" ++ "(def main () -> i64\n" ++ "  (let* ((r1 (se2-compose (make-Pose 1.5 -2.0 0.25) (make-Pose 3.0 4.0 0.5)))\n" ++ "         (r2 (se2-compose r1 (make-Pose -1.0 2.5 -0.3))))\n" ++ "    (if (f64> (Pose-x r2) 0.0) 1 0)))\n" ++ "(main)\n").

%% Kernel exercising -O2 multi-bridge shrink-wrapping (`(pro)` prologue bridges + leaf exit stub + cold
%% `rt_b_i64_vec_ref` safepoints in a 4-wide OR-accumulation loop) under [A-CSP] `--strict-binding`.
% local
% -spec xav_a64_csp_sw_lanes_src() -> string().
xav_a64_csp_sw_lanes_src() ->
    ("(def- lanes-ok? ((v i64-vec) (i i64) (n i64) (acc i64)) -> bool\n" ++ "  (if (fx>= i n)\n" ++ "    (fx= (fxand acc -4294967296) 0)\n" ++ "    (let ((x0 (i64-vec-ref v i)) (x1 (i64-vec-ref v (fx+ i 1)))\n" ++ "          (x2 (i64-vec-ref v (fx+ i 2))) (x3 (i64-vec-ref v (fx+ i 3))))\n" ++ "      (if (and (fixnump x0) (fixnump x1) (fixnump x2) (fixnump x3))\n" ++ "        (lanes-ok? v (fx+ i 4) n (fxor acc (fxor (fxor x0 x1) (fxor x2 x3))))\n" ++ "        nil))))\n" ++ "(def check-lanes-a ((v i64-vec) (dim i64)) -> i64 (if (lanes-ok? v 0 (fx* dim 32) 0) 1 0))\n" ++ "(def check-lanes-b ((v i64-vec) (dim i64)) -> i64 (if (lanes-ok? v 0 (fx* dim 32) 0) 2 0))\n" ++ "(def main () -> i64 (let ((v (i64-vec-make 64 7))) (fx+ (check-lanes-a v 2) (check-lanes-b v 2))))\n" ++ "(main)\n").

%% Kernel exercising a real `case` jump table (`xjtbl_*`) combined with a quoted `#(...)` fixnum vector under [A-CSP].
% local
% -spec xav_a64_csp_jtbl_fixvec_src() -> string().
xav_a64_csp_jtbl_fixvec_src() ->
    ("(def- lut () '#(11 23 37 53 71 89 101 127))\n" ++ "(def dispatch ((k i64) (i i64)) -> i64\n" ++ "  (let ((v (lut)))\n" ++ "    (case k\n" ++ "      (0 (fx+ (vec-ref v i) 1))\n" ++ "      (1 (fx+ (vec-ref v (fxand (fx+ i 1) 7)) 2))\n" ++ "      (2 (fx+ (vec-ref v (fxand (fx+ i 2) 7)) 3))\n" ++ "      (3 (fx+ (vec-ref v (fxand (fx+ i 3) 7)) 5))\n" ++ "      (4 (fx+ (vec-ref v (fxand (fx+ i 4) 7)) 7))\n" ++ "      (5 (fx+ (vec-ref v (fxand (fx+ i 5) 7)) 11))\n" ++ "      (else (vec-ref v (fxand i 7))))))\n" ++ "(def main () -> i64 (fx+ (dispatch 0 1) (dispatch 4 2)))\n" ++ "(main)\n").

%% Real-dump csp fixtures: `(pos negs strict-negs)` built from compiled `-v2` dumps, or a diagnostic string.
% !caps: (!fs !exec !try)
% -spec xav_a64_csp_real_cases(string(), string()) -> any().
xav_a64_csp_real_cases(Comp, Td) ->
    Fa = xav_a64_csp_real_dump(Comp, Td, "a64_csp_real", xav_a64_csp_real_src(), nil),
    Fb = xav_a64_csp_real_dump(Comp, Td, "a64_csp_far", xav_a64_csp_far_src(), nil),
    Fc = xav_a64_csp_real_dump(Comp, Td, "a64_csp_ptw_rng", xav_a64_csp_ptw_rng_src(), true),
    Fd = xav_a64_csp_real_dump(Comp, Td, "a64_csp_r5ub_shift", xav_a64_csp_r5ub_shift_src(), true),
    Fe = xav_a64_csp_real_dump(Comp, Td, "a64_csp_fused_sel", xav_a64_csp_fused_sel_chain_src(), true),
    Ff = xav_a64_csp_real_dump(Comp, Td, "a64_csp_simd_vmov", xav_a64_csp_simd_vmov_src(), true),
    Fg = xav_a64_csp_real_dump(Comp, Td, "a64_csp_sw_lanes", xav_a64_csp_sw_lanes_src(), true),
    Fh = xav_a64_csp_real_dump(Comp, Td, "a64_csp_jtbl_fv", xav_a64_csp_jtbl_fixvec_src(), true),
    case is_list(Fa) of
        true -> Fa;
        false -> case is_list(Fb) of
            true -> Fb;
            false -> case is_list(Fc) of
                true -> Fc;
                false -> case is_list(Fd) of
                    true -> Fd;
                    false -> case is_list(Fe) of
                        true -> Fe;
                        false -> case is_list(Ff) of
                            true -> Ff;
                            false -> case is_list(Fg) of
                                true -> Fg;
                                false -> case is_list(Fh) of
                                    true -> Fh;
                                    false -> Pick = xav_a64_csp_pick_site(al_nth(4, Fa), 0),
                                    Pfar = xav_a64_csp_pick_far(al_nth(4, Fb), 0),
                                    case (Pick =:= nil orelse Pick =:= []) of
                                        true -> "real csp dump has no val cold-safepoint site";
                                        false -> case (Pfar =:= nil orelse Pfar =:= []) of
                                            true -> "far-offset csp dump has no save slot below x29 - 256";
                                            false -> Far = xav_a64_csp_far_muts(Fb, Pfar),
                                            [
                                                [["a64-csp-real-pos", nil, Fa] | [["a64-csp-real-ptw-rng-o2", nil, Fc] | [["a64-csp-real-r5ub-shift-o2", nil, Fd] | [["a64-csp-real-fused-sel-chain-o2", nil, Fe] | [["a64-csp-real-simd-vmov-o2", nil, Ff] | [["a64-csp-real-sw-lanes-o2", nil, Fg] | al_cons(["a64-csp-real-jtbl-fixvec-o2", nil, Fh], al_nth(0, Far))]]]]]],
                                                (xav_a64_csp_site_muts(Fa, Pick) ++ (xav_a64_csp_capture_mut(Fa, Pick) ++ (xav_a64_csp_bind_muts(Fa, al_nth(0, Pick)) ++ al_nth(1, Far)))),
                                                [
                                                    [
                                                        "a64-csp-real-neg-v1-root",
                                                        al_cons('xa-air-a64-mir-dump', al_cdr(xav_a64_csp_take_n(Fa, 5))),
                                                        "requires --legacy-dump"
                                                    ]
                                                ]
                                            ]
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

%% Parsed `-v2` dump form of the kernel `src` compiled under the name `nm` in `td` (`o2` selects `-O2`), or a diagnostic.
% local
% !caps: (!fs !exec !try)
% -spec xav_a64_csp_real_dump(string(), string(), string(), string(), boolean()) -> any().
xav_a64_csp_real_dump(Comp, Td, Nm, Src, O2) ->
    Sp = xav_path_join(Td, (Nm ++ ".aln")),
    Dp = xav_path_join(Td, (Nm ++ ".a64dump")),
    _W = write_file(Sp, Src),
    Fn = case al_truthy(O2) of
        true -> "xa-dump-air-a64-mir-o2-to";
        false -> "xa-dump-air-a64-mir-to"
    end,
    {values, Ok, Msg} = xav_run_cmd([Comp, "--call", Fn, "--aln-file-arg", Sp, "--arg", Dp], ("dump-a64 " ++ Nm)),
    case (not al_truthy(Ok)) of
        true -> Msg;
        false -> al_car(parse_lisp(read_file(Dp)))
    end.

%% Run the real-dump csp fixtures (xav-a64-csp-real-cases) under Tier A with `--strict-binding` and without
%% `--legacy-dump` (the -v1 root case): the number of cases, or the first failure.
% local
% !caps: (!fs !exec !try)
% -spec xav_a64_csp_run_real(string(), string(), list()) -> any().
xav_a64_csp_run_real(Comp, Td, RtA) ->
    Rc = xav_a64_csp_real_cases(Comp, Td),
    case is_list(Rc) of
        true -> ("A64 csp real-dump fixtures: " ++ Rc);
        false ->
            {values, Okp, Np, Errp} = xav_a64_run_pos_loop(al_nth(0, Rc), xav_a64_csp_strict_tbls(RtA), RtA, 0),
            case (Okp =:= nil orelse Okp =:= []) of
                true -> Errp;
                false ->
                    {values, Okn, Nn, Errn} = xav_a64_run_neg_loop(
                        xav_a64_csp_lmap(
                            fun(C) -> [al_nth(0, C), nil, al_nth(1, C), al_nth(2, C)] end,
                            (al_nth(1, Rc) ++ al_nth(2, Rc))
                        ),
                        xav_a64_csp_strict_tbls(RtA),
                        RtA,
                        0
                    ),
                    case (Okn =:= nil orelse Okn =:= []) of
                        true -> Errn;
                        false -> al_wrap((Np + Nn))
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

al_at(nil, _) -> nil;
al_at({al_vec, L}, I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L);
al_at(L, I) when is_list(L) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L).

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

al_int(X) when is_integer(X) -> X;
al_int(X) when is_float(X) -> trunc(X);
al_int(S) when is_list(S) ->
    case string:to_integer(string:trim(S, leading)) of
        {N, _} when is_integer(N) -> N;
        _ -> 0
    end.

al_sym(S) when is_list(S) -> list_to_atom(S);
al_sym(A) when is_atom(A) -> A.

al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

