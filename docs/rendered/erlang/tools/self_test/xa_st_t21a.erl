% [Alien pure view (erlang) | 26 fns, 0 structs | 20 effectful]
% effects: sys-exec=3
-module(alien_mod).
-export([xat_t21a_air_pairs/0, xat_t21a_run/2, xat_phase0_t21a_guard/1]).

%% The `(name newtype-source twin-source)` pairs of the AIR identity gate.
% -spec xat_t21a_air_pairs() -> list(list(string())).
xat_t21a_air_pairs() ->
    [
        [
            "i64",
            "(newtype UserId i64)\n(def- next ((u UserId)) -> UserId (make-userid (fx+ (userid-val u) 1)))\n(def main () (userid-val (next (make-userid 41))))\n",
            "(def- next ((u i64)) -> i64 (fx+ u 1))\n(def main () (next 41))\n"
        ],
        [
            "f64",
            "(newtype Meters f64)\n(def- step ((m Meters) (d f64)) -> Meters (make-meters (f64+ (meters-val m) d)))\n(def main () (meters-val (step (make-meters 1.5) 2.0)))\n",
            "(def- step ((m f64) (d f64)) -> f64 (f64+ m d))\n(def main () (step 1.5 2.0))\n"
        ],
        [
            "f64_let",
            "(newtype Meters f64)\n(def- step ((m Meters) (d f64)) -> Meters\n  (let ((x (make-meters (f64+ (meters-val m) d))))\n    (make-meters (f64+ (meters-val x) 1.0))))\n(def main () (meters-val (step (make-meters 1.5) 2.0)))\n",
            "(def- step ((m f64) (d f64)) -> f64\n  (let ((x (f64+ m d)))\n    (f64+ x 1.0)))\n(def main () (step 1.5 2.0))\n"
        ],
        [
            "str",
            "(newtype Name str)\n(def- greet ((n Name)) -> str (cat \"hi \" (name-val n)))\n(def main () (greet (make-name \"bo\")))\n",
            "(def- greet ((n str)) -> str (cat \"hi \" n))\n(def main () (greet \"bo\"))\n"
        ],
        [
            "vec",
            "(newtype Scores (vec i64))\n(def- second ((s Scores)) -> i64 (vec-ref (scores-val s) 1))\n(def main () (second (make-scores (vec 10 20))))\n",
            "(def- second ((s (vec i64))) -> i64 (vec-ref s 1))\n(def main () (second (vec 10 20)))\n"
        ],
        [
            "struct_raw",
            "(newtype Meters f64)\n(struct Pt (x Meters) (y Meters))\n(def- sum ((p Pt)) -> f64 (f64+ (meters-val (pt-x p)) (meters-val (pt-y p))))\n(def main () (sum (make-pt (make-meters 1.5) (make-meters 2.0))))\n",
            "(struct Pt (x f64) (y f64))\n(def- sum ((p Pt)) -> f64 (f64+ (pt-x p) (pt-y p)))\n(def main () (sum (make-pt 1.5 2.0)))\n"
        ],
        [
            "generic",
            "(newtype (Tagged a) a)\n(def- tg ((s str)) -> (Tagged str) (make-tagged s))\n(def main () (tagged-val (tg \"hi\")))\n",
            "(def- tg ((s str)) -> any s)\n(def main () (tg \"hi\"))\n"
        ],
        [
            "affine",
            "(newtype Buf (!vec i64))\n(def- fill ((b Buf) (x i64)) -> Buf (make-buf (vec-set (buf-val b) 0 x)))\n(def- peek ((b &Buf)) -> i64 (vec-ref (buf-val b) 0))\n(def main () (peek (fill (make-buf (vec-make 3 0)) 5)))\n",
            "(def- fill ((b (!vec i64)) (x i64)) -> (!vec i64) (vec-set b 0 x))\n(def- peek ((b (&vec i64))) -> i64 (vec-ref b 0))\n(def main () (peek (fill (vec-make 3 0) 5)))\n"
        ]
    ].

%% AIR-L text of one source file at the given optimization flags, or a `(err . msg)` pair when emission fails.
% local
% !caps: !exec
% -spec xat_t21a_emit(string(), string(), string(), boolean()) -> any().
xat_t21a_emit(Cli, Comp, Path, O2) ->
    Argv = case al_truthy(O2) of
        true -> [Cli, "--compiler", Comp, "--file", Path, "-O2", "--emit-air-l"];
        false -> [Cli, "--compiler", Comp, "--file", Path, "--emit-air-l"]
    end,
    Res = sys_exec(Argv, ""),
    case (al_car(Res) =:= 0) of
        true -> al_car(al_cdr(Res));
        false -> al_cons(err, (al_car(al_cdr(Res)) ++ al_nth(2, Res)))
    end.

%% Compares one pair at one optimization level; returns nil on byte-identical AIR-L, else a failure message.
% local
% !caps: (!fs !exec)
% -spec xat_t21a_chk_one(string(), string(), string(), list(string()), boolean()) -> any().
xat_t21a_chk_one(Cli, Comp, Td, Pr, O2) ->
    Nm = al_car(Pr),
    Pa = xat_put_file(Td, ("t21a_air_" ++ (Nm ++ ".aln")), al_nth(1, Pr)),
    Pb = xat_put_file(Td, ("t21a_air_" ++ (Nm ++ "_twin.aln")), al_nth(2, Pr)),
    A = xat_t21a_emit(Cli, Comp, Pa, O2),
    B = xat_t21a_emit(Cli, Comp, Pb, O2),
    Lbl = ("Phase21 t21a_air_identity_" ++ (Nm ++ case al_truthy(O2) of
    true -> " -O2";
    false -> " -O1"
end)),
    case (is_list(A) andalso A =/= []) of
        true -> (Lbl ++ (": newtype program failed: " ++ al_cdr(A)));
        false -> case (is_list(B) andalso B =/= []) of
            true -> (Lbl ++ (": twin failed: " ++ al_cdr(B)));
            false -> case (not (A =:= B)) of
                true -> (Lbl ++ ": AIR-L differs from the base-type twin");
                false -> case ((Nm =:= "f64") andalso
                    (not al_truthy(xat_contains(A, "(func step ((m f64) (d f64)) -> (f64)")))) of
                    true -> (Lbl ++ ": step lost the unboxed f64 calling convention");
                    false -> nil
                end
            end
        end
    end.

%% Runs the AIR identity gate over every pair at -O1 and -O2; returns nil or the first failure message.
% local
% !caps: (!fs !exec)
% -spec xat_t21a_air_loop(string(), string(), string(), list(list(string())), list()) -> any().
xat_t21a_air_loop(Cli, Comp, Td, Prs, Acc) ->
    case (Prs =:= nil orelse Prs =:= []) of
        true -> xat_first_err(lists:reverse(Acc));
        false ->
            xat_t21a_air_loop(
                Cli,
                Comp,
                Td,
                al_cdr(Prs),
                [xat_t21a_chk_one(Cli, Comp, Td, al_car(Prs), true) | al_cons(xat_t21a_chk_one(Cli, Comp, Td, al_car(Prs), nil), Acc)]
            )
    end.

%% Writes one multi-unit project (`(file . text)` pairs plus a manifest naming them in order) under `td/sub` with a
%% fresh 0700 cache directory; returns `(manifest cache out)`.
% local
% !caps: (!fs !exec)
% -spec xat_t21a_project(string(), string(), list()) -> any().
xat_t21a_project(Td, Sub, Files) ->
    Dir = xat_path_join(Td, Sub),
    Cache = xat_path_join(Dir, "cache"),
    _Mk = sys_exec(
        ["/bin/sh", "-c", "rm -rf \"$1\" && mkdir -p \"$2\" && chmod 700 \"$1\" \"$2\"", "_", Dir, Cache],
        ""
    ),
    _W = xat_t21a_write_files(Dir, Files),
    Man = xat_put_file(Dir, "app.manifest", xat_t21a_manifest_text(Files, "")),
    [Man, Cache, xat_path_join(Dir, "out_elf")].

%% Writes each `(file . text)` pair under `dir`.
% local
% !caps: !fs
% -spec xat_t21a_write_files(string(), list()) -> any().
xat_t21a_write_files(Dir, Files) ->
    case (Files =:= nil orelse Files =:= []) of
        true -> true;
        false ->
            _P = xat_put_file(Dir, al_car(al_car(Files)), al_cdr(al_car(Files))),
            xat_t21a_write_files(Dir, al_cdr(Files))
    end.

%% Manifest text naming every file of a project, one per line.
% local
% -spec xat_t21a_manifest_text(list(), string()) -> string().
xat_t21a_manifest_text(Files, Acc) ->
    case (Files =:= nil orelse Files =:= []) of
        true -> Acc;
        false -> xat_t21a_manifest_text(al_cdr(Files), (Acc ++ (al_car(al_car(Files)) ++ "\n")))
    end.

%% Shared two-unit fixture: a module declaring and exporting a newtype plus a function over it.
% local
% -spec xat_t21a_ids_unit() -> string().
xat_t21a_ids_unit() ->
    "(module ids (export UserId make-userid userid-val bump)\n  (newtype UserId i64)\n  (def bump ((u UserId)) -> UserId (make-userid (fx+ (userid-val u) 1))))\n".

%% Three-unit affine fixture: unit A declares `Buf`, unit B exports a `!Buf` updater, a bare-affine updater and a
%% `&Buf` reader, unit C lends a `Buf` to the reader and then updates it in place.
% local
% -spec xat_t21a_affine_units(string()) -> list().
xat_t21a_affine_units(Main) ->
    [
        al_cons("bufs.aln", "(module bufs (export Buf make-buf buf-val)\n  (newtype Buf (!vec i64)))\n"),
        al_cons("ops.aln", ("(module ops (export fill fill2 peek)\n  (import bufs)\n" ++ ("  (def fill ((b !Buf) (x i64)) -> Buf (make-buf (vec-set (buf-val b) 0 x)))\n" ++ ("  (def fill2 ((b Buf) (x i64)) -> Buf (make-buf (vec-set (buf-val b) 1 x)))\n" ++ "  (def peek ((b &Buf)) -> i64 (vec-ref (buf-val b) 0)))\n")))),
        al_cons("main.aln", Main)
    ].

%% Cross-unit newtype builds (Section 7.1): two-unit ok and nominal rejection, a declaration-only unit, and the
%% three-unit affine build with its double-use rejection.
% local
% !caps: (!fs !exec)
xat_t21a_xif_run(Cfg, Td) ->
    Linker = maps:get("linker", Cfg, nil),
    Comp = maps:get("compiler", Cfg, nil),
    P1 = xat_t21a_project(
        Td,
        "t21a_xif_two_unit_ok",
        [
            al_cons("ids.aln", xat_t21a_ids_unit()),
            al_cons("main.aln", "(import ids)\n(def main () (userid-val (bump (make-userid 41))))\n")
        ]
    ),
    P2 = xat_t21a_project(
        Td,
        "t21a_xif_two_unit_rej",
        [
            al_cons("ids.aln", xat_t21a_ids_unit()),
            al_cons("main.aln", "(import ids)\n(def main () (userid-val (bump 41)))\n")
        ]
    ),
    P3 = xat_t21a_project(
        Td,
        "t21a_xif_decl_only_unit_ok",
        [
            al_cons("uid.aln", "(module uid (export UserId make-userid userid-val)\n  (newtype UserId i64))\n"),
            al_cons("main.aln", "(import uid)\n(def- twice ((u UserId)) -> i64 (fx* 2 (userid-val u)))\n(def main () (twice (make-userid 21)))\n")
        ]
    ),
    P4 = xat_t21a_project(
        Td,
        "t21a_xif_three_unit_affine_ok",
        xat_t21a_affine_units("(import bufs)\n(import ops)\n(def- run ((b Buf)) -> i64 (let ((x (peek b))) (+ x (peek (fill2 (fill b 9) 3)))))\n(def main () (run (make-buf (vec-make 3 5))))\n")
    ),
    P5 = xat_t21a_project(
        Td,
        "t21a_xif_three_unit_affine_rej",
        xat_t21a_affine_units("(import bufs)\n(import ops)\n(def- bad ((b Buf)) -> i64 (+ (peek (fill b 1)) (peek (fill b 2))))\n(def main () (bad (make-buf (vec-make 3 5))))\n")
    ),
    xat_checks(
        a__ok(
            Linker("--manifest", al_nth(0, P1), "--out-elf", al_nth(2, P1), "--compiler", Comp, "--cache-dir", al_nth(1, P1), "--workers", "2"),
            ("Built ")(),
            "Phase21 t21a_xif_two_unit_ok build"
        ),
        xat_call_ok(al_nth(2, P1), "main", "42", "Phase21 t21a_xif_two_unit_ok run"),
        a__fail(
            Linker("--manifest", al_nth(0, P2), "--out-elf", al_nth(2, P2), "--compiler", Comp, "--cache-dir", al_nth(1, P2), "--workers", "2"),
            ("argument to ids/bump expected ids/userid, got i64")(),
            "Phase21 t21a_xif_two_unit nominal rejection"
        ),
        a__ok(
            Linker("--manifest", al_nth(0, P3), "--out-elf", al_nth(2, P3), "--compiler", Comp, "--cache-dir", al_nth(1, P3), "--workers", "2"),
            ("Built ")(),
            "Phase21 t21a_xif_decl_only_unit_ok build"
        ),
        xat_call_ok(al_nth(2, P3), "main", "42", "Phase21 t21a_xif_decl_only_unit_ok run"),
        a__ok(
            Linker("--manifest", al_nth(0, P4), "--out-elf", al_nth(2, P4), "--compiler", Comp, "--cache-dir", al_nth(1, P4), "--workers", "2"),
            ("Built ")(),
            "Phase21 t21a_xif_three_unit_affine_ok build"
        ),
        xat_call_ok(al_nth(2, P4), "main", "14", "Phase21 t21a_xif_three_unit_affine_ok run"),
        a__fail(
            Linker("--manifest", al_nth(0, P5), "--out-elf", al_nth(2, P5), "--compiler", Comp, "--cache-dir", al_nth(1, P5), "--workers", "2"),
            ("Uniqueness error")(),
            "Phase21 t21a_xif_three_unit affine double use"
        )
    ).

%% Flag-dependent newtype checks the regress corpus cannot express: refined constructors under `--check-contracts`,
%% `--strict-types`, the carrier printed by `--macroexpand`, and first-class helpers of a declaration-only unit.
% local
% !caps: (!fs !exec)
xat_t21a_flags_run(Cfg, Td) ->
    Cli = maps:get("cli", Cfg, nil),
    Comp = maps:get("compiler", Cfg, nil),
    Linker = maps:get("linker", Cfg, nil),
    Port = xat_put_file(
        Td,
        "t21a_refined_contracts.aln",
        "(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n(def- mk ((n i64)) -> i64 (port-val (make-port n)))\n(def main () (list (mk 80) (mk 0)))\n"
    ),
    Strict = xat_put_file(
        Td,
        "t21a_strict_types.aln",
        "(newtype UserId i64)\n(newtype (Id a) i64)\n(def- next ((u UserId)) -> UserId (make-userid (fx+ (userid-val u) 1)))\n(def- idv ((x (Id str))) -> i64 (id-val x))\n(def main () -> i64 (fx+ (userid-val (next (make-userid 41))) (idv (make-id 0))))\n"
    ),
    Mexp = xat_put_file(Td, "t21a_macroexpand.aln", "(newtype Meters f64 len)\n(def main () 0)\n"),
    Big = xat_put_file(
        Td,
        "t21a_bigint_guard.aln",
        "(newtype UserId i64)\n(def main () (make-userid 999999999999999999999999999999))\n"
    ),
    Dir = maps:get("dir", Cfg, nil),
    Libd = case (Dir =:= "src") of
        true -> "lib";
        false -> xat_path_join(Dir, "../lib")
    end,
    Cimp = xat_put_file(
        Td,
        "t21a_compat_import_ok.aln",
        "(import macros)\n(newtype Score i64)\n(def main () (score-val (make-score (when t 42))))\n"
    ),
    Cqual = xat_put_file(
        Td,
        "t21a_compat_qualified_ok.aln",
        "(import macros :as m)\n(m/newtype Score i64)\n(macros/newtype Rank i64)\n(def main () (m/when t (+ (score-val (make-score 40)) (rank-val (make-rank 2)))))\n"
    ),
    P2 = xat_t21a_project(
        Td,
        "t21a_xif_firstclass_module_helpers",
        [
            al_cons("a.aln", "(module ids (export UserId make-userid userid-val) (newtype UserId i64))\n"),
            al_cons("b.aln", "(import ids)\n(def apply1 ((f (fn (i64) UserId)) (x i64)) -> UserId (funcall f x))\n(def main () (userid-val (apply1 make-userid 42)))\n")
        ]
    ),
    P1 = xat_t21a_project(
        Td,
        "t21a_xif_firstclass_helpers",
        [
            al_cons("uid.aln", "(newtype UserId i64)\n"),
            al_cons("main.aln", "(def main () (let ((f make-userid) (g userid-val)) (funcall g (funcall f 42))))\n")
        ]
    ),
    xat_checks(
        a__fail(
            Cli("--compiler", Comp, "--check-contracts", "--file", Port, "--run", "main"),
            ("Contract violation")(),
            "Phase21 t21a_refined_contracts_trap (--check-contracts)"
        ),
        a__ok(
            Cli("--compiler", Comp, "--file", Port, "--run", "main"),
            ("(80 0)")(),
            "Phase21 t21a refined constructor without contracts"
        ),
        a__ok(
            Cli("--compiler", Comp, "--strict-types", "--file", Strict, "--run", "main"),
            ("42")(),
            "Phase21 t21a --strict-types"
        ),
        a__ok(
            Cli("--compiler", Comp, "--lib-dir", Libd, "--file", Cimp, "--run", "main"),
            ("42")(),
            "Phase21 t21a_compat_import_ok"
        ),
        a__ok(
            Cli("--compiler", Comp, "--lib-dir", Libd, "-O2", "--file", Cqual, "--run", "main"),
            ("42")(),
            "Phase21 t21a_compat_qualified_ok"
        ),
        a__ok(
            Cli("--compiler", Comp, "--file", Mexp, "--macroexpand"),
            ("(struct meters (len (__xa_ntbase f64)))")(),
            "Phase21 t21a --macroexpand prints the carrier"
        ),
        a__ok(
            Linker("--manifest", al_nth(0, P1), "--out-elf", al_nth(2, P1), "--compiler", Comp, "--cache-dir", al_nth(1, P1), "--workers", "2"),
            ("Built ")(),
            "Phase21 t21a first-class helpers of a declaration-only unit build"
        ),
        xat_call_ok(
            al_nth(2, P1),
            "main",
            "42",
            "Phase21 t21a first-class helpers of a declaration-only unit run"
        ),
        a__ok(
            Linker("--manifest", al_nth(0, P2), "--out-elf", al_nth(2, P2), "--compiler", Comp, "--cache-dir", al_nth(1, P2), "--workers", "2"),
            ("Built ")(),
            "Phase21 t21a first-class exported module helpers build"
        ),
        xat_call_ok(al_nth(2, P2), "main", "42", "Phase21 t21a first-class exported module helpers run"),
        a__fail(
            Cli("--compiler", Comp, "--no-typecheck", "--file", Big, "--run", "main"),
            ("Runtime type error")(),
            "Phase21 t21a BigInt literal keeps the i64 guard (--no-typecheck)"
        ),
        a__exact(
            Comp("--call", "xa-nte-valid-meta-p", "--args", "((__xa_newtype_meta \"evil\" 0 () (__xa_ntwrap evil 1) \"val\" nil))"),
            "nil",
            "Phase21 t21a compiler rejects an XIF newtype record with an internal base"
        ),
        a__exact(
            Comp("--call", "xa-nte-valid-meta-p", "--args", "((__xa_newtype_meta \"Upper\" 0 () i64 \"val\" nil))"),
            "nil",
            "Phase21 t21a compiler rejects an XIF newtype record with an uppercase name"
        ),
        a__fail(
            Comp("--call", "xa-xao-unpack-extforms", "--args", "((nil ((xif-unit 0 t) (xif-meta (__xa_xif_feat \"t21\")) (xif-meta (__xa_newtype_meta \"userid\" 0 () i64 \"val\" nil)) (xif-unit 1 nil) (xif-meta (__xa_struct_meta \"holder\" 1 (1) 0 (userid) nil)))))"),
            ("without the t21 marker")(),
            "Phase21 t21a unmarked struct record over a newtype"
        )
    ).

%% Phase 21 entry of Wave-T21 Pillar A: the zero-cost AIR identity gate, the cross-unit newtype builds and the
%% flag-dependent checks.
% !caps: (!fs !exec)
xat_t21a_run(Cfg, Td) ->
    case xat_t21a_air_loop(
        maps:get("cli", Cfg, nil),
        maps:get("compiler", Cfg, nil),
        Td,
        xat_t21a_air_pairs(),
        nil
    ) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xat_t21a_xif_run(Cfg, Td) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case xat_t21a_flags_run(Cfg, Td) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case xat_t21a_helper_run(Cfg, Td) of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    case xat_t21a_helper_xunit_run(Cfg, Td) of
                                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                        _ ->
                                            case xat_t21a_std_xunit_run(Cfg, Td) of
                                                AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                _ ->
                                                    case xat_t21a_helper_parity_run(Cfg, Td) of
                                                        AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
                                                        _ ->
                                                            case xat_t21a_alias_run(Cfg, Td) of
                                                                AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8;
                                                                _ ->
                                                                    xat_t21a_extern_run(Cfg, Td)
                                                            end
                                                    end
                                            end
                                    end
                            end
                    end
            end
    end.

%% Message of the generated-helper collision diagnostic for helper `h` of newtype `n`.
% local
% -spec xat_t21a_clash_msg(string(), string()) -> string().
xat_t21a_clash_msg(H, N) ->
    ("newtype: helper " ++ H ++ " of newtype " ++ N ++ " collides with another definition of " ++ H ++ " in this unit").

%% Generated helper names are the newtype's own: the compiler and the evaluator both reject a unit that defines one
%% again (a user `def` in either order, a struct accessor, an ADT constructor, another newtype's helper, a module
%% `def`), since erasure rewrites every call of the name to the helper; an affine newtype generates no `<n>-p`.
% local
% !caps: (!fs !exec)
xat_t21a_helper_run(Cfg, Td) ->
    Cli = maps:get("cli", Cfg, nil),
    Comp = maps:get("compiler", Cfg, nil),
    Ev = maps:get("eval", Cfg, nil),
    H1 = xat_put_file(
        Td,
        "t21a_helper_redef_rej.aln",
        "(newtype UserId i64)\n(def userid-val ((x UserId)) -> str \"hello\")\n(def main () (len (userid-val (make-userid 5))))\n"
    ),
    H2 = xat_put_file(
        Td,
        "t21a_helper_redef_first_rej.aln",
        "(def make-userid ((x i64)) -> str \"hello\")\n(newtype UserId i64)\n(def main () (len (make-userid 5)))\n"
    ),
    H3 = xat_put_file(
        Td,
        "t21a_helper_struct_clash_rej.aln",
        "(newtype UserId i64)\n(struct Make (userid str))\n(def main () (make-userid (make-make \"s\")))\n"
    ),
    H4 = xat_put_file(
        Td,
        "t21a_helper_adt_clash_rej.aln",
        "(data Shape (Userid-with-val (r i64)))\n(newtype UserId i64)\n(def main () (userid-with-val 5))\n"
    ),
    H5 = xat_put_file(
        Td,
        "t21a_helper_nt_clash_rej.aln",
        "(newtype A-B str c)\n(newtype A i64 b-c)\n(def main () (a-b-c (make-a 5)))\n"
    ),
    H6 = xat_put_file(
        Td,
        "t21a_helper_module_redef_rej.aln",
        "(module acct (export UserId make-userid userid-p)\n  (newtype UserId i64)\n  (def userid-p ((u UserId)) -> str \"user\"))\n(import acct)\n(def main () (userid-p (make-userid 1)))\n"
    ),
    H7 = xat_put_file(
        Td,
        "t21a_helper_affine_pred_ok.aln",
        "(newtype Buf !i64-vec)\n(def buf-p ((x any)) -> str \"user\")\n(def main () (list (buf-p 1) (i64-vec-len (buf-val (make-buf (i64-vec-make 3 7))))))\n"
    ),
    xat_checks(
        a__fail(
            Cli("--compiler", Comp, "--file", H1, "--run", "main"),
            (xat_t21a_clash_msg("userid-val", "userid"))(),
            "Phase21 t21a helper redefinition (compiler)"
        ),
        a__fail(
            Cli("--compiler", Comp, "--no-typecheck", "-O2", "--file", H1, "--run", "main"),
            (xat_t21a_clash_msg("userid-val", "userid"))(),
            "Phase21 t21a helper redefinition (compiler --no-typecheck -O2)"
        ),
        a__fail(
            Ev("--eval-file", H1, "--call", "main"),
            (xat_t21a_clash_msg("userid-val", "userid"))(),
            "Phase21 t21a helper redefinition (evaluator)"
        ),
        a__fail(
            Cli("--compiler", Comp, "--file", H2, "--run", "main"),
            (xat_t21a_clash_msg("make-userid", "userid"))(),
            "Phase21 t21a helper defined before its newtype (compiler)"
        ),
        a__fail(
            Ev("--eval-file", H2, "--call", "main"),
            (xat_t21a_clash_msg("make-userid", "userid"))(),
            "Phase21 t21a helper defined before its newtype (evaluator)"
        ),
        a__fail(
            Cli("--compiler", Comp, "--file", H3, "--run", "main"),
            (xat_t21a_clash_msg("make-userid", "userid"))(),
            "Phase21 t21a struct accessor named like a helper (compiler)"
        ),
        a__fail(
            Ev("--eval-file", H3, "--call", "main"),
            (xat_t21a_clash_msg("make-userid", "userid"))(),
            "Phase21 t21a struct accessor named like a helper (evaluator)"
        ),
        a__fail(
            Cli("--compiler", Comp, "--file", H4, "--run", "main"),
            (xat_t21a_clash_msg("userid-with-val", "userid"))(),
            "Phase21 t21a ADT constructor named like a helper (compiler)"
        ),
        a__fail(
            Ev("--eval-file", H4, "--call", "main"),
            (xat_t21a_clash_msg("userid-with-val", "userid"))(),
            "Phase21 t21a ADT constructor named like a helper (evaluator)"
        ),
        a__fail(
            Cli("--compiler", Comp, "--file", H5, "--run", "main"),
            (xat_t21a_clash_msg("a-b-c", "a"))(),
            "Phase21 t21a two newtypes generating one helper (compiler)"
        ),
        a__fail(
            Ev("--eval-file", H5, "--call", "main"),
            (xat_t21a_clash_msg("a-b-c", "a"))(),
            "Phase21 t21a two newtypes generating one helper (evaluator)"
        ),
        a__fail(
            Cli("--compiler", Comp, "--file", H6, "--run", "main"),
            (xat_t21a_clash_msg("acct/userid-p", "acct/userid"))(),
            "Phase21 t21a module def named like a helper (compiler)"
        ),
        a__fail(
            Ev("--eval-file", H6, "--call", "main"),
            (xat_t21a_clash_msg("acct/userid-p", "acct/userid"))(),
            "Phase21 t21a module def named like a helper (evaluator)"
        ),
        a__ok(
            Cli("--compiler", Comp, "-O2", "--file", H7, "--run", "main"),
            ("(\"user\" 3)")(),
            "Phase21 t21a affine newtype leaves <n>-p free (compiler)"
        ),
        a__ok(
            Ev("--eval-file", H7, "--call", "main"),
            ("(\"user\" 3)")(),
            "Phase21 t21a affine newtype leaves <n>-p free (evaluator)"
        )
    ).

%% One two-unit project: unit `uid.aln` declares `UserId` (no module, so every unit sees its helpers) and `main.aln`
%% is `main`; returns `(manifest cache out)`.
% local
% !caps: (!fs !exec)
% -spec xat_t21a_uid_project(string(), string(), string()) -> any().
xat_t21a_uid_project(Td, Sub, Main) ->
    xat_t21a_project(
        Td,
        Sub,
        [
            al_cons("uid.aln", "(newtype UserId i64)\n(def mk ((n i64)) -> UserId (make-userid n))\n"),
            al_cons("main.aln", Main)
        ]
    ).

%% Builds one project with `alien-link`.
% local
% !caps: !exec
% -spec xat_t21a_link(any(), list()) -> any().
xat_t21a_link(Cfg, P) ->
    sys_exec(
        [
            maps:get("linker", Cfg, nil),
            "--manifest",
            al_nth(0, P),
            "--out-elf",
            al_nth(2, P),
            "--compiler",
            maps:get("compiler", Cfg, nil),
            "--cache-dir",
            al_nth(1, P),
            "--workers",
            "2"
        ],
        ""
    ).

%% Nil when building project `p` fails with the helper collision diagnostic for helper `h` of `userid`, else a failure.
% local
% !caps: !exec
% -spec xat_t21a_link_clash(any(), list(), string(), string()) -> any().
xat_t21a_link_clash(Cfg, P, H, Lbl) ->
    Res = xat_t21a_link(Cfg, P),
    Out = (al_car(al_cdr(Res)) ++ al_nth(2, Res)),
    case (al_car(Res) =:= 0) of
        true -> (Lbl ++ ": expected a build failure, got rc 0");
        false -> case (not al_truthy(xat_contains(Out, xat_t21a_clash_msg(H, "userid")))) of
            true -> (Lbl ++ ": missing the collision diagnostic in: " ++ xat_trunc(Out, 200));
            false -> nil
        end
    end.

%% Nil when building project `p` fails with a diagnostic containing `msg`, else a failure message.
% local
% !caps: !exec
% -spec xat_t21a_link_msg(any(), list(), string(), string()) -> any().
xat_t21a_link_msg(Cfg, P, Msg, Lbl) ->
    Res = xat_t21a_link(Cfg, P),
    Out = (al_car(al_cdr(Res)) ++ al_nth(2, Res)),
    case (al_car(Res) =:= 0) of
        true -> (Lbl ++ ": expected a build failure, got rc 0");
        false -> case (not al_truthy(xat_contains(Out, Msg))) of
            true -> (Lbl ++ ": missing " ++ Msg ++ " in: " ++ xat_trunc(Out, 200));
            false -> nil
        end
    end.

%% Nil when project `p` builds and its `main` prints `want`, else a failure message.
% local
% !caps: !exec
% -spec xat_t21a_link_run(any(), list(), string(), string()) -> any().
xat_t21a_link_run(Cfg, P, Want, Lbl) ->
    Res = xat_t21a_link(Cfg, P),
    case (al_car(Res) =:= 0) of
        true -> xat_call_ok(al_nth(2, P), "main", Want, (Lbl ++ " run"));
        false -> (Lbl ++ " build: " ++ xat_trunc((al_car(al_cdr(Res)) ++ al_nth(2, Res)), 200))
    end.

%% A generated struct, ADT or newtype helper that shadows a stdlib function overrides it in every unit linked with it,
%% as a top-level `def` does: a sibling's call at the stdlib arity is the single-unit arity error instead of a runtime
%% type error in the linked program, and the helper's own arity links (a struct accessor `get-or` was rejected).
% local
% !caps: (!fs !exec)
xat_t21a_std_xunit_run(Cfg, Td) ->
    Nt = "(newtype Get i64 or)\n(def mk ((n i64)) -> Get (make-get n))\n",
    St = "(struct Get (or i64))\n(def mk ((n i64)) -> Get (make-Get n))\n",
    Am = "Arity mismatch: get-or expects 1 argument, got 3",
    P1 = xat_t21a_project(
        Td,
        "t21a_xunit_std_shadow_nt_rej",
        [al_cons("g.aln", Nt), al_cons("main.aln", "(def main () (get-or (put (map) 1 2) 1 9))\n")]
    ),
    P2 = xat_t21a_project(
        Td,
        "t21a_xunit_std_shadow_third_rej",
        [
            al_cons("g.aln", Nt),
            al_cons("u.aln", "(def use-std () (get-or (map) 1 9))\n"),
            al_cons("main.aln", "(def main () (use-std))\n")
        ]
    ),
    P3 = xat_t21a_project(
        Td,
        "t21a_xunit_std_shadow_struct_rej",
        [al_cons("g.aln", St), al_cons("main.aln", "(def main () (get-or (map) 1 9))\n")]
    ),
    P4 = xat_t21a_project(
        Td,
        "t21a_xunit_std_shadow_adt_rej",
        [
            al_cons("g.aln", "(data Res (Get (or i64)) (Nope))\n"),
            al_cons("main.aln", "(def main () (get-or (map) 1 9))\n")
        ]
    ),
    P5 = xat_t21a_project(
        Td,
        "t21a_xunit_std_shadow_struct_ok",
        [
            al_cons("g.aln", St),
            al_cons("main.aln", "(def main () (list (get-or (mk 5)) (get-or (make-Get 6))))\n")
        ]
    ),
    P6 = xat_t21a_project(
        Td,
        "t21a_xunit_std_shadow_nt_ok",
        [
            al_cons("g.aln", Nt),
            al_cons("main.aln", "(def main () (list (get-or (mk 5)) (get-or (make-get 6))))\n")
        ]
    ),
    P7 = xat_t21a_project(
        Td,
        "t21a_xunit_std_private_ok",
        [
            al_cons("g.aln", "(def- get-or ((x i64)) -> i64 x)\n(def mk () (get-or 1))\n"),
            al_cons("main.aln", "(def main () (list (mk) (get-or (put (map) 1 2) 1 9)))\n")
        ]
    ),
    xat_checks(
        xat_t21a_link_msg(
            Cfg,
            P1,
            Am,
            "Phase21 t21a cross-unit newtype helper over a stdlib name, stdlib arity"
        ),
        xat_t21a_link_msg(
            Cfg,
            P2,
            Am,
            "Phase21 t21a third-unit call at the stdlib arity of a shadowed name"
        ),
        xat_t21a_link_msg(
            Cfg,
            P3,
            Am,
            "Phase21 t21a cross-unit struct accessor over a stdlib name, stdlib arity"
        ),
        xat_t21a_link_msg(
            Cfg,
            P4,
            Am,
            "Phase21 t21a cross-unit ADT accessor over a stdlib name, stdlib arity"
        ),
        xat_t21a_link_run(Cfg, P5, "(5 6)", "Phase21 t21a cross-unit struct accessor over a stdlib name"),
        xat_t21a_link_run(Cfg, P6, "(5 6)", "Phase21 t21a cross-unit newtype accessor over a stdlib name"),
        xat_t21a_link_run(Cfg, P7, "(1 2)", "Phase21 t21a a def- over a stdlib name stays unit-private")
    ).

%% Separately compiled units see every sibling newtype's helpers and erase their calls, so a `def-` (unit-private, no
%% link-time duplicate) or `def` of an imported helper name is the same collision as in one unit, with or without a
%% local newtype; a local newtype keeps the imported names, so an imported accessor still borrows.
% local
% !caps: (!fs !exec)
xat_t21a_helper_xunit_run(Cfg, Td) ->
    P1 = xat_t21a_uid_project(
        Td,
        "t21a_xunit_priv_acc_rej",
        "(def- userid-val ((x UserId)) -> str \"hijack\")\n(def main () (len (userid-val (mk 5))))\n"
    ),
    P2 = xat_t21a_uid_project(
        Td,
        "t21a_xunit_priv_ctor_rej",
        "(def- make-userid ((x i64)) -> str \"hijack\")\n(def main () (len (make-userid 5)))\n"
    ),
    P3 = xat_t21a_uid_project(
        Td,
        "t21a_xunit_priv_pred_rej",
        "(def- userid-p ((x UserId)) -> str \"hijack\")\n(def main () (len (userid-p (mk 5))))\n"
    ),
    P4 = xat_t21a_uid_project(
        Td,
        "t21a_xunit_pub_acc_rej",
        "(def userid-val ((x UserId)) -> str \"hijack\")\n(def main () (len (userid-val (mk 5))))\n"
    ),
    P5 = xat_t21a_uid_project(
        Td,
        "t21a_xunit_local_nt_rej",
        "(newtype Other i64)\n(def- userid-val ((x UserId)) -> str \"hijack\")\n(def main () (len (userid-val (mk 5))))\n"
    ),
    P6 = xat_t21a_project(
        Td,
        "t21a_xunit_local_nt_borrow_ok",
        [
            al_cons("buf.aln", "(newtype Buf (!vec i64))\n"),
            al_cons("main.aln", "(newtype Other i64)\n(def- peek ((b &Buf)) -> i64 (vec-ref (buf-val b) 0))\n(def- run ((b Buf)) -> i64 (let ((x (peek b))) (+ x (vec-ref (buf-val b) 1))))\n(def main () (run (make-buf (vec-make 3 5))))\n")
        ]
    ),
    R6 = xat_t21a_link(Cfg, P6),
    xat_checks(
        xat_t21a_link_clash(Cfg, P1, "userid-val", "Phase21 t21a cross-unit def- of an imported accessor"),
        xat_t21a_link_clash(
            Cfg,
            P2,
            "make-userid",
            "Phase21 t21a cross-unit def- of an imported constructor"
        ),
        xat_t21a_link_clash(Cfg, P3, "userid-p", "Phase21 t21a cross-unit def- of an imported predicate"),
        xat_t21a_link_clash(Cfg, P4, "userid-val", "Phase21 t21a cross-unit def of an imported accessor"),
        xat_t21a_link_clash(
            Cfg,
            P5,
            "userid-val",
            "Phase21 t21a cross-unit def- of an imported accessor next to a local newtype"
        ),
        case (al_car(R6) =:= 0) of
            true -> nil;
            false -> ("Phase21 t21a cross-unit borrow next to a local newtype build: " ++ xat_trunc((al_car(al_cdr(R6)) ++ al_nth(2, R6)), 200))
        end,
        xat_call_ok(
            al_nth(2, P6),
            "main",
            "10",
            "Phase21 t21a cross-unit borrow next to a local newtype run"
        )
    ).

%% Compiler and evaluator agree on the remaining helper cases: a newtype whose constructor and accessor share a name,
%% helpers shadowing stdlib functions, an affine base reached through a type alias (an alias naming a newtype stands for
%% that newtype, so `Buf` over it is affine and leaves `buf-p` free) and an extern-c binding named like a helper (the
%% `--out-obj` error).
% local
% !caps: (!fs !exec)
xat_t21a_helper_parity_run(Cfg, Td) ->
    Cli = maps:get("cli", Cfg, nil),
    Comp = maps:get("compiler", Cfg, nil),
    Ev = maps:get("eval", Cfg, nil),
    S1 = xat_put_file(
        Td,
        "t21a_helper_self_clash_rej.aln",
        "(newtype Make i64 make)\n(def main () (make-make (make-make 5)))\n"
    ),
    S2 = xat_put_file(
        Td,
        "t21a_helper_self_clash_refined_rej.aln",
        "(newtype Make (i64 p (> p 0)) make)\n(def main () (make-make 5))\n"
    ),
    G1 = xat_put_file(
        Td,
        "t21a_helper_std_shadow_ok.aln",
        "(newtype Get i64 or)\n(newtype Try i64 parse-lisp)\n(def main () (list (get-or (make-get 42)) (try-parse-lisp (make-try 7))))\n"
    ),
    A1 = xat_put_file(
        Td,
        "t21a_helper_alias_affine_ok.aln",
        "(type MyVec !i64-vec)\n(newtype Buf MyVec)\n(newtype Buf2 Buf)\n(def buf-p ((x any)) -> str \"ok\")\n(def buf2-p ((x any)) -> str \"ok2\")\n(def- fill ((b !Buf)) -> Buf (make-buf (i64-vec-set (buf-val b) 0 9)))\n(def main () (list (buf-p 1) (buf2-p 2) (i64-vec-ref (buf-val (fill (make-buf (i64-vec-make 3 7)))) 0)))\n"
    ),
    A2 = xat_put_file(
        Td,
        "t21a_helper_alias_newtype_ok.aln",
        "(newtype Inner !i64-vec)\n(type Al Inner)\n(newtype Buf Al)\n(def buf-p ((x any)) -> str \"ok\")\n(def main () (buf-p 1))\n"
    ),
    X1 = xat_put_file(
        Td,
        "t21a_helper_extern_c_rej.aln",
        "(newtype UserId i64)\n(extern-c userid-val \"my_c_fn\" ((x i64)) -> i64)\n(def main () 42)\n"
    ),
    Xm = "FFI error: extern-c binding userid-val collides with a defined function",
    xat_checks(
        a__fail(
            Cli("--compiler", Comp, "--file", S1, "--run", "main"),
            (xat_t21a_clash_msg("make-make", "make"))(),
            "Phase21 t21a helper self-collision (compiler)"
        ),
        a__fail(
            Ev("--eval-file", S1, "--call", "main"),
            (xat_t21a_clash_msg("make-make", "make"))(),
            "Phase21 t21a helper self-collision (evaluator)"
        ),
        a__fail(
            Cli("--compiler", Comp, "--file", S2, "--run", "main"),
            (xat_t21a_clash_msg("make-make", "make"))(),
            "Phase21 t21a refined helper self-collision (compiler)"
        ),
        a__fail(
            Ev("--eval-file", S2, "--call", "main"),
            (xat_t21a_clash_msg("make-make", "make"))(),
            "Phase21 t21a refined helper self-collision (evaluator)"
        ),
        a__ok(
            Cli("--compiler", Comp, "--file", G1, "--run", "main"),
            ("(42 7)")(),
            "Phase21 t21a helpers shadowing stdlib names (compiler)"
        ),
        a__ok(
            Cli("--compiler", Comp, "-O2", "--file", G1, "--run", "main"),
            ("(42 7)")(),
            "Phase21 t21a helpers shadowing stdlib names (compiler -O2)"
        ),
        a__ok(
            Ev("--eval-file", G1, "--call", "main"),
            ("(42 7)")(),
            "Phase21 t21a helpers shadowing stdlib names (evaluator)"
        ),
        a__ok(
            Cli("--compiler", Comp, "--file", A1, "--run", "main"),
            ("(\"ok\" \"ok2\" 9)")(),
            "Phase21 t21a affine newtype through an alias (compiler)"
        ),
        a__ok(
            Ev("--eval-file", A1, "--call", "main"),
            ("(\"ok\" \"ok2\" 9)")(),
            "Phase21 t21a affine newtype through an alias (evaluator)"
        ),
        a__ok(
            Cli("--compiler", Comp, "--file", A2, "--run", "main"),
            ("\"ok\"")(),
            "Phase21 t21a alias naming an affine newtype (compiler)"
        ),
        a__ok(
            Ev("--eval-file", A2, "--call", "main"),
            ("\"ok\"")(),
            "Phase21 t21a alias naming an affine newtype (evaluator)"
        ),
        a__fail(
            Cli("--compiler", Comp, "--file", X1, "--out-obj", xat_path_join(Td, "t21a_helper_extern_c_rej.o")),
            Xm(),
            "Phase21 t21a extern-c named like a helper (compiler --out-obj)"
        ),
        a__fail(
            Ev("--eval-file", X1, "--call", "main"),
            Xm(),
            "Phase21 t21a extern-c named like a helper (evaluator)"
        )
    ).

%% A `(type U UserId)` alias stands for the newtype itself in every type position: parameters, returns, struct and
%% ADT fields, nested aliases and module exports keep `U` nominal, and an alias of an affine newtype stays affine (a
%% double use is the uniqueness error of the newtype, `!Buf` over it updates in place); the compiler used to read it
%% as the newtype's carrier struct (`expected userid, got struct:userid`).
% local
% !caps: (!fs !exec)
xat_t21a_alias_run(Cfg, Td) ->
    Cli = maps:get("cli", Cfg, nil),
    Comp = maps:get("compiler", Cfg, nil),
    Ev = maps:get("eval", Cfg, nil),
    N1 = xat_put_file(
        Td,
        "t21a_alias_nominal_ok.aln",
        ("(newtype UserId i64)\n(type U UserId)\n(type (Pr a) (pair U a))\n(struct Box (u U))\n(data Sh (Ci (r U)) (No))\n" ++ ("(module acct (export Id2 Id2b make-id2 id2-val) (newtype Id2 i64) (type Id2b Id2))\n(import acct)\n" ++ ("(def f ((x U) (p (Pr str))) -> U (make-userid (+ (userid-val x) (userid-val (car p)))))\n(def g ((x Id2b)) -> i64 (id2-val x))\n" ++ "(def main () (list (userid-val (f (make-userid 1) (cons (make-userid 2) \"s\"))) (userid-val (Box-u (make-Box (make-userid 4)))) (match (Ci (make-userid 5)) ((Ci r) (userid-val r)) ((No) 0)) (g (make-id2 6))))\n")))
    ),
    N2 = xat_put_file(
        Td,
        "t21a_alias_nominal_rej.aln",
        "(newtype UserId i64)\n(type U UserId)\n(def f ((x U)) -> i64 (userid-val x))\n(def main () (f 5))\n"
    ),
    N3 = xat_put_file(
        Td,
        "t21a_alias_affine_reuse_rej.aln",
        "(newtype Inner !i64-vec)\n(type Al Inner)\n(def f ((x Al)) -> (list i64) (let ((y x)) (list (i64-vec-ref (inner-val x) 0) (i64-vec-ref (inner-val y) 0))))\n(def main () (f (make-inner (i64-vec-make 3 7))))\n"
    ),
    N4 = xat_put_file(
        Td,
        "t21a_alias_affine_chain_ok.aln",
        "(newtype Inner !i64-vec)\n(type Al Inner)\n(newtype Buf Al)\n(def- fill ((b !Buf)) -> Buf (make-buf (make-inner (i64-vec-set (inner-val (buf-val b)) 0 9))))\n(def main () (i64-vec-ref (inner-val (buf-val (fill (make-buf (make-inner (i64-vec-make 3 7)))))) 0))\n"
    ),
    xat_checks(
        a__ok(
            Cli("--compiler", Comp, "--file", N1, "--run", "main"),
            ("(3 4 5 6)")(),
            "Phase21 t21a alias of a newtype (compiler)"
        ),
        a__ok(
            Cli("--compiler", Comp, "-O2", "--file", N1, "--run", "main"),
            ("(3 4 5 6)")(),
            "Phase21 t21a alias of a newtype (compiler -O2)"
        ),
        a__ok(
            Ev("--eval-file", N1, "--call", "main"),
            ("(3 4 5 6)")(),
            "Phase21 t21a alias of a newtype (evaluator)"
        ),
        a__fail(
            Cli("--compiler", Comp, "--file", N2, "--run", "main"),
            ("argument to f expected userid, got i64")(),
            "Phase21 t21a alias of a newtype stays nominal"
        ),
        a__fail(
            Cli("--compiler", Comp, "--file", N3, "--run", "main"),
            ("Uniqueness error: use after consume of x")(),
            "Phase21 t21a alias of an affine newtype keeps its uniqueness"
        ),
        a__ok(
            Cli("--compiler", Comp, "-O2", "--file", N4, "--run", "main"),
            ("9")(),
            "Phase21 t21a affine newtype over an alias (compiler)"
        ),
        a__ok(
            Ev("--eval-file", N4, "--call", "main"),
            ("9")(),
            "Phase21 t21a affine newtype over an alias (evaluator)"
        )
    ).

%% FFI validation rejects an extern-c binding named like any function the unit defines, in either order: a `def`, a
%% struct, ADT or newtype helper, or a public stdlib function; `alien-eval` raises the compiler's `--out-obj` error for
%% each (it used to accept every case but the newtype helper).
% local
% !caps: (!fs !exec)
xat_t21a_extern_run(Cfg, Td) ->
    Cli = maps:get("cli", Cfg, nil),
    Comp = maps:get("compiler", Cfg, nil),
    Ev = maps:get("eval", Cfg, nil),
    Cases = [
        [
            "def",
            "foo",
            "(def foo ((x i64)) -> i64 x)\n(extern-c foo \"my_c_fn\" ((x i64)) -> i64)\n(def main () 42)\n"
        ],
        [
            "def_after",
            "foo",
            "(extern-c foo \"my_c_fn\" ((x i64)) -> i64)\n(def foo ((x i64)) -> i64 x)\n(def main () 42)\n"
        ],
        [
            "struct",
            "p-x",
            "(struct P (x i64))\n(extern-c p-x \"my_c_fn\" ((x i64)) -> i64)\n(def main () 42)\n"
        ],
        [
            "adt",
            "circle",
            "(data Sh (Circle (r i64)) (Sq (s i64)))\n(extern-c circle \"my_c_fn\" ((x i64)) -> i64)\n(def main () 42)\n"
        ],
        ["std", "vec-get-or", "(extern-c vec-get-or \"my_c_fn\" ((x i64)) -> i64)\n(def main () 42)\n"]
    ],
    xat_t21a_extern_loop(Cli, Comp, Ev, Td, Cases, nil).

%% One compiler `--out-obj` and one evaluator check per `(tag name source)` case of `xat-t21a-extern-run`.
% local
% !caps: (!fs !exec)
% -spec xat_t21a_extern_loop(string(), string(), string(), string(), any(), list()) -> any().
xat_t21a_extern_loop(Cli, Comp, Ev, Td, Cases, Acc) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> xat_first_err(lists:reverse(Acc));
        false ->
            C = al_car(Cases),
            F = xat_put_file(Td, ("t21a_extern_c_" ++ (al_car(C) ++ "_rej.aln")), al_nth(2, C)),
            Msg = ("FFI error: extern-c binding " ++ (al_nth(1, C) ++ " collides with a defined function")),
            Lbl = ("Phase21 t21a extern-c named like a " ++ al_car(C)),
            xat_t21a_extern_loop(
                Cli,
                Comp,
                Ev,
                Td,
                al_cdr(Cases),
                al_cons(xat_checks(
                    a__fail(
                        Cli("--compiler", Comp, "--file", F, "--out-obj", (F ++ ".o")),
                        Msg(),
                        (Lbl ++ " (compiler --out-obj)")
                    ),
                    a__fail(Ev("--eval-file", F, "--call", "main"), Msg(), (Lbl ++ " (evaluator)"))
                ), Acc)
            )
    end.

%% Phase 0 Wave-T21 source guard: compiler modules stay Stage-0 compliant, so no top-level form of the assembled
%% compiler may be a `newtype` declaration (Stage-0 rejects a reached one); returns nil or a diagnostic.
xat_phase0_t21a_guard(Forms) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Forms)) andalso
            is_atom(al_car(al_car(Forms))) andalso
            (not al_null(al_car(al_car(Forms)))) andalso
            (string:lowercase(al_str(al_car(al_car(Forms)))) =:= "newtype")) of
            true -> "compiler modules may not use Wave-T21 forms: a (newtype ...) declaration was found";
            false -> xat_phase0_t21a_guard(al_cdr(Forms))
        end
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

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

