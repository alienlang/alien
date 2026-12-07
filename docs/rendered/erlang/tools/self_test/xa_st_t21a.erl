% [Alien pure view (erlang) | 13 fns, 0 structs | 8 effectful]
% effects: sys-exec=2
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
                    xat_t21a_flags_run(Cfg, Td)
            end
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

