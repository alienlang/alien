% [Alien pure view (erlang) | 10 fns, 0 structs | 4 effectful]
-module(alien_mod).
-export([xal_st_prep_t18/3, xal_st_finish_t18/5]).

%% Shared Wave-T18D declarations used across positive and negative suites.
% local
% -spec xal_st_t18_prelude() -> string().
xal_st_t18_prelude() ->
    ("(type Port (i64 p (and (>= p 1) (<= p 65535))))\n" ++ "(type PrivPort (Port q (<= q 1023)))\n" ++ "(type NE (str s (> (string-length s) 0)))\n" ++ "(type PortList (list Port))\n" ++ "(type Config (record (:host NE) (:port Port) (:timeout :opt Port)))\n" ++ "(type Opn (record (:host str) (:port i64) &open))\n" ++ "(type OpnRef (record (:host NE) (:port Port) (:timeout :opt i64) &open))\n").

%% Positive Wave-T18D program: refined list/vec/pvec/map, refined records, and open records.
% local
% -spec xal_st_t18_pos_src() -> string().
xal_st_t18_pos_src() ->
    (xal_st_t18_prelude() ++ "(def first-port ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))\n" ++ "(def head-port ((xs (list Port))) -> i64 (requires (not (null xs))) (ensures (and (>= result 1) (<= result 65535))) (car xs))\n" ++ "(def nth-port ((xs (list Port)) (i i64)) -> i64 (requires (and (>= i 0) (< i (len xs)))) (ensures (>= result 1)) (nth i xs))\n" ++ "(def head-or-port ((xs (list Port))) -> i64 (ensures (>= result 1)) (list-head-or xs 80))\n" ++ "(def tail-ports ((xs (list Port))) -> (list Port) (cdr xs))\n" ++ "(def add-port ((p Port) (xs (list Port))) -> (list Port) (cons p xs))\n" ++ "(def mk-ports () -> (list Port) (list 80 443))\n" ++ "(def empty-ports () -> (list Port) nil)\n" ++ "(def rev-ports ((xs (list Port))) -> (list Port) (reverse xs))\n" ++ "(def cat-ports ((xs (list Port)) (ys (list Port))) -> (list Port) (append xs ys))\n" ++ "(def len-nonnull-port ((xs (list Port))) -> i64 (ensures (>= result 1)) (if (> (len xs) 0) (car xs) 80))\n" ++ "(def call-first-port () -> i64 (ensures (>= result 0)) (first-port (list 80 443)))\n" ++ "(def priv-head ((xs (list PrivPort))) -> i64 (requires (not (null xs))) (ensures (and (>= result 1) (<= result 1023))) (car xs))\n" ++ "(def ne-head-len ((xs (list NE))) -> i64 (requires (not (null xs))) (ensures (>= result 1)) (string-length (car xs)))\n" ++ "(def alias-first-port ((xs PortList)) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))\n" ++ "(def vec-get-port ((v (vec Port)) (i i64)) -> i64 (requires (and (>= i 0) (< i (vec-len v)))) (ensures (>= result 1)) (vec-ref v i))\n" ++ "(def vec-at-port ((v (vec Port)) (i i64)) -> i64 (requires (and (>= i 0) (< i (len v)))) (ensures (>= result 1)) (at v i))\n" ++ "(def vec-getor-port ((v (vec Port)) (i i64)) -> i64 (ensures (>= result 1)) (vec-get-or v i 80))\n" ++ "(def vec-set-port ((v (vec Port)) (i i64) (p Port)) -> (vec Port) (requires (and (>= i 0) (< i (vec-len v)))) (vec-set v i p))\n" ++ "(def vec-put-lit ((v (vec Port)) (i i64)) -> (vec Port) (requires (and (>= i 0) (< i (vec-len v)))) (put v i 443))\n" ++ "(def mk-vec-ports () -> (vec Port) (vec 80 443))\n" ++ "(def vec-if-head ((v (vec Port))) -> i64 (ensures (>= result 1)) (if (> (vec-len v) 0) (vec-ref v 0) 80))\n" ++ "(def vec-set-from-list ((v (vec Port)) (xs (list Port))) -> (vec Port) (requires (and (> (vec-len v) 0) (not (null xs)))) (vec-set v 0 (car xs)))\n" ++ "(def id-pvec ((pv (pvec Port))) -> (pvec Port) pv)\n" ++ "(def call-pvec ((pv (pvec Port))) -> (pvec Port) (id-pvec pv))\n" ++ "(def map-get-port ((m (map str Port)) (k str)) -> i64 (requires (has m k)) (ensures (>= result 1)) (get m k))\n" ++ "(def map-if-get ((m (map str Port)) (k str)) -> i64 (ensures (>= result 1)) (if (has m k) (get m k) 80))\n" ++ "(def map-getor-port ((m (map str Port)) (k str)) -> i64 (ensures (>= result 1)) (get-or m k 80))\n" ++ "(def map-put-port ((m (map str Port)) (k str) (p Port)) -> (map str Port) (put m k p))\n" ++ "(def map-del-port ((m (map str Port)) (k str)) -> (map str Port) (del m k))\n" ++ "(def mk-map-ports () -> (map str Port) (map \"http\" 80 \"https\" 443))\n" ++ "(def empty-map-ports () -> (map str Port) (make-map))\n" ++ "(def sym-map-get ((m (map sym Port)) (k sym)) -> i64 (requires (has m k)) (ensures (>= result 1)) (get m k))\n" ++ "(def cfg-port ((c Config)) -> i64 (ensures (and (>= result 1) (<= result 65535))) (get c ':port))\n" ++ "(def cfg-host-len ((c Config)) -> i64 (ensures (>= result 1)) (string-length (get c ':host)))\n" ++ "(def cfg-tmo-if ((c Config)) -> i64 (ensures (>= result 1)) (if (has c ':timeout) (get c ':timeout) 80))\n" ++ "(def cfg-tmo-getor ((c Config)) -> i64 (ensures (>= result 1)) (get-or c ':timeout 80))\n" ++ "(def cfg-mk () -> Config (map ':host \"localhost\" ':port 80))\n" ++ "(def cfg-call-ok () -> i64 (ensures (>= result 1)) (cfg-port (map ':host \"h\" ':port 80)))\n" ++ "(def cfg-put-ok ((c Config)) -> Config (put c ':port 443))\n" ++ "(def cfg-put-var ((c Config) (p Port)) -> Config (put c ':port p))\n" ++ "(def cfg-del-tmo ((c Config)) -> Config (del c ':timeout))\n" ++ "(def cfg-roundtrip ((c Config)) -> i64 (ensures (= result 443)) (cfg-port (cfg-put-ok c)))\n" ++ "(def opn-get-port ((o Opn)) -> i64 (get o ':port))\n" ++ "(def opn-getor-port ((o Opn)) -> i64 (get-or o ':port 80))\n" ++ "(def opn-has-host ((o Opn)) -> bool (ensures (eq result t)) (has o ':host))\n" ++ "(def opn-put-port ((o Opn)) -> Opn (put o ':port 443))\n" ++ "(def opn-put-keeps-host ((o Opn)) -> str (ensures (equal result (get o ':host))) (get (put o ':port 443) ':host))\n" ++ "(def opn-extra-lit () -> Opn (map ':host \"h\" ':port 80 ':extra 99))\n" ++ "(def opnref-port ((o OpnRef)) -> i64 (ensures (>= result 1)) (get o ':port))\n" ++ "(def opnref-put-ok ((o OpnRef)) -> OpnRef (put o ':port 443))\n" ++ "(def opnref-opt-getor ((o OpnRef)) -> i64 (get-or o ':timeout 5000))\n" ++ "(def opnref-extra-lit () -> OpnRef (map ':host \"h\" ':port 80 ':extra 99))\n").

%% Appended positive theorems verifying open-record extra-key preservation and `aAllPvec` semantics.
% local
% -spec xal_st_t18_extra_pos_thms(string()) -> string().
xal_st_t18_extra_pos_thms(OpnPred) ->
    ("theorem t18_open_put_preserves_extra (o : AVal) (h : " ++ OpnPred ++ " o = true) :\n" ++ "    aMapGet (aMapPut o (AVal.sym \":port\") (AVal.int 443)) (AVal.sym \":extra\") = aMapGet o (AVal.sym \":extra\") := by\n" ++ "  grind [" ++ OpnPred ++ ", aMapGet_put_sym_ne]\n" ++ "#print axioms t18_open_put_preserves_extra\n" ++ "theorem t18_open_put_preserves_extra_has (o : AVal) (h : " ++ OpnPred ++ " o = true) :\n" ++ "    aMapHasB (aMapPut o (AVal.sym \":port\") (AVal.int 443)) (AVal.sym \":extra\") = aMapHasB o (AVal.sym \":extra\") := by\n" ++ "  grind [" ++ OpnPred ++ ", aMapHasB_put_sym_ne]\n" ++ "#print axioms t18_open_put_preserves_extra_has\n" ++ "theorem t18_pvec_ok : aAllPvec (aFix61Pred (fun p => decide (p ≥ 1) && decide (p ≤ 65535)))\n" ++ "    (AVal.vec [AVal.sym \"__pvec\", AVal.int 1, AVal.int 5, AVal.nil,\n" ++ "               AVal.vec (AVal.int 80 :: List.replicate 31 AVal.nil)]) = true := by decide\n" ++ "#print axioms t18_pvec_ok\n" ++ "theorem t18_pvec_bad_false : aAllPvec (aFix61Pred (fun p => decide (p ≥ 1) && decide (p ≤ 65535)))\n" ++ "    (AVal.vec [AVal.sym \"__pvec\", AVal.int 1, AVal.int 5, AVal.nil,\n" ++ "               AVal.vec (AVal.int 0 :: List.replicate 31 AVal.nil)]) = false := by decide\n" ++ "#print axioms t18_pvec_bad_false\n").

%% Direct Lean theorems appended to the extracted file that the Lean 4.36.0 kernel MUST refute.
% local
% -spec xal_st_t18_direct_negs(string()) -> list(string()).
xal_st_t18_direct_negs(OpnPred) ->
    [
        ("theorem t18_neg_open_extra_absent (o : AVal) (h : " ++ OpnPred ++ " o = true) :\n" ++ "    aMapHasB o (AVal.sym \":extra\") = false := by\n" ++ "  grind [" ++ OpnPred ++ "]\n"),
        ("theorem t18_neg_pvec_zero : aAllPvec (aFix61Pred (fun p => decide (p ≥ 1) && decide (p ≤ 65535)))\n" ++ "    (AVal.vec [AVal.sym \"__pvec\", AVal.int 1, AVal.int 5, AVal.nil,\n" ++ "               AVal.vec (AVal.int 0 :: List.replicate 31 AVal.nil)]) = true := by decide\n")
    ].

%% Wave-T18D programs that MUST fail closed at extraction (unmodelled shapes & forgery paths).
% local
% -spec xal_st_t18_extract_negs() -> list(string()).
xal_st_t18_extract_negs() ->
    Pre = xal_st_t18_prelude(),
    [
        (Pre ++ "(def f ((xs (list (list Port)))) -> i64 0)"),
        (Pre ++ "(def f ((xs (vec (list Port)))) -> i64 0)"),
        (Pre ++ "(def f ((xs (list (vec Port)))) -> i64 0)"),
        (Pre ++ "(def f ((m (map str (list Port)))) -> i64 0)"),
        (Pre ++ "(def f ((pv (pvec (vec Port)))) -> i64 0)"),
        (Pre ++ "(def f ((m (map Port i64))) -> i64 0)"),
        (Pre ++ "(def f ((xs (list (i64 p (> p 0))))) -> i64 0)"),
        (Pre ++ "(struct S (xs (list Port))) (def f ((s S)) -> i64 0)"),
        (Pre ++ "(data D (Mk (v (vec Port)))) (def f ((d D)) -> i64 0)"),
        (Pre ++ "(def f ((c (record (:a (list Port))))) -> i64 0)"),
        (Pre ++ "(def f ((xs (list Port))) -> i64 (ensures (>= result 1)) (car xs))"),
        (Pre ++ "(def f ((xs (list Port))) -> i64 (ensures (>= result 1)) (nth 0 xs))"),
        (Pre ++ "(def f ((v (vec Port))) -> i64 (ensures (>= result 1)) (vec-ref v 0))"),
        (Pre ++ "(def f ((m (map str Port)) (k str)) -> i64 (ensures (>= result 1)) (get m k))"),
        (Pre ++ "(def f ((o Opn)) -> any (map-keys o))"),
        (Pre ++ "(def f ((o Opn) (k sym)) -> any (get o k))"),
        (Pre ++ "(def f ((o Opn)) -> any (get o ':undeclared))"),
        (Pre ++ "(def f ((o Opn)) -> any (get-or o ':undeclared 0))"),
        (Pre ++ "(def f ((o Opn)) -> bool (has o ':undeclared))"),
        (Pre ++ "(def f ((o Opn)) -> Opn (put o ':undeclared 1))"),
        (Pre ++ "(def f ((o Opn)) -> i64 (len o))"),
        (Pre ++ "(def use-cfg ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port)) (use-cfg (map ':host \"h\" ':port 0))"),
        (Pre ++ "(def use-cfg ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port)) (def bad () -> i64 !io (use-cfg (map ':host \"h\" ':port 0)))"),
        (Pre ++ "(def use-cfg ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port)) (def- unt (x) (use-cfg x))"),
        (Pre ++ "(def use-cfg ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port)) (law bad-l (x) (use-cfg x) 1)"),
        (Pre ++ "(def bad ((x any)) -> i64 (let (((c Config) x)) (get c ':port)))"),
        (Pre ++ "(def bad ((c Config)) -> any (get c ':port))"),
        (Pre ++ "(def first-p ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs))) (first-p (list 0))"),
        (Pre ++ "(def first-p ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs))) (def bad () -> i64 !io (first-p (list 0)))"),
        (Pre ++ "(def first-p ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs))) (def- unt (xs) (first-p xs))"),
        (Pre ++ "(def v-id ((v (vec Port))) -> (vec Port) v) (def- tamper (v) (vec-set v 0 0))"),
        "(type AnyInt (int n (or (>= n 0) (< n 0)))) (struct (Box a) (v a)) (def mk ((b (Box int))) -> (list AnyInt) (list (Box-v b)))",
        "(type AnyInt (int n (or (>= n 0) (< n 0)))) (struct (Box a) (v a)) (def mk ((b (Box int))) -> (vec AnyInt) (vec (Box-v b)))",
        "(type AnyInt (int n (or (>= n 0) (< n 0)))) (struct (Box a) (v a)) (def mk ((b (Box int))) -> (map str AnyInt) (map \"k\" (Box-v b)))",
        "(type AnyStr (str s (>= (string-length s) 0))) (struct (Box a) (v a)) (def mk ((b (Box str))) -> (list AnyStr) (list (Box-v b)))",
        "(def f ((a i64-vec) (b i64-vec) (i i64)) -> i64 (if (and (>= i 0) (= (length a) (length b)) (< i (i64-vec-len a))) (i64-vec-ref b i) 0))",
        (Pre ++ "(def mk () -> (? Config) (map ':host \"h\" ':port 0))"),
        (Pre ++ "(def mk ((xs (list Config))) -> i64 0)"),
        (Pre ++ "(def mk ((xs (vec Config))) -> i64 0)"),
        (Pre ++ "(def mk ((m (map str Config))) -> i64 0)"),
        (Pre ++ "(def mk () -> (or i64 Config) 0)"),
        (Pre ++ "(struct WrapC (c Config)) (def f ((w WrapC)) -> i64 0)"),
        (Pre ++ "(def bad-oob ((v (vec Port))) -> i64 (ensures (= result 80)) (let ((v2 (vec-set v 99 80))) 80))"),
        (Pre ++ "(def bad-oob-neg ((v (vec Port))) -> i64 (ensures (= result 80)) (let ((v2 (vec-set v (- 0 99) 80))) 80))"),
        (Pre ++ "(def bad-put-oob ((v (vec Port)) (i i64)) -> (vec Port) (put v i 80))"),
        "(type BigFx (int x (fx> x 0))) (def f ((xs (list BigFx))) -> int (requires (not (null xs))) (ensures (> result 0)) (car xs))",
        "(type BigSum (i64 x (fx> (+ x x) 0))) (def f ((xs (list BigSum))) -> i64 (requires (not (null xs))) (ensures (> result 0)) (car xs))",
        "(type BigFx (int x (fx> x 0))) (type RecFx (record (:x BigFx))) (def f ((r RecFx)) -> int (get r ':x))",
        "(def f ((x __xal_t18_ctr)) -> i64 0)"
    ].

%% Wave-T18D programs that MUST extract cleanly and then be REFUTED by the live Lean 4.36.0 kernel.
% local
% -spec xal_st_t18_kernel_negs() -> list(string()).
xal_st_t18_kernel_negs() ->
    Pre = xal_st_t18_prelude(),
    [
        (Pre ++ "(def use-cfg ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port)) (def bad () -> i64 (use-cfg (map ':host \"h\" ':port 0)))"),
        (Pre ++ "(def use-cfg ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port)) (def bad () -> i64 (use-cfg (map ':host \"\" ':port 80)))"),
        (Pre ++ "(def bad-ret ((c Config)) -> Config (put c ':port 0))"),
        (Pre ++ "(def bad-hi ((c Config)) -> Config (put c ':port 70000))"),
        (Pre ++ "(def bad-tmo ((c Config)) -> Config (put c ':timeout 0))"),
        (Pre ++ "(def bad-over ((c Config)) -> i64 (ensures (>= result 2)) (get c ':port))"),
        (Pre ++ "(def bad-drop ((c Config)) -> i64 (ensures (>= result 1)) (let ((c2 (put c ':port 0))) (get c2 ':port)))"),
        (Pre ++ "(def use-opn ((o OpnRef)) -> i64 (ensures (>= result 1)) (get o ':port)) (def bad () -> i64 (use-opn (map ':host \"h\" ':port 0 ':extra 1)))"),
        (Pre ++ "(def first-p ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs))) (def bad () -> i64 (first-p (list 80 0)))"),
        (Pre ++ "(def bad () -> (list Port) (list 0))"),
        (Pre ++ "(def bad ((xs (list Port))) -> (list Port) (cons 0 xs))"),
        (Pre ++ "(def bad ((xs (list Port))) -> i64 (requires (not (null xs))) (ensures (>= result 2)) (car xs))"),
        (Pre ++ "(def bad ((v (vec Port))) -> (vec Port) (requires (> (vec-len v) 0)) (vec-set v 0 0))"),
        (Pre ++ "(def bad ((v (vec Port))) -> i64 (requires (> (vec-len v) 0)) (let ((v2 (vec-set v 0 0))) 1))"),
        (Pre ++ "(def bad ((v (vec Port))) -> (vec Port) (requires (> (vec-len v) 0)) (put v 0 0))"),
        (Pre ++ "(def bad () -> (vec Port) (vec 80 0))"),
        (Pre ++ "(def bad ((v (vec Port)) (i i64)) -> i64 (requires (and (>= i 0) (< i (vec-len v)))) (ensures (>= result 2)) (vec-ref v i))"),
        (Pre ++ "(def bad ((m (map str Port))) -> (map str Port) (put m \"a\" 0))"),
        (Pre ++ "(def bad ((m (map str Port))) -> i64 (let ((m2 (put m \"a\" 0))) 1))"),
        (Pre ++ "(def bad () -> (map str Port) (map \"a\" 0))"),
        (Pre ++ "(def bad ((m (map str Port)) (k str)) -> i64 (requires (has m k)) (ensures (>= result 2)) (get m k))")
    ].

%% Writes direct Lean negative theorems appended to `code`, returning `(cons jobs keys)`.
% local
% !caps: !fs
% -spec xal_st_t18_write_direct_negs(any(), string(), string(), integer(), any(), any()) -> any().
xal_st_t18_write_direct_negs(Negs, Code, TmpDir, I, Jobs, Keys) ->
    case (Negs =:= nil orelse Negs =:= []) of
        true -> al_cons(lists:reverse(Jobs), lists:reverse(Keys));
        false ->
            Key = ("t18_dneg_" ++ al_str(I)),
            P = (TmpDir ++ "/" ++ Key ++ ".lean"),
            write_file(P, xal_st_t15_insert(Code, "T18Test", al_car(Negs))),
            xal_st_t18_write_direct_negs(
                al_cdr(Negs),
                Code,
                TmpDir,
                al_wrap((I + 1)),
                al_cons([Key, P], Jobs),
                al_cons(al_cons(Key, P), Keys)
            )
    end.

%% Checks that every direct Lean negative file fails with a genuine proof refutation.
% local
% !caps: !exec
xal_st_t18_dnegs_refuted_p(LeanBin, TmpDir, ResMap, Keys, UsePre) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> true;
        false ->
            Ex = xal_st_get_lean_res(LeanBin, TmpDir, ResMap, al_car(al_car(Keys)), al_cdr(al_car(Keys)), UsePre),
            Out = (al_nth(1, Ex) ++ "\n" ++ al_nth(2, Ex)),
            case (not (al_nth(0, Ex) =:= 0)) of
                true ->
                    case (al_truthy(xal_st_err_kinds_ok(Out)) orelse
                        al_truthy(xal_str_contains_p(Out, "`grind` failed"))) of
                        true ->
                            xal_st_t18_dnegs_refuted_p(LeanBin, TmpDir, ResMap, al_cdr(Keys), UsePre);
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Prepares the Wave-T18D suite: positive theorems, extraction-time rejections, and kernel negatives.
% !caps: !fs
xal_st_prep_t18(LeanBin, TmpDir, UsePre) ->
    Negs = xal_st_t18_extract_negs(),
    AllRej = xal_st_all_rejected_p(Negs),
    Pres = xal_parse_lisp(xal_st_t18_pos_src()),
    case (AllRej =:= nil orelse AllRej =:= []) of
        true -> al_vec([done, nil, "T18 negative extraction case was not rejected"]);
        false -> case al_null(al_car(Pres)) of
            true -> al_vec([done, nil, al_cdr(Pres)]);
            false -> case (LeanBin =:= nil orelse LeanBin =:= []) of
                true -> al_vec([skip]);
                false -> {values, Ok, LeanCode, Dcnt, _Lcnt} = xal_translate_program_opts(al_cdr(Pres), "T18Test", UsePre),
                case (Ok =:= nil orelse Ok =:= []) of
                    true -> al_vec([done, nil, ("T18 positive suite failed to extract: " ++ LeanCode)]);
                    false ->
                        Forms = al_cdr(Pres),
                        OpnPred = xal_st_t15_pred_name("opn", nil, Forms),
                        P = (TmpDir ++ "/t18_refine.lean"),
                        Full = xal_st_t15_insert(LeanCode, "T18Test", xal_st_t18_extra_pos_thms(OpnPred)),
                        Thms = xal_st_count_occ(Full, "\ntheorem ", 0, 0),
                        HasModel = case al_truthy(xal_str_contains_p(LeanCode, "theorem first_port_spec")) of
                            true ->
                                case al_truthy(xal_str_contains_p(LeanCode, "theorem cfg_port_spec")) of
                                    true ->
                                        case al_truthy(xal_str_contains_p(LeanCode, "theorem opn_put_keeps_host_spec")) of
                                            true ->
                                                case al_truthy(xal_str_contains_p(LeanCode, "aAllList")) of
                                                    true ->
                                                        case al_truthy(xal_str_contains_p(LeanCode, "aAllVec")) of
                                                            true ->
                                                                case al_truthy(xal_str_contains_p(LeanCode, "aAllPvec")) of
                                                                    true ->
                                                                        case al_truthy(xal_str_contains_p(LeanCode, "aAllMapVals")) of
                                                                            true ->
                                                                                case al_truthy(xal_str_contains_p(LeanCode, "aVecSetChecked")) of
                                                                                    true ->
                                                                                        case al_truthy(xal_str_contains_p(LeanCode, "aMapPutChecked")) of
                                                                                            true ->
                                                                                                (not al_truthy(xal_str_contains_p(Full, "sorry")));
                                                                                            false -> nil
                                                                                        end;
                                                                                    false -> nil
                                                                                end;
                                                                            false -> nil
                                                                        end;
                                                                    false -> nil
                                                                end;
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
                        Kn = begin
                            write_file(P, Full),
                            xal_st_prep_neg_batches(xal_st_t18_kernel_negs(), TmpDir, "T18Neg", 0, nil, nil)
                        end,
                        Dn = xal_st_t18_write_direct_negs(xal_st_t18_direct_negs(OpnPred), LeanCode, TmpDir, 0, nil, nil),
                        al_vec([
                            run,
                            al_cons(["t18_refine", P], xal_append_fast(al_car(Kn), al_car(Dn))),
                            al_vec([P, Dcnt, xal_proper_list_len(Negs), HasModel, Thms, al_cdr(Kn), al_cdr(Dn)])
                        ])
                end
            end
        end
    end.

%% Checks the live Lean 4.36.0 results for the Wave-T18D suite.
% !caps: (!io !exec)
xal_st_finish_t18(LeanBin, TmpDir, Prep, ResMap, UsePre) ->
    Tag = al_at(Prep, 0),
    Name = "t18-refcontainers-records-lean4",
    case (Tag =:= skip) of
        true -> xal_st_skip(Name);
        false -> case (Tag =:= done) of
            true -> xal_st_report(Name, al_at(Prep, 1), al_at(Prep, 2));
            false -> St = al_at(Prep, 2),
            Ex = xal_st_get_lean_res(LeanBin, TmpDir, ResMap, "t18_refine", al_at(St, 0), UsePre),
            Rc = al_nth(0, Ex),
            Out = al_nth(1, Ex),
            Err = al_nth(2, Ex),
            NoSorryAx = xal_st_no_sorry_ax_p(Out, Err),
            NoWarn = xal_st_no_warn_p(Out, Err),
            KernOk = xal_st_ta_negs_refuted_p(LeanBin, TmpDir, ResMap, al_at(St, 5), UsePre),
            DirOk = xal_st_t18_dnegs_refuted_p(LeanBin, TmpDir, ResMap, al_at(St, 6), UsePre),
            Pass = case (Rc =:= 0) of
                true ->
                    case al_truthy(al_at(St, 3)) of
                        true ->
                            case al_truthy(NoSorryAx) of
                                true ->
                                    case al_truthy(NoWarn) of
                                        true ->
                                            case al_truthy(KernOk) of true -> DirOk; false -> nil end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            xal_st_report(
                Name,
                Pass,
                case al_truthy(Pass) of
                    true -> ("exit=0 sorry=0 warnings=0 theorems=" ++ al_str(al_at(St, 4)) ++ " defuns=" ++ al_str(al_at(St, 1)) ++ " rejected=" ++ al_str(al_at(St, 2)) ++ " kernel_refuted=" ++ al_str(al_wrap((xal_proper_list_len(xal_st_t18_kernel_negs()) + xal_proper_list_len(al_at(St, 6))))));
                    false ->
                        ("rc=" ++ al_str(Rc) ++ " warn_ok=" ++ case al_truthy(NoWarn) of
                    true -> "t";
                    false -> "nil"
                end ++ " has_model=" ++ case al_truthy(al_at(St, 3)) of
                    true -> "t";
                    false -> "nil"
                end ++ " kern_ok=" ++ case al_truthy(KernOk) of
                    true -> "t";
                    false -> "nil"
                end ++ " dir_ok=" ++ case al_truthy(DirOk) of
                    true -> "t";
                    false -> "nil"
                end ++ " err=" ++ Err ++ " out=" ++ Out)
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

