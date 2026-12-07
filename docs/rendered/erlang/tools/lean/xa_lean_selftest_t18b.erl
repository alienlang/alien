% [Alien pure view (erlang) | 10 fns, 0 structs | 2 effectful]
-module(alien_mod).
-export([xal_st_prep_t18b/3, xal_st_finish_t18b/5]).

%% Shared Store prelude: effect-parameterized trait with pure Mem and impure Disk (!fs) impls.
% local
% -spec xal_st_t18b_store() -> string().
xal_st_t18b_store() ->
    ("(trait (Store s !e) (store-get ((x s) (k str)) -> i64 !e))\n" ++ "(struct Mem (v i64))\n" ++ "(struct Disk (v i64))\n" ++ "(impl (Store Mem) (def store-get ((x Mem) (k str)) -> i64 (if (> (Mem-v x) 0) 1 0)))\n" ++ "(impl (Store Disk !fs) (def store-get ((x Disk) (k str)) -> i64 !fs (progn (read-file k) 0)))\n").

%% Shared Source prelude for dyn fail-closed tests.
% local
% -spec xal_st_t18b_source() -> string().
xal_st_t18b_source() ->
    ("(trait (Source s !e) (read-key ((x s) (k str)) -> i64 !e))\n" ++ "(struct Mem (v i64))\n" ++ "(struct Disk (v i64))\n" ++ "(impl (Source Mem) (def read-key ((x Mem) (k str)) -> i64 (if (> (Mem-v x) 0) 1 0)))\n" ++ "(impl (Source Disk !fs) (def read-key ((x Disk) (k str)) -> i64 !fs (progn (read-file k) 0)))\n").

%% Wave-T18B whole-file positive program: pure effect-trait instances, :where generic, parameterized impl,
%% associated types, supertrait default method, and unreached effectful shell using Disk + dyn.
% local
% -spec xal_st_t18b_pos_src() -> string().
xal_st_t18b_pos_src() ->
    (xal_st_t18b_store() ++ "(struct (Cached s) (inner s))\n" ++ "(impl (s !e :where (Store s !e)) (Store (Cached s) !e)\n" ++ "  (def store-get ((x (Cached s)) (k str)) -> i64 !e (+ 1 (store-get (Cached-inner x) k))))\n" ++ "(def (lookup a !e :where (Store a !e)) ((s a) (k str)) -> i64 !e (store-get s k))\n" ++ "(trait (Store2 s !e) :super (Store s !e)\n" ++ "  (def store-twice ((x s) (k str)) -> i64 !e (+ (store-get x k) (store-get x k))))\n" ++ "(impl (Store2 Mem))\n" ++ "(trait (Seq s !e) (:type Elem) (seq-head ((xs s)) -> Elem !e))\n" ++ "(struct MemSeq (xs (list i64)))\n" ++ "(struct DiskSeq (v i64))\n" ++ "(impl (Seq MemSeq) (:type Elem i64) (def seq-head ((xs MemSeq)) -> i64 (len (MemSeq-xs xs))))\n" ++ "(impl (Seq DiskSeq !fs) (:type Elem i64) (def seq-head ((xs DiskSeq)) -> i64 !fs (progn (read-file \"x\") 0)))\n" ++ "(def (first-i64 c !e :where (Seq c !e) (= (Elem c) i64)) ((xs c)) -> i64 !e (seq-head xs))\n" ++ "(def demo1 ((m Mem)) -> i64 (ensures (>= result 0)) (store-get m \"k\"))\n" ++ "(def demo2 ((m Mem)) -> i64 (ensures (>= result 0)) (lookup m \"k\"))\n" ++ "(def demo3 ((c (Cached Mem))) -> i64 (ensures (>= result 1)) (store-get c \"k\"))\n" ++ "(def demo4 ((m Mem)) -> i64 (ensures (>= result 0)) (store-twice m \"k\"))\n" ++ "(def demo5 ((m MemSeq)) -> i64 (ensures (>= result 0)) (first-i64 m))\n" ++ "(def io-shell ((d Disk) (xs (list (dyn (Store !fs))))) -> i64 !fs (progn (store-get d \"k\") (pack-dyn (Store !fs) d) 0))\n").

%% Module-scoped positive program with effect-parameterized trait, pure+impure impls, and :where generic.
% local
% -spec xal_st_t18b_mod_pos_src() -> string().
xal_st_t18b_mod_pos_src() ->
    ("(module st (export Store store-get Mem make-Mem Mem-v Disk make-Disk lookup)\n" ++ "  (trait (Store s !e) (store-get ((x s) (k str)) -> i64 !e))\n" ++ "  (struct Mem (v i64))\n" ++ "  (struct Disk (v i64))\n" ++ "  (impl (Store Mem) (def store-get ((x Mem) (k str)) -> i64 (if (> (Mem-v x) 0) 1 0)))\n" ++ "  (impl (Store Disk !fs) (def store-get ((x Disk) (k str)) -> i64 !fs (progn (read-file k) 0)))\n" ++ "  (def (lookup a !e :where (Store a !e)) ((s a) (k str)) -> i64 !e (store-get s k)))\n" ++ "(import st)\n" ++ "(def demo ((m Mem)) -> i64 (ensures (>= result 0)) (lookup m \"k\"))\n").

%% Shared program for `--roots` positive (pure-ok) and negative (io-bad, dyn-bad) reachability tests.
% local
% -spec xal_st_t18b_roots_src() -> string().
xal_st_t18b_roots_src() ->
    (xal_st_t18b_store() ++ "(def (lookup a !e :where (Store a !e)) ((s a) (k str)) -> i64 !e (store-get s k))\n" ++ "(def pure-ok ((m Mem)) -> i64 (ensures (>= result 0)) (lookup m \"k\"))\n" ++ "(def io-bad ((d Disk)) -> i64 !fs (lookup d \"k\"))\n" ++ "(def dyn-bad ((d (dyn (Store !fs)))) -> i64 !fs 0)\n").

%% Extraction-time negatives `(vec roots source expected-substr)`: every one must fail with the exact diagnostic.
% local
xal_st_t18b_extract_negs() ->
    St = xal_st_t18b_store(),
    Src = xal_st_t18b_source(),
    Rsrc = xal_st_t18b_roots_src(),
    [
        al_vec([
            nil,
            (St ++ "(def bad ((d Disk)) -> i64 (store-get d \"k\"))"),
            "Trait error: instance store for disk is effectful (!fs) and cannot be extracted"
        ]),
        al_vec([
            nil,
            (St ++ "(def (lookup a !e :where (Store a !e)) ((s a) (k str)) -> i64 !e (store-get s k))" ++ " (def bad ((d Disk)) -> i64 (lookup d \"k\"))"),
            "Trait error: instance store for disk is effectful (!fs) and cannot be extracted"
        ]),
        al_vec([
            nil,
            (St ++ "(struct (Cached s) (inner s))" ++ " (impl (s !e :where (Store s !e)) (Store (Cached s) !e)" ++ "   (def store-get ((x (Cached s)) (k str)) -> i64 !e (store-get (Cached-inner x) k)))" ++ " (def bad ((c (Cached Disk))) -> i64 (store-get c \"k\"))"),
            "Trait error: instance store for (cached disk) is effectful (!fs) and cannot be extracted"
        ]),
        al_vec([
            ["io-bad"],
            Rsrc,
            "Trait error: instance store for disk is effectful (!fs) and cannot be extracted"
        ]),
        al_vec([
            nil,
            ("(trait (Log s !e) (emit ((x s)) -> i64 (!io !e)))" ++ " (struct Mem (v i64))" ++ " (impl (Log Mem) (def emit ((x Mem)) -> i64 !io (progn (print (Mem-v x)) 1)))" ++ " (def bad ((m Mem)) -> i64 (emit m))"),
            "Trait error: instance log for mem is effectful (!io) and cannot be extracted"
        ]),
        al_vec([
            nil,
            (Src ++ "(def bad ((d (dyn Source))) -> i64 0)"),
            "Unmodelled dyn value: (dyn source) has no pack site in the verified program (needed by defun bad)"
        ]),
        al_vec([
            nil,
            (Src ++ "(def bad ((xs (list (dyn (Source !fs))))) -> i64 0)"),
            "Unmodelled dyn value: (dyn source) has no pack site in the verified program (needed by defun bad)"
        ]),
        al_vec([
            nil,
            (Src ++ "(def bad ((d Disk)) -> any (pack-dyn (Source !fs) d))"),
            "Unmodelled dyn value: (dyn source) packs disk, whose method read-key is impure"
        ]),
        al_vec([
            nil,
            (Src ++ "(def bad (m) (pack-dyn (Source !fs) m))"),
            "Unmodelled dyn pack site: cannot determine the concrete type packed at (pack-dyn (source !fs) ...) in defun bad"
        ]),
        al_vec([
            nil,
            (Src ++ "(type DynSrc (dyn Source)) (def bad ((d DynSrc)) -> i64 0)"),
            "Unmodelled dyn value: (dyn source) has no pack site in the verified program"
        ]),
        al_vec([
            nil,
            "(trait (Show s) (shw ((x s)) -> i64)) (struct Pt (x i64)) (impl (Show Pt) (def shw ((x Pt)) -> i64 (Pt-x x))) (def bad ((d (dyn Show))) -> i64 0)",
            "Unmodelled dyn value: (dyn show) has no pack site in the verified program (needed by defun bad)"
        ]),
        al_vec([
            ["dyn-bad"],
            Rsrc,
            "Unmodelled dyn value: (dyn store) has no pack site in the verified program (needed by defun dyn-bad)"
        ]),
        al_vec([
            nil,
            ("(trait (Store s !e) (store-get ((x s) (k str)) -> i64 !e))" ++ " (struct Bad (v i64))" ++ " (def io-helper ((n i64)) -> i64 !io (print n) n)" ++ " (impl (Store Bad) (def store-get ((x Bad) (k str)) -> i64 (io-helper (Bad-v x))))" ++ " (def demo ((b Bad)) -> i64 (store-get b \"k\"))"),
            "io-helper"
        ]),
        al_vec([
            nil,
            ("(trait (Store s !e) (store-get ((x s) (k str)) -> i64 !e))" ++ " (struct Bad (v i64))" ++ " (impl (Store Bad) (def store-get ((x Bad) (k str)) -> i64 (progn (print (Bad-v x)) 1)))" ++ " (def demo ((b Bad)) -> i64 (store-get b \"k\"))"),
            "purity violation"
        ]),
        al_vec([
            nil,
            ("(trait (Store s !e) (store-get ((x s) (k str)) -> i64 !e))" ++ " (struct Disk (v i64))" ++ " (impl (Store Disk !fs) (def store-get ((x Disk) (k str)) -> i64 !fs (progn (read-file k) 0)))" ++ " (def (pure-only a :where (Store a !pure)) ((s a) (k str)) -> i64 (store-get s k))"),
            "Verification target pure-only has zero checked instances"
        ]),
        al_vec([
            nil,
            "(trait (Bad s !io) (m ((x s)) -> i64 !io))",
            "Trait error: invalid effect parameter !io in the header of trait bad"
        ]),
        al_vec([
            nil,
            "(trait (Bad s (!e Show)) (m ((x s)) -> i64 !e))",
            "Trait error: effect parameter !e of trait bad cannot carry trait constraints"
        ]),
        al_vec([
            nil,
            "(trait (Bad s !e) (m ((x s)) -> i64 !z))",
            "Trait error: undeclared effect variable !z in method m of trait bad"
        ]),
        al_vec([
            nil,
            "(trait (Unused s !e) (m ((x s)) -> i64))",
            "Trait error: effect parameter !e of trait unused is not used by any method"
        ]),
        al_vec([
            nil,
            "(trait (Store s !e) (m ((x s)) -> i64 !e)) (struct Mem (v i64)) (impl (Store Mem !e) (def m ((x Mem)) -> i64 !e 1))",
            "Impl error: concrete impl of trait store for mem cannot use effect variable !e"
        ]),
        al_vec([
            nil,
            "(trait (Store s !e) (m ((x s)) -> i64 !e)) (struct Mem (v i64)) (impl (Store Mem) (def m ((x Mem)) -> i64 !io 1))",
            "Impl error: method m of trait store for mem declares effects that differ from the trait"
        ]),
        al_vec([
            nil,
            "(trait (Store s !e) (m ((x s)) -> i64 !e)) (struct (Wrap s) (x s)) (impl (s !e) (Store (Wrap s) !e) (def m ((x (Wrap s))) -> i64 !e 1))",
            "Impl error: effect parameter !e of impl of trait store is not determined by a :where constraint"
        ]),
        al_vec([
            nil,
            (St ++ "(def (bad (a Store)) ((s a)) -> i64 (store-get s \"k\"))"),
            "Type error: constraint (a store) in bad must give the effect arguments of trait store"
        ]),
        al_vec([
            nil,
            ("(trait (Store s !e) (m ((x s)) -> i64 !e)) (struct Mem (v i64))" ++ " (impl (Store Mem) (def m ((x Mem)) -> i64 1))" ++ " (impl (Store Mem !io) (def m ((x Mem)) -> i64 !io 2))"),
            "Impl error: overlapping impls of trait store"
        ]),
        al_vec([
            nil,
            (St ++ "(def (pure-only a :where (Store a !pure)) ((s a) (k str)) -> i64 (store-get s k))" ++ " (def bad ((d Disk)) -> i64 (pure-only d \"k\"))"),
            "Type error: impl store for disk has effects !fs incompatible with !pure required by pure-only (covariant effect parameter !e)"
        ])
    ].

%% Verify every extraction negative fails with its expected substring; returns `(cons ok detail-or-count)`.
% local
% -spec xal_st_t18b_chk_negs(any(), integer()) -> any().
xal_st_t18b_chk_negs(Cases, N) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> al_cons(true, N);
        false ->
            C = al_car(Cases),
            Roots = al_at(C, 0),
            Src = al_at(C, 1),
            Want = al_at(C, 2),
            Pr = xal_parse_lisp(Src),
            case al_null(al_car(Pr)) of
                true -> al_cons(nil, ("parse failed on negative: " ++ al_cdr(Pr)));
                false ->
                    {values, Ok, Msg, _Dc, _Lc} = xal_translate_program_roots(al_cdr(Pr), "T18bNeg", nil, Roots),
                    case al_truthy(Ok) of
                        true -> al_cons(nil, ("accepted negative case: " ++ Src));
                        false -> case (not al_truthy(xal_str_contains_p(Msg, Want))) of
                            true -> al_cons(nil, ("wrong diagnostic (" ++ Msg ++ ") expected (" ++ Want ++ ")"));
                            false -> xal_st_t18b_chk_negs(al_cdr(Cases), al_wrap((N + 1)))
                        end
                    end
            end
    end.

%% Kernel-refuted negative source: false ensures contract over a pure effect-trait call must be refuted by Lean 4.
% local
% -spec xal_st_t18b_kneg_src() -> string().
xal_st_t18b_kneg_src() ->
    (xal_st_t18b_store() ++ "(def bad ((m Mem)) -> i64 (ensures (>= result 5)) (store-get m \"k\"))\n").

%% Prepare Wave-T18B live Lean 4 jobs: whole-file positive, --roots positive, module positive, and kernel negative.
% !caps: !fs
xal_st_prep_t18b(LeanBin, TmpDir, UsePre) ->
    Nr = xal_st_t18b_chk_negs(xal_st_t18b_extract_negs(), 0),
    case al_null(al_car(Nr)) of
        true -> al_vec([done, nil, ("T18B negative extraction failed: " ++ al_cdr(Nr))]);
        false -> case (LeanBin =:= nil orelse LeanBin =:= []) of
            true -> al_vec([skip]);
            false -> P1 = xal_parse_lisp(xal_st_t18b_pos_src()),
            P2 = xal_parse_lisp(xal_st_t18b_roots_src()),
            P3 = xal_parse_lisp(xal_st_t18b_mod_pos_src()),
            P4 = xal_parse_lisp(xal_st_t18b_kneg_src()),
            case (al_null(al_car(P1)) orelse
                al_null(al_car(P2)) orelse
                al_null(al_car(P3)) orelse
                al_null(al_car(P4))) of
                true -> al_vec([done, nil, "T18B positive/kneg source failed to parse"]);
                false -> {values, Ok1, C1, Dc1, _Lc1} = xal_translate_program_opts(al_cdr(P1), "T18bTest", UsePre),
                {values, Ok2, C2, _Dc2, _Lc2} = xal_translate_program_roots(al_cdr(P2), "T18bRootsTest", UsePre, ["pure-ok"]),
                {values, Ok3, C3, _Dc3, _Lc3} = xal_translate_program_opts(al_cdr(P3), "T18bModTest", UsePre),
                {values, Ok4, C4, _Dc4, _Lc4} = xal_translate_program_opts(al_cdr(P4), "T18bKNeg", UsePre),
                case (Ok1 =:= nil orelse Ok1 =:= []) of
                    true -> al_vec([done, nil, ("T18B whole-file positive failed to extract: " ++ C1)]);
                    false -> case (Ok2 =:= nil orelse Ok2 =:= []) of
                        true -> al_vec([done, nil, ("T18B --roots positive failed to extract: " ++ C2)]);
                        false -> case (Ok3 =:= nil orelse Ok3 =:= []) of
                            true -> al_vec([done, nil, ("T18B module positive failed to extract: " ++ C3)]);
                            false -> case (Ok4 =:= nil orelse Ok4 =:= []) of
                                true -> al_vec([done, nil, ("T18B kernel negative failed to extract: " ++ C4)]);
                                false -> F1 = (TmpDir ++ "/t18b_pos.lean"),
                                F2 = (TmpDir ++ "/t18b_roots.lean"),
                                F3 = (TmpDir ++ "/t18b_mod.lean"),
                                F4 = (TmpDir ++ "/t18b_kneg.lean"),
                                HasModel = case (not al_truthy(xal_str_contains_p(C1, "sorry"))) of
                                    true ->
                                        case (not al_truthy(xal_str_contains_p(C2, "sorry"))) of
                                            true ->
                                                case (not al_truthy(xal_str_contains_p(C3, "sorry"))) of
                                                    true ->
                                                        case al_truthy(xal_str_contains_p(C1, "theorem demo1_spec")) of
                                                            true ->
                                                                case al_truthy(xal_str_contains_p(C1, "theorem demo2_spec")) of
                                                                    true ->
                                                                        case al_truthy(xal_str_contains_p(C1, "theorem demo3_spec")) of
                                                                            true ->
                                                                                case al_truthy(xal_str_contains_p(C1, "theorem demo4_spec")) of
                                                                                    true ->
                                                                                        case al_truthy(xal_str_contains_p(C1, "theorem demo5_spec")) of
                                                                                            true ->
                                                                                                case al_truthy(xal_str_contains_p(C2, "theorem pure_ok_spec")) of
                                                                                                    true ->
                                                                                                        xal_str_contains_p(C3, "theorem demo_spec");
                                                                                                    false -> nil
                                                                                                end;
                                                                                            false -> nil
                                                                                        end;
                                                                                    false -> nil
                                                                                end;
                                                                            false -> nil
                                                                        end;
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
                                write_file(F1, C1),
                                write_file(F2, C2),
                                write_file(F3, C3),
                                write_file(F4, C4),
                                al_vec([
                                    run,
                                    [["t18b_pos", F1], ["t18b_roots", F2], ["t18b_mod", F3], ["t18b_kneg", F4]],
                                    al_vec([F1, F2, F3, F4, Dc1, al_cdr(Nr), HasModel])
                                ])
                            end
                        end
                    end
                end
            end
        end
    end.

%% Check live Lean 4.36.0 results for the Wave-T18B suite (0 sorry, 0 sorryAx, 0 warnings, kernel negative refuted).
% !caps: (!io !exec)
xal_st_finish_t18b(LeanBin, TmpDir, Prep, ResMap, UsePre) ->
    Tag = al_at(Prep, 0),
    case (Tag =:= skip) of
        true -> xal_st_skip("t18b-eff-traits-dyn-lean4");
        false -> case (Tag =:= done) of
            true -> xal_st_report("t18b-eff-traits-dyn-lean4", al_at(Prep, 1), al_at(Prep, 2));
            false -> St = al_at(Prep, 2),
            E1 = xal_st_get_lean_res(LeanBin, TmpDir, ResMap, "t18b_pos", al_at(St, 0), UsePre),
            E2 = xal_st_get_lean_res(LeanBin, TmpDir, ResMap, "t18b_roots", al_at(St, 1), UsePre),
            E3 = xal_st_get_lean_res(LeanBin, TmpDir, ResMap, "t18b_mod", al_at(St, 2), UsePre),
            E4 = xal_st_get_lean_res(LeanBin, TmpDir, ResMap, "t18b_kneg", al_at(St, 3), UsePre),
            Ok1 = case (al_nth(0, E1) =:= 0) of
                true ->
                    case al_truthy(xal_st_no_sorry_ax_p(al_nth(1, E1), al_nth(2, E1))) of
                        true ->
                            xal_st_no_warn_p(al_nth(1, E1), al_nth(2, E1));
                        false -> nil
                    end;
                false -> nil
            end,
            Ok2 = case (al_nth(0, E2) =:= 0) of
                true ->
                    case al_truthy(xal_st_no_sorry_ax_p(al_nth(1, E2), al_nth(2, E2))) of
                        true ->
                            xal_st_no_warn_p(al_nth(1, E2), al_nth(2, E2));
                        false -> nil
                    end;
                false -> nil
            end,
            Ok3 = case (al_nth(0, E3) =:= 0) of
                true ->
                    case al_truthy(xal_st_no_sorry_ax_p(al_nth(1, E3), al_nth(2, E3))) of
                        true ->
                            xal_st_no_warn_p(al_nth(1, E3), al_nth(2, E3));
                        false -> nil
                    end;
                false -> nil
            end,
            K4Out = (al_nth(1, E4) ++ "\n" ++ al_nth(2, E4)),
            Ok4 = case (not (al_nth(0, E4) =:= 0)) of
                true ->
                    xal_str_contains_p(K4Out, "unsolved goals");
                false -> nil
            end,
            Pass = case al_truthy(al_at(St, 6)) of
                true ->
                    case al_truthy(Ok1) of
                        true ->
                            case al_truthy(Ok2) of
                                true ->
                                    case al_truthy(Ok3) of true -> Ok4; false -> nil end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            xal_st_report(
                "t18b-eff-traits-dyn-lean4",
                Pass,
                case al_truthy(Pass) of
                    true -> ("exit=0 sorry=0 warnings=0 defuns=" ++ al_str(al_at(St, 4)) ++ " rejected=" ++ al_str(al_at(St, 5)) ++ " roots_ok=t mod_ok=t kernel_refuted=1/1");
                    false ->
                        ("has_model=" ++ case al_truthy(al_at(St, 6)) of
                    true -> "t";
                    false -> "nil"
                end ++ " ok1=" ++ case al_truthy(Ok1) of
                    true -> "t";
                    false -> "nil"
                end ++ " rc1=" ++ al_str(al_nth(0, E1)) ++ " err1=" ++ al_nth(2, E1) ++ " ok2=" ++ case al_truthy(Ok2) of
                    true -> "t";
                    false -> "nil"
                end ++ " rc2=" ++ al_str(al_nth(0, E2)) ++ " err2=" ++ al_nth(2, E2) ++ " ok3=" ++ case al_truthy(Ok3) of
                    true -> "t";
                    false -> "nil"
                end ++ " rc3=" ++ al_str(al_nth(0, E3)) ++ " err3=" ++ al_nth(2, E3) ++ " ok4=" ++ case al_truthy(Ok4) of
                    true -> "t";
                    false -> "nil"
                end ++ " rc4=" ++ al_str(al_nth(0, E4)))
                end
            )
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

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

