% [Alien pure view (erlang) | 9 fns, 0 structs | 2 effectful]
-module(alien_mod).
-export([xal_st_prep_t21c/3, xal_st_finish_t21c/5]).

%% Positive Pillar C program exercising linear lengths and all six builtins across modelled families.
% local
% -spec xal_st_t21c_pos_src() -> string().
xal_st_t21c_pos_src() ->
    ("(def (join-i64 M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N))\n" ++ "  (requires (<= (+ (i64-vec-len a) (i64-vec-len b)) 33554432))\n" ++ "  (vec-append a b))\n" ++ "(def join-lit () -> (i64-vec 9)\n" ++ "  (vec-append (i64-vec-make 4 1) (i64-vec-make 5 2)))\n" ++ "(def (join-i32 M N) ((a (i32-vec M)) (b (i32-vec N))) -> (i32-vec (+ M N))\n" ++ "  (requires (<= (+ (i32-vec-len a) (i32-vec-len b)) 134217724))\n" ++ "  (vec-append a b))\n" ++ "(def (join-u8 M N) ((a (u8-vec M)) (b (u8-vec N))) -> (u8-vec (+ M N))\n" ++ "  (requires (<= (+ (u8-vec-len a) (u8-vec-len b)) 268435456))\n" ++ "  (vec-append a b))\n" ++ "(def (join-vec M N) ((a (vec i64 M)) (b (vec i64 N))) -> (vec i64 (+ M N))\n" ++ "  (requires (<= (+ (vec-len a) (vec-len b)) 33554432))\n" ++ "  (vec-append a b))\n" ++ "(def (push-i64 N) ((v (i64-vec N)) (x i64)) -> (i64-vec (+ N 1))\n" ++ "  (requires (< (i64-vec-len v) 33554432))\n" ++ "  (vec-push v x))\n" ++ "(def (push-i64-max N) ((v (i64-vec N))) -> (i64-vec (+ N 1))\n" ++ "  (requires (< (i64-vec-len v) 33554432))\n" ++ "  (vec-push v 9223372036854775807))\n" ++ "(def (push-i64-int N) ((v (i64-vec N)) (x int)) -> (i64-vec (+ N 1))\n" ++ "  (requires (and (< (i64-vec-len v) 33554432) (>= x -9223372036854775808) (<= x 9223372036854775807)))\n" ++ "  (vec-push v x))\n" ++ "(def (push-i32 N) ((v (i32-vec N)) (x i64)) -> (i32-vec (+ N 1))\n" ++ "  (requires (and (< (i32-vec-len v) 134217724) (>= x -2147483648) (<= x 2147483647)))\n" ++ "  (vec-push v x))\n" ++ "(def (push-u8 N) ((v (u8-vec N)) (x i64)) -> (u8-vec (+ N 1))\n" ++ "  (requires (and (< (u8-vec-len v) 268435456) (>= x 0) (<= x 255)))\n" ++ "  (vec-push v x))\n" ++ "(def push-f32 ((v f32-vec) (x i64)) -> f32-vec\n" ++ "  (requires (< (f32-vec-len v) 134217724))\n" ++ "  (ensures (= (f32-vec-len result) (+ (f32-vec-len v) 1)))\n" ++ "  (vec-push v x))\n" ++ "(def (slice-v N) ((v (i64-vec N)) (lo i64) (hi i64)) -> i64\n" ++ "  (requires (and (>= lo 0) (<= lo hi) (<= hi (i64-vec-len v))))\n" ++ "  (ensures (= result (- hi lo)))\n" ++ "  (i64-vec-len (vec-sub v lo hi)))\n" ++ "(def (take-v N) ((v (i64-vec N)) (k i64)) -> i64\n" ++ "  (requires (and (>= k 0) (<= k (i64-vec-len v))))\n" ++ "  (ensures (= result k))\n" ++ "  (i64-vec-len (vec-take v k)))\n" ++ "(def (drop-v N) ((v (i64-vec N)) (k i64)) -> i64\n" ++ "  (requires (and (>= k 0) (<= k (i64-vec-len v))))\n" ++ "  (ensures (= result (- (i64-vec-len v) k)))\n" ++ "  (i64-vec-len (vec-drop v k)))\n" ++ "(def (my-tail N) ((v (i64-vec N))) -> (i64-vec (- N 1))\n" ++ "  (vec-tail v))\n" ++ "(def (push-tail N) ((v (i64-vec N)) (x i64)) -> (i64-vec N)\n" ++ "  (requires (< (i64-vec-len v) 33554432))\n" ++ "  (vec-tail (vec-push v x)))\n" ++ "(def (split-join N) ((v (i64-vec N)) (k i64)) -> (i64-vec N)\n" ++ "  (requires (and (<= (i64-vec-len v) 33554432) (>= k 0) (<= k (i64-vec-len v))))\n" ++ "  (vec-append (vec-take v k) (vec-drop v k)))\n" ++ "(def (drop1 N) ((a (i64-vec (+ N 1)))) -> (i64-vec N)\n" ++ "  (vec-tail a))\n" ++ "(def (grow1 N) ((a (i64-vec (- N 1)))) -> (i64-vec N)\n" ++ "  (requires (< (i64-vec-len a) 33554432))\n" ++ "  (vec-push a 0))\n" ++ "(def (dbl N) ((a (i64-vec N)) (b (i64-vec (* 2 N)))) -> i64\n" ++ "  (ensures (= result (* 2 (i64-vec-len a))))\n" ++ "  (i64-vec-len b))\n" ++ "(def c5 ((a (i64-vec (+ 2 3)))) -> i64\n" ++ "  (ensures (= result 5))\n" ++ "  (i64-vec-len a))\n" ++ "(def (push-append-sub M N) ((a (i64-vec M)) (b (i64-vec N)) (x (i64 p (and (>= p 0) (<= p 10))))) -> (i64-vec (+ M N))\n" ++ "  (requires (and (<= (i64-vec-len a) 1000) (<= (i64-vec-len b) 1000)))\n" ++ "  (let ((j (vec-push (vec-append a b) x)))\n" ++ "    (vec-sub j 0 (+ (i64-vec-len a) (i64-vec-len b)))))\n").

%% Extraction-time fail-closed rejections (C10, C1/C2/C7/C8, nested/union lengths, family/element mismatches).
% local
% -spec xal_st_t21c_extract_negs() -> list({string(), string()}).
xal_st_t21c_extract_negs() ->
    [
        al_cons("(def (bad N) ((a (i64-vec (* 2 N)))) -> (i64-vec N) (vec-take a 0))", "Unmodelled length obligation"),
        al_cons("(def (bad N) ((a (i64-vec (+ 1 (* 3 N))))) -> i64 (i64-vec-len a))", "divisibility"),
        al_cons("(def (bad N) ((a (f64-vec N)) (b (i64-vec (+ N 1)))) -> i64 (i64-vec-len b))", "Unmodelled length obligation"),
        al_cons("(def (bad N) ((a (f32-vec N)) (b (i64-vec (+ N 1)))) -> i64 (i64-vec-len b))", "float-lane anchor"),
        al_cons("(def (bad N) ((a (i64-vec N))) -> (f32-vec (+ N 1)) (f32-vec-make 1 0))", "Unmodelled length obligation"),
        al_cons("(def bad ((a f64-vec) (b f64-vec)) -> f64-vec (vec-append a b))", "Unmodelled length obligation"),
        al_cons("(def bad ((a f64-vec)) -> f64-vec (vec-push a 1))", "Unmodelled length obligation"),
        al_cons("(def bad ((a f64-vec)) -> f64-vec (vec-tail a))", "Unmodelled length obligation"),
        al_cons("(def (bad M N) ((a (i64-vec (+ M N)))) -> i64 (i64-vec-len a))", "Unmodelled length obligation"),
        al_cons("(def (bad N) ((a (i64-vec (- 5 N)))) -> i64 (i64-vec-len a))", "Unmodelled length obligation"),
        al_cons("(def bad ((a (i64-vec (- 1 2)))) -> i64 0)", "is negative"),
        al_cons("(def (bad M N) ((a (i64-vec (* M N)))) -> i64 0)", "nonlinear length"),
        al_cons("(def (bad N) ((a (i64-vec (* 1048576 (* 2 N))))) -> i64 0)", "exceeds the length budget"),
        al_cons("(def (bad N) ((a (i64-vec (/ N 2)))) -> i64 0)", "is not a length operator"),
        al_cons("(def (bad N) ((a (? (i64-vec (+ N 1))))) -> i64 0)", "top level"),
        al_cons("(def (bad N) ((a (or (i64-vec (+ N 1)) i64))) -> i64 0)", "top level"),
        al_cons("(def (bad N) ((a (list (i64-vec (+ N 1))))) -> i64 0)", "top level"),
        al_cons("(def (let-lin-bad M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec M) (let (((j (i64-vec (+ M N))) a)) j))", "malformed or duplicate let bindings"),
        al_cons("(def (bad M N) ((a (i64-vec M)) (b (i32-vec N))) -> i64 (i64-vec-len (vec-append a b)))", "family mismatch"),
        al_cons("(def bad ((v f32-vec)) -> f32-vec (vec-push v \"bad\"))", "element type mismatch")
    ].

%% Kernel-refuted Pillar C negatives: pair of (Alien source . expected checked Lean call substring).
% local
% -spec xal_st_t21c_kernel_negs() -> list({string(), string()}).
xal_st_t21c_kernel_negs() ->
    [
        al_cons("(def (bad M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N)) (vec-append a b))", "aVecAppendChecked 33554432"),
        al_cons("(def (bad M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N)) (requires (<= (+ (i64-vec-len a) (i64-vec-len b)) 33554433)) (vec-append a b))", "aVecAppendChecked 33554432"),
        al_cons("(def (bad N) ((v (i64-vec N)) (x i64)) -> (i64-vec (+ N 1)) (vec-push v x))", "aVecPushChecked 33554432"),
        al_cons("(def (bad N) ((v (i64-vec N)) (x int)) -> (i64-vec (+ N 1)) (requires (< (i64-vec-len v) 33554432)) (vec-push v x))", "aVecPushIntChecked 33554432 (-9223372036854775808) 9223372036854775807"),
        al_cons("(def bad ((v (i64-vec 4))) -> (i64-vec 5) (vec-push v 9223372036854775808))", "aVecPushIntChecked 33554432 (-9223372036854775808) 9223372036854775807"),
        al_cons("(def (bad N) ((v (i32-vec N)) (x i64)) -> (i32-vec (+ N 1)) (requires (< (i32-vec-len v) 134217724)) (vec-push v x))", "aVecPushIntChecked 134217724 (-2147483648) 2147483647"),
        al_cons("(def (bad N) ((v (u8-vec N)) (x i64)) -> (u8-vec (+ N 1)) (requires (< (u8-vec-len v) 268435456)) (vec-push v x))", "aVecPushIntChecked 268435456 0 255"),
        al_cons("(def bad ((v (i64-vec 4)) (lo i64) (hi i64)) -> i64 (i64-vec-len (vec-sub v lo hi)))", "aVecSubChecked"),
        al_cons("(def bad ((v (i64-vec 4)) (k i64)) -> i64 (requires (>= k 0)) (i64-vec-len (vec-take v k)))", "aVecTakeChecked"),
        al_cons("(def bad ((v (i64-vec 4)) (k i64)) -> i64 (requires (<= k 4)) (i64-vec-len (vec-drop v k)))", "aVecDropChecked"),
        al_cons("(def bad ((v (i64-vec 0))) -> i64 (i64-vec-len (vec-tail v)))", "aVecTailChecked"),
        al_cons("(def (bad N) ((v (i64-vec N))) -> (i64-vec (+ N 2)) (requires (< (i64-vec-len v) 33554432)) (vec-push v 1))", "theorem bad_spec")
    ].

%% Verify every extraction-time negative fails with its intended diagnostic substring.
% local
% -spec xal_st_t21c_chk_negs(list({string(), string()}), integer()) -> {boolean(), any()}.
xal_st_t21c_chk_negs(Cases, N) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> al_cons(true, N);
        false ->
            C = al_car(Cases),
            Pr = xal_parse_lisp(al_car(C)),
            case al_null(al_car(Pr)) of
                true -> al_cons(nil, ("parse failed unexpectedly: " ++ al_car(C)));
                false ->
                    {values, Ok, Msg, _Dc, _Lc} = xal_translate_program_opts(al_cdr(Pr), "T21cNeg", nil),
                    case al_truthy(Ok) of
                        true -> al_cons(nil, ("unexpectedly extracted: " ++ al_car(C)));
                        false -> case (not al_truthy(xal_str_contains_p(Msg, al_cdr(C)))) of
                            true -> al_cons(nil, ("wrong diagnostic '" ++ Msg ++ "' (expected '" ++ al_cdr(C) ++ "') in: " ++ al_car(C)));
                            false -> xal_st_t21c_chk_negs(al_cdr(Cases), al_wrap((N + 1)))
                        end
                    end
            end
    end.

%% Verify every kernel-negative extracts cleanly with 0 sorry and contains its intended Lean obligation.
% local
% -spec xal_st_t21c_chk_knegs(list({string(), string()}), boolean(), integer()) -> {boolean(), any()}.
xal_st_t21c_chk_knegs(Cases, UsePre, N) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> al_cons(true, N);
        false ->
            C = al_car(Cases),
            Pr = xal_parse_lisp(al_car(C)),
            case al_null(al_car(Pr)) of
                true -> al_cons(nil, ("kneg parse failed: " ++ al_car(C)));
                false ->
                    {values, Ok, Code, _Dc, _Lc} = xal_translate_program_opts(al_cdr(Pr), "T21cKNeg", UsePre),
                    case (Ok =:= nil orelse Ok =:= []) of
                        true -> al_cons(nil, ("kneg failed to extract: " ++ Code ++ " in: " ++ al_car(C)));
                        false -> case al_truthy(xal_str_contains_p(Code, "sorry")) of
                            true -> al_cons(nil, ("kneg emitted sorry in: " ++ al_car(C)));
                            false -> case (not al_truthy(xal_str_contains_p(Code, al_cdr(C)))) of
                                true -> al_cons(nil, ("kneg missing intended obligation '" ++ al_cdr(C) ++ "' in: " ++ al_car(C)));
                                false -> xal_st_t21c_chk_knegs(al_cdr(Cases), UsePre, al_wrap((N + 1)))
                            end
                        end
                    end
            end
    end.

%% Confirm the positive Lean extraction contains every expected theorem and checked operation with 0 sorry.
% local
% -spec xal_st_t21c_pos_model_ok_p(string()) -> boolean().
xal_st_t21c_pos_model_ok_p(Code) ->
    case (not al_truthy(xal_str_contains_p(Code, "sorry"))) of
        true ->
            case al_truthy(xal_str_contains_p(Code, "theorem join_i64_spec")) of
                true ->
                    case al_truthy(xal_str_contains_p(Code, "theorem join_i32_spec")) of
                        true ->
                            case al_truthy(xal_str_contains_p(Code, "theorem join_u8_spec")) of
                                true ->
                                    case al_truthy(xal_str_contains_p(Code, "theorem join_vec_spec")) of
                                        true ->
                                            case al_truthy(xal_str_contains_p(Code, "theorem push_i64_spec")) of
                                                true ->
                                                    case al_truthy(xal_str_contains_p(Code, "theorem push_i64_max_spec")) of
                                                        true ->
                                                            case al_truthy(xal_str_contains_p(Code, "theorem push_i64_int_spec")) of
                                                                true ->
                                                                    case al_truthy(xal_str_contains_p(Code, "theorem push_i32_spec")) of
                                                                        true ->
                                                                            case al_truthy(xal_str_contains_p(Code, "theorem push_u8_spec")) of
                                                                                true ->
                                                                                    case al_truthy(xal_str_contains_p(Code, "theorem push_f32_spec")) of
                                                                                        true ->
                                                                                            case al_truthy(xal_str_contains_p(Code, "theorem slice_v_spec")) of
                                                                                                true ->
                                                                                                    case al_truthy(xal_str_contains_p(Code, "theorem take_v_spec")) of
                                                                                                        true ->
                                                                                                            case al_truthy(xal_str_contains_p(Code, "theorem drop_v_spec")) of
                                                                                                                true ->
                                                                                                                    case al_truthy(xal_str_contains_p(Code, "theorem my_tail_spec")) of
                                                                                                                        true ->
                                                                                                                            case al_truthy(xal_str_contains_p(Code, "theorem push_tail_spec")) of
                                                                                                                                true ->
                                                                                                                                    case al_truthy(xal_str_contains_p(Code, "theorem split_join_spec")) of
                                                                                                                                        true ->
                                                                                                                                            case al_truthy(xal_str_contains_p(Code, "theorem drop1_spec")) of
                                                                                                                                                true ->
                                                                                                                                                    case al_truthy(xal_str_contains_p(Code, "theorem grow1_spec")) of
                                                                                                                                                        true ->
                                                                                                                                                            case al_truthy(xal_str_contains_p(Code, "theorem dbl_spec")) of
                                                                                                                                                                true ->
                                                                                                                                                                    case al_truthy(xal_str_contains_p(Code, "theorem c5_spec")) of
                                                                                                                                                                        true ->
                                                                                                                                                                            case al_truthy(xal_str_contains_p(Code, "aVecAppendChecked")) of
                                                                                                                                                                                true ->
                                                                                                                                                                                    case al_truthy(xal_str_contains_p(Code, "aVecPushChecked")) of
                                                                                                                                                                                        true ->
                                                                                                                                                                                            case al_truthy(xal_str_contains_p(Code, "aVecPushIntChecked")) of
                                                                                                                                                                                                true ->
                                                                                                                                                                                                    case al_truthy(xal_str_contains_p(Code, "aVecSubChecked")) of
                                                                                                                                                                                                        true ->
                                                                                                                                                                                                            case al_truthy(xal_str_contains_p(Code, "aVecTakeChecked")) of
                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                    case al_truthy(xal_str_contains_p(Code, "aVecDropChecked")) of
                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                            xal_str_contains_p(Code, "aVecTailChecked");
                                                                                                                                                                                                                        false -> nil
                                                                                                                                                                                                                    end;
                                                                                                                                                                                                                false -> nil
                                                                                                                                                                                                            end;
                                                                                                                                                                                                        false -> nil
                                                                                                                                                                                                    end;
                                                                                                                                                                                                false -> nil
                                                                                                                                                                                            end;
                                                                                                                                                                                        false -> nil
                                                                                                                                                                                    end;
                                                                                                                                                                                false -> nil
                                                                                                                                                                            end;
                                                                                                                                                                        false -> nil
                                                                                                                                                                    end;
                                                                                                                                                                false -> nil
                                                                                                                                                            end;
                                                                                                                                                        false -> nil
                                                                                                                                                    end;
                                                                                                                                                false -> nil
                                                                                                                                            end;
                                                                                                                                        false -> nil
                                                                                                                                    end;
                                                                                                                                false -> nil
                                                                                                                            end;
                                                                                                                        false -> nil
                                                                                                                    end;
                                                                                                                false -> nil
                                                                                                            end;
                                                                                                        false -> nil
                                                                                                    end;
                                                                                                false -> nil
                                                                                            end;
                                                                                        false -> nil
                                                                                    end;
                                                                                false -> nil
                                                                            end;
                                                                        false -> nil
                                                                    end;
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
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

%% Extract only source strings from (src . marker) kernel-negative pairs for live Lean batching.
% local
% -spec xal_st_t21c_kneg_srcs(list({string(), string()}), list(string())) -> list(string()).
xal_st_t21c_kneg_srcs(Cases, Acc) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> lists:reverse(Acc);
        false -> xal_st_t21c_kneg_srcs(al_cdr(Cases), al_cons(al_car(al_car(Cases)), Acc))
    end.

%% Prepare Wave-T21 Pillar C Lean 4 jobs: extraction checks run always; kernel checks run when lean is installed.
% !caps: !fs
xal_st_prep_t21c(LeanBin, TmpDir, UsePre) ->
    Nr = xal_st_t21c_chk_negs(xal_st_t21c_extract_negs(), 0),
    Kn = xal_st_t21c_kernel_negs(),
    Kr = case al_truthy(al_car(Nr)) of
        true -> xal_st_t21c_chk_knegs(Kn, UsePre, 0);
        false -> al_cons(true, 0)
    end,
    Pr = case (al_truthy(al_car(Nr)) andalso al_truthy(al_car(Kr))) of
        true -> xal_parse_lisp(xal_st_t21c_pos_src());
        false -> al_cons(nil, "")
    end,
    case al_null(al_car(Nr)) of
        true -> al_vec([done, nil, ("T21C negative extraction failed: " ++ al_cdr(Nr))]);
        false -> case al_null(al_car(Kr)) of
            true -> al_vec([done, nil, ("T21C kernel-neg extraction failed: " ++ al_cdr(Kr))]);
            false -> case al_null(al_car(Pr)) of
                true -> al_vec([done, nil, ("T21C positive parse failed: " ++ al_cdr(Pr))]);
                false -> {values, Ok, Code, Dc, _Lc} = xal_translate_program_opts(al_cdr(Pr), "T21cTest", UsePre),
                case (Ok =:= nil orelse Ok =:= []) of
                    true -> al_vec([done, nil, ("T21C positive extraction failed: " ++ Code)]);
                    false -> case (not al_truthy(xal_st_t21c_pos_model_ok_p(Code))) of
                        true -> al_vec([
                            done,
                            nil,
                            "T21C positive extraction missing expected theorem or checked op (or emitted sorry)"
                        ]);
                        false -> case (LeanBin =:= nil orelse LeanBin =:= []) of
                            true -> al_vec([skip]);
                            false -> P = (TmpDir ++ "/t21c_pos.lean"),
                            Thms = xal_st_count_occ(Code, "\ntheorem ", 0, 0),
                            Nb = begin
                                write_file(P, Code),
                                xal_st_prep_neg_batches(xal_st_t21c_kneg_srcs(Kn, nil), TmpDir, "T21cNeg", 0, nil, nil)
                            end,
                            al_vec([
                                run,
                                al_cons(["t21c_pos", P], al_car(Nb)),
                                al_vec([P, Dc, Thms, al_cdr(Nr), al_cdr(Kr), al_cdr(Nb)])
                            ])
                        end
                    end
                end
            end
        end
    end.

%% Verify live Lean 4.36.0 results for Wave-T21 Pillar C (0 sorry, 0 sorryAx, 0 warnings, all knegs refuted).
% !caps: (!io !exec)
xal_st_finish_t21c(LeanBin, TmpDir, Prep, ResMap, UsePre) ->
    Tag = al_at(Prep, 0),
    case (Tag =:= skip) of
        true -> xal_st_skip("t21c-linear-vecn-lean4");
        false -> case (Tag =:= done) of
            true -> xal_st_report("t21c-linear-vecn-lean4", al_at(Prep, 1), al_at(Prep, 2));
            false -> St = al_at(Prep, 2),
            Ex = xal_st_get_lean_res(LeanBin, TmpDir, ResMap, "t21c_pos", al_at(St, 0), UsePre),
            OkPos = case (al_nth(0, Ex) =:= 0) of
                true ->
                    case al_truthy(xal_st_no_sorry_ax_p(al_nth(1, Ex), al_nth(2, Ex))) of
                        true ->
                            xal_st_no_warn_p(al_nth(1, Ex), al_nth(2, Ex));
                        false -> nil
                    end;
                false -> nil
            end,
            OkNeg = xal_st_ta_negs_refuted_p(LeanBin, TmpDir, ResMap, al_at(St, 5), UsePre),
            Ok = case al_truthy(OkPos) of true -> OkNeg; false -> nil end,
            xal_st_report(
                "t21c-linear-vecn-lean4",
                Ok,
                case al_truthy(Ok) of
                    true -> ("exit=0 sorry=0 sorryAx=0 warnings=0 defuns=" ++ al_str(al_at(St, 1)) ++ " theorems=" ++ al_str(al_at(St, 2)) ++ " extract_rejected=" ++ al_str(al_at(St, 3)) ++ "/" ++ al_str(al_at(St, 3)) ++ " kernel_refuted=" ++ al_str(al_at(St, 4)) ++ "/" ++ al_str(al_at(St, 4)));
                    false -> ("exit=" ++ al_str(al_nth(0, Ex)) ++ " ok_pos=" ++ al_str(OkPos) ++ " ok_neg=" ++ al_str(OkNeg) ++ " out=" ++ al_nth(1, Ex) ++ " err=" ++ al_nth(2, Ex))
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

