% [Alien pure view (erlang) | 100 fns, 0 structs | 28 effectful]
% effects: sys-exec=7, spawn=1
-module(alien_mod).
-export([xaf_is_ws/1, xaf_is_nl/1, xaf_scan_left_while/4, xaf_scan_right_while/4, xaf_trim_left/3, xaf_trim_right/3, xaf_trim/1, xaf_contains/2, xaf_trunc/2, xaf_path_join/2, xaf_file_exists_p/1, xaf_executable_p/1, xaf_ms_since/1, xaf_parse_uint_loop/4, xaf_parse_uint/1, xaf_nth_list_or/3, xaf_nth_list/2, xaf_list_len_loop/2, xaf_list_len/1, xaf_filter_fix_vars/3, xaf_rng_next/1, xaf_rng_range/2, xaf_rng_pick/2, xaf_int_boundary_pool/0, xaf_small_int_pool/0, xaf_int_cmp_op/1, xaf_fx_cmp_op/1, xaf_int_bin_op/1, xaf_fx_bin_op/1, xaf_gen_int_leaf/3, xaf_gen_int_expr/5, xaf_gen_int_prog/1, xaf_gen_ftree/2, xaf_gen_adt_prog/1, xaf_gen_o2_stress_prog_ex/2, xaf_gen_o2_stress_prog/1, xaf_adv_oob_pool/0, xaf_adv_bad_pool/0, xaf_adv_pick_one/2, xaf_adv_gen_list/3, xaf_gen_adv_prog/1, xaf_big_f64_mul_pool/0, xaf_small_coef_pool/0, xaf_str_key_pool_a/0, xaf_str_key_pool_b/0, xaf_str_key_pool_c/0, xaf_int_key_pool_a/0, xaf_int_key_pool_b/0, xaf_gen_jit_stress_prog/1, xaf_curated_cases/0, xaf_resolve_lean/1, xaf_run_cmd/2, xaf_format_lean_int/1, xaf_find_nl/3, xaf_allowed_axiom_p/1, xaf_check_axioms_csv/3, xaf_verify_oracle_axioms_loop/4, xaf_verify_lean_oracle/5, xaf_verify_ir_case/3, xaf_verify_adv_case/4, xaf_verify_pure_case/5, xaf_run_case/5, xaf_run_curated_loop/5, xaf_gen_by_mode/2, xaf_run_fuzz_loop/7, xaf_gen_jit_batch_by_mode/2, xaf_gen_jit_batch_loop/6, xaf_jit_batch_driver_src/0, xaf_parse_batch_out_loop/7, xaf_first_line_diff/7, xaf_verify_jit_eval_loop/5, xaf_run_jit_batch/4, xaf_min2/2, xaf_worker_cfg/8, xaf_exec_pool_job/3, xaf_job_meta/1, xaf_pool_worker_loop/3, xaf_pool_worker/10, xaf_spawn_pool_workers/5, xaf_dispatch_init/4, xaf_fail_queued/3, xaf_pool_loop/4, xaf_build_curated_jobs/7, xaf_build_fuzz_jobs/9, xaf_check_pool_cases/3, xaf_run_serial/5, xaf_run_parallel/6, xaf_print_help/0, xaf_last_slash/2, xaf_self_dir/0, xaf_default_path/2, xaf_fill_default/4, xaf_fill_defaults/1, xaf_default_cfg/0, xaf_parse_args_loop/2, xaf_rstrip_nl_loop/2, xaf_rstrip_nl/1, xaf_mktemp_dir/0, xaf_cleanup_and_exit/4, xa_cli_main/0]).
-export_type([xafz_str_list/0, xafz_var_entry/0, xafz_var_list/0, xafz_str_map/0, xafz_cfg/0, xafz_eval_case/0, xafz_eval_case_list/0, xafz_ok_str/0, xafz_ok_any/0, xafz_job_list/0, xafz_pid_list/0, xafz_active_map/0, xafz_pool_res_map/0, xafz_byte_pred/0]).

%% List of string tokens (argument vectors, generator pools, variable names, lines).
-type xafz_str_list() :: list(string()).

%% In-scope generated variable binding paired with its fix61-safety flag.
-type xafz_var_entry() :: {string(), boolean()}.

%% Lexical environment of generated integer variables.
-type xafz_var_list() :: list(xafz_var_entry()).

%% Map from string case ID to formatted JIT output string.
-type xafz_str_map() :: #{string() => string()}.

%% Heterogeneous runtime configuration map for fuzz flags and helper binary paths.
-type xafz_cfg() :: #{string() => any()}.

%% Sampled JIT-batch case pairing case index with Alien source text.
-type xafz_eval_case() :: {integer(), string()}.

%% List of sampled JIT-batch cases to cross-check against alien-eval.
-type xafz_eval_case_list() :: list(xafz_eval_case()).

%% Success/failure status paired with a string payload (path or diagnostic message).
-type xafz_ok_str() :: {boolean(), string()}.

%% Success/failure status paired with an optional payload or diagnostic value.
-type xafz_ok_any() :: {boolean(), any()}.

%% List of actor pool job descriptors or curated regression case tuples.
-type xafz_job_list() :: list(list()).

%% List of worker actor process IDs in the bounded parallel pool.
-type xafz_pid_list() :: list(pid()).

%% Map from worker actor PID to active job metadata.
-type xafz_active_map() :: #{pid() => list()}.

%% Map from deterministic job index to settled worker result tuple.
-type xafz_pool_res_map() :: #{integer() => list()}.

%% Predicate over an ASCII byte code for string scanning helpers.
-type xafz_byte_pred() :: fun((integer()) -> boolean()).

%% Check whether a byte code is ASCII whitespace (space, tab, LF, CR).
% -spec xaf_is_ws(integer()) -> boolean().
xaf_is_ws(Cc) ->
    ((Cc =:= 32) orelse (Cc =:= 9) orelse (Cc =:= 10) orelse (Cc =:= 13)).

%% Check whether a byte code is an ASCII newline byte (LF or CR).
% -spec xaf_is_nl(integer()) -> boolean().
xaf_is_nl(Cc) ->
    ((Cc =:= 10) orelse (Cc =:= 13)).

%% Advance from idx up to n while ASCII bytes satisfy the given byte predicate.
% -spec xaf_scan_left_while(string(), integer(), integer(), xafz_byte_pred()) -> integer().
xaf_scan_left_while(S, Idx, N, Pred) ->
    case (Idx >= N) of
        true -> N;
        false -> case al_truthy(Pred(al_at(S, Idx))) of
            true -> xaf_scan_left_while(S, al_wrap((Idx + 1)), N, Pred);
            false -> Idx
        end
    end.

%% Retreat from end down to lo while preceding ASCII bytes satisfy the given byte predicate.
% -spec xaf_scan_right_while(string(), integer(), integer(), xafz_byte_pred()) -> integer().
xaf_scan_right_while(S, End, Lo, Pred) ->
    case (End =< Lo) of
        true -> Lo;
        false -> case al_truthy(Pred(al_at(S, al_wrap((End - 1))))) of
            true -> xaf_scan_right_while(S, al_wrap((End - 1)), Lo, Pred);
            false -> End
        end
    end.

%% Advance past leading ASCII whitespace to find the first non-blank index.
% -spec xaf_trim_left(string(), integer(), integer()) -> integer().
xaf_trim_left(S, Idx, N) ->
    xaf_scan_left_while(S, Idx, N, fun xaf_is_ws/1).

%% Retreat past trailing ASCII whitespace to find the trimmed exclusive end index.
% -spec xaf_trim_right(string(), integer(), integer()) -> integer().
xaf_trim_right(S, End, Lo) ->
    xaf_scan_right_while(S, End, Lo, fun xaf_is_ws/1).

%% Strip leading and trailing ASCII whitespace from captured tool output.
% -spec xaf_trim(string()) -> string().
xaf_trim(S) ->
    N = al_len(S),
    Lo = xaf_trim_left(S, 0, N),
    Hi = xaf_trim_right(S, N, Lo),
    case (Lo >= Hi) of
        true -> "";
        false -> al_sub(S, Lo, Hi)
    end.

%% Test whether a substring appears anywhere in a string (used for output/axiom checks).
% -spec xaf_contains(string(), string()) -> boolean().
xaf_contains(Hay, Needle) ->
    (string_find(Hay, Needle, 0) >= 0).

%% Truncate diagnostic output to a bounded prefix for compact failure reports.
% -spec xaf_trunc(string(), integer()) -> string().
xaf_trunc(S, Maxn) ->
    case (al_len(S) =< Maxn) of
        true -> S;
        false -> al_sub(S, 0, Maxn)
    end.

%% Join a directory and relative filename with a single slash separator.
% -spec xaf_path_join(string(), string()) -> string().
xaf_path_join(Dir, Name) ->
    N = al_len(Dir),
    case (N =:= 0) of
        true -> Name;
        false -> case (al_at(Dir, al_wrap((N - 1))) =:= 47) of
            true -> (Dir ++ Name);
            false -> (Dir ++ "/" ++ Name)
        end
    end.

%% Check whether a path exists on disk via sys-stat.
% !caps: !fs-ro
% -spec xaf_file_exists_p(string()) -> boolean().
xaf_file_exists_p(Path) ->
    (not al_null(sys_stat(Path))).

%% Check that a path is a non-directory entry with at least one execute mode bit set.
% !caps: !fs-ro
% -spec xaf_executable_p(string()) -> boolean().
xaf_executable_p(Path) ->
    St = sys_stat(Path),
    ((not (St =:= nil orelse St =:= [])) andalso
        (not al_truthy(al_nth(3, St))) andalso
        (not ((al_nth(2, St) band 73) =:= 0))).

%% Compute non-negative elapsed milliseconds since a monotonic nanosecond timestamp.
% !caps: !io
% -spec xaf_ms_since(any()) -> any().
xaf_ms_since(T0) ->
    Dt = (sys_time_ns() - T0),
    case (Dt < 0) of
        true -> 0;
        false -> al_div(Dt, 1000000)
    end.

%% Tail-recursively parse unsigned base-10 ASCII digits, returning nil on non-digits.
% -spec xaf_parse_uint_loop(string(), integer(), integer(), any()) -> any().
xaf_parse_uint_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            C = al_at(S, I),
            case ((C >= 48) andalso (C =< 57)) of
                true -> xaf_parse_uint_loop(S, al_wrap((I + 1)), N, ((Acc * 10) + al_wrap((C - 48))));
                false -> nil
            end
    end.

%% Parse a non-empty unsigned decimal integer string for CLI flags and batch counts.
% -spec xaf_parse_uint(string()) -> any().
xaf_parse_uint(S) ->
    N = al_len(S),
    case (N =:= 0) of
        true -> nil;
        false -> xaf_parse_uint_loop(S, 0, N, 0)
    end.

%% Return the element at a zero-based index in a list, or default if out of range.
% -spec xaf_nth_list_or(list(A), integer(), A) -> A.
xaf_nth_list_or(Xs, Idx, Default) ->
    case (Idx =< 0) of
        true -> al_list_head_or(Xs, Default);
        false -> case (Xs =:= nil orelse Xs =:= []) of
            true -> Default;
            false -> xaf_nth_list_or(al_cdr(Xs), al_wrap((Idx - 1)), Default)
        end
    end.

%% Return the element at a zero-based index in a list, or nil if out of range.
% -spec xaf_nth_list(list(A), integer()) -> any().
xaf_nth_list(Xs, Idx) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (Idx =< 0) of
            true -> al_car(Xs);
            false -> xaf_nth_list(al_cdr(Xs), al_wrap((Idx - 1)))
        end
    end.

%% Tail-recursive accumulator helper counting elements in a list.
% -spec xaf_list_len_loop(list(A), integer()) -> integer().
xaf_list_len_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xaf_list_len_loop(al_cdr(Xs), al_wrap((Acc + 1)))
    end.

%% Compute the length of a list without deep call-stack growth.
% -spec xaf_list_len(list(A)) -> integer().
xaf_list_len(Xs) ->
    xaf_list_len_loop(Xs, 0).

%% Deduplicate shadowed variables and retain only fix61-safe bindings for Lean-compatible generation.
% -spec xaf_filter_fix_vars(xafz_var_list(), xafz_str_list(), xafz_var_list()) -> xafz_var_list().
xaf_filter_fix_vars(Vars, Seen, Acc) ->
    case (Vars =:= nil orelse Vars =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ent = al_car(Vars),
            Nm = al_car(Ent),
            case al_truthy(member(Nm, Seen)) of
                true -> xaf_filter_fix_vars(al_cdr(Vars), Seen, Acc);
                false ->
                    xaf_filter_fix_vars(
                        al_cdr(Vars),
                        [Nm | Seen],
                        case al_truthy(al_cdr(Ent)) of
                            true -> [Ent | Acc];
                            false -> Acc
                        end
                    )
            end
    end.

%% Step the deterministic 32-bit Xorshift PRNG (seeding 0 to a nonzero default) and return state + 31-bit value.
% -spec xaf_rng_next(integer()) -> any().
xaf_rng_next(Seed) ->
    S0 = (Seed band 4294967295),
    S1 = case (S0 =:= 0) of
        true -> 2463534242;
        false -> S0
    end,
    X1 = ((S1 bxor al_wrap((S1 bsl 13))) band 4294967295),
    X2 = (X1 bxor (X1 bsr 17)),
    X3 = ((X2 bxor al_wrap((X2 bsl 5))) band 4294967295),
    {values, X3, (X3 band 2147483647)}.

%% Sample a uniform integer in [0, n) from the pure Xorshift32 PRNG stream.
% -spec xaf_rng_range(integer(), integer()) -> any().
xaf_rng_range(Seed, N) ->
    {values, S2, R} = xaf_rng_next(Seed),
    {values, S2, case (N =< 0) of
    true -> 0;
    false -> al_mod(R, N)
end}.

%% Select a random element from a list using the pure PRNG stream.
% -spec xaf_rng_pick(integer(), list(A)) -> any().
xaf_rng_pick(Seed, Xs) ->
    N = xaf_list_len(Xs),
    {values, S2, Idx} = xaf_rng_range(Seed, N),
    {values, S2, xaf_nth_list(Xs, Idx)}.

%% Pool of integer literals emphasizing zero, small values, and signed 61-bit fixnum extremes.
% -spec xaf_int_boundary_pool() -> xafz_str_list().
xaf_int_boundary_pool() ->
    ["0", "1", "-1", "2", "-3", "7", "42", "1000", "1152921504606846975", "-1152921504606846976"].

%% Pool of small integer constants used for ADT leaves, struct fields, and stress parameters.
% -spec xaf_small_int_pool() -> xafz_str_list().
xaf_small_int_pool() ->
    ["0", "1", "-1", "2", "3", "5", "7", "11", "42", "100"].

%% Map an index to a generic arbitrary-precision integer comparison operator.
% -spec xaf_int_cmp_op(integer()) -> string().
xaf_int_cmp_op(Idx) ->
    xaf_nth_list_or(["<", "<=", ">", ">=", "="], Idx, "<").

%% Map an index to a fixnum-specialized comparison operator.
% -spec xaf_fx_cmp_op(integer()) -> string().
xaf_fx_cmp_op(Idx) ->
    xaf_nth_list_or(["fx<", "fx<=", "fx>", "fx>=", "fx="], Idx, "fx<").

%% Map an index to a generic arbitrary-precision integer binary arithmetic operator.
% -spec xaf_int_bin_op(integer()) -> string().
xaf_int_bin_op(Idx) ->
    xaf_nth_list_or(["+", "-", "*"], Idx, "+").

%% Map an index to a fixnum-specialized binary arithmetic operator.
% -spec xaf_fx_bin_op(integer()) -> string().
xaf_fx_bin_op(Idx) ->
    xaf_nth_list_or(["fx+", "fx-", "fx*"], Idx, "fx+").

%% Generate an integer expression leaf, choosing an in-scope variable or a boundary constant.
% -spec xaf_gen_int_leaf(integer(), xafz_var_list(), boolean()) -> any().
xaf_gen_int_leaf(Seed, Vars, FixOnly) ->
    Pool = case al_truthy(FixOnly) of
        true -> xaf_filter_fix_vars(Vars, nil, nil);
        false -> Vars
    end,
    {values, S2, K} = xaf_rng_range(Seed, 4),
    case ((not (Pool =:= nil orelse Pool =:= [])) andalso (K =:= 0)) of
        true ->
            {values, S3, Ent} = xaf_rng_pick(S2, Pool),
            {values, S3, al_car(Ent)};
        false -> xaf_rng_pick(S2, xaf_int_boundary_pool())
    end.

%% Note: xa_lean.aln xal-fix61-expr-p accepts constants, fix-marked vars,
%% fx+ / fx- / fx*, and (if ...) of fix61 exprs (never let/let* inside fx args).
%% Recursively synthesize a random integer/fixnum S-expression with branches, let, and shadowing let*.
% -spec xaf_gen_int_expr(integer(), integer(), xafz_var_list(), integer(), boolean()) -> any().
xaf_gen_int_expr(Seed, Depth, Vars, Vid, FixOnly) ->
    case (Depth =< 0) of
        true ->
            {values, S2, Leaf} = xaf_gen_int_leaf(Seed, Vars, FixOnly),
            {values, S2, Vid, Leaf};
        false ->
            {values, S2_1, Mode} = xaf_rng_range(
                Seed,
                case al_truthy(FixOnly) of
                    true -> 5;
                    false -> 8
                end
            ),
            case (Mode =:= 0) of
                true -> {values, S3, Leaf_1} = xaf_gen_int_leaf(S2_1, Vars, FixOnly),
                {values, S3, Vid, Leaf_1};
                false -> case ((Mode =:= 1) orelse (Mode =:= 2)) of
                    true -> {values, S3_1, OpIdx} = xaf_rng_range(S2_1, 3),
                    Op = case al_truthy(FixOnly) of
                        true -> xaf_fx_bin_op(OpIdx);
                        false -> xaf_int_bin_op(OpIdx)
                    end,
                    {values, S4, V2, E1} = xaf_gen_int_expr(S3_1, al_wrap((Depth - 1)), Vars, Vid, FixOnly),
                    {values, S5, V3, E2} = xaf_gen_int_expr(S4, al_wrap((Depth - 1)), Vars, V2, FixOnly),
                    {values, S5, V3, ("(" ++ Op ++ " " ++ E1 ++ " " ++ E2 ++ ")")};
                    false -> case (Mode =:= 3) of
                        true -> {values, S3_2, OpIdx_1} = xaf_rng_range(S2_1, 5),
                        Cop = case al_truthy(FixOnly) of
                            true -> xaf_fx_cmp_op(OpIdx_1);
                            false -> xaf_int_cmp_op(OpIdx_1)
                        end,
                        {values, S4_1, V2_1, C1} = xaf_gen_int_expr(S3_2, al_wrap((Depth - 1)), Vars, Vid, FixOnly),
                        {values, S5_1, V3_1, C2} = xaf_gen_int_expr(S4_1, al_wrap((Depth - 1)), Vars, V2_1, FixOnly),
                        {values, S6, V4, T1} = xaf_gen_int_expr(S5_1, al_wrap((Depth - 1)), Vars, V3_1, FixOnly),
                        {values, S7, V5, T2} = xaf_gen_int_expr(S6, al_wrap((Depth - 1)), Vars, V4, FixOnly),
                        {values, S7, V5, ("(if (" ++ Cop ++ " " ++ C1 ++ " " ++ C2 ++ ") " ++ T1 ++ " " ++ T2 ++ ")")};
                        false -> case (Mode =:= 4) of
                            true -> {values, S3_3, OpIdx_2} = xaf_rng_range(S2_1, 3),
                            Op_1 = xaf_fx_bin_op(OpIdx_2),
                            {values, S4_2, V2_2, E1_1} = xaf_gen_int_expr(S3_3, al_wrap((Depth - 1)), Vars, Vid, true),
                            {values, S5_2, V3_2, E2_1} = xaf_gen_int_expr(S4_2, al_wrap((Depth - 1)), Vars, V2_2, true),
                            {values, S5_2, V3_2, ("(" ++ Op_1 ++ " " ++ E1_1 ++ " " ++ E2_1 ++ ")")};
                            false -> case (Mode =:= 5) of
                                true -> N1 = ("v" ++ al_str(Vid)),
                                N2 = ("v" ++ al_str(al_wrap((Vid + 1)))),
                                Vid2 = al_wrap((Vid + 2)),
                                {values, S3_4, F1r} = xaf_rng_range(S2_1, 2),
                                {values, S4_3, F2r} = xaf_rng_range(S3_4, 2),
                                F1 = (F1r =:= 0),
                                F2 = (F2r =:= 0),
                                {values, S5_3, V3_3, E1_2} = xaf_gen_int_expr(S4_3, al_wrap((Depth - 1)), Vars, Vid2, F1),
                                {values, S6_1, V4_1, E2_2} = xaf_gen_int_expr(S5_3, al_wrap((Depth - 1)), Vars, V3_3, F2),
                                Vars2 = [[N1 | F1] | [[N2 | F2] | Vars]],
                                {values, S7_1, V5_1, Bd} = xaf_gen_int_expr(S6_1, al_wrap((Depth - 1)), Vars2, V4_1, nil),
                                {values, S7_1, V5_1, ("(let ((" ++ N1 ++ " " ++ E1_2 ++ ") (" ++ N2 ++ " " ++ E2_2 ++ ")) " ++ Bd ++ ")")};
                                false -> N1_1 = ("v" ++ al_str(Vid)),
                                Vid1 = al_wrap((Vid + 1)),
                                {values, S3_5, ShR} = xaf_rng_range(S2_1, 3),
                                {values, S4_4, F1r_1} = xaf_rng_range(S3_5, 2),
                                {values, S5_4, F2r_1} = xaf_rng_range(S4_4, 2),
                                F1_1 = (F1r_1 =:= 0),
                                F2_1 = (F2r_1 =:= 0),
                                Shad = ((ShR =:= 0) andalso (not (Vars =:= nil orelse Vars =:= []))),
                                N2_1 = case al_truthy(Shad) of
                                    true -> al_car(al_car(Vars));
                                    false -> ("v" ++ al_str(Vid1))
                                end,
                                Vid2_1 = case al_truthy(Shad) of
                                    true -> Vid1;
                                    false -> al_wrap((Vid1 + 1))
                                end,
                                {values, S6_2, V3_4, E1_3} = xaf_gen_int_expr(S5_4, al_wrap((Depth - 1)), Vars, Vid2_1, F1_1),
                                Vars1 = [[N1_1 | F1_1] | Vars],
                                {values, S7_2, V4_2, E2_3} = xaf_gen_int_expr(S6_2, al_wrap((Depth - 1)), Vars1, V3_4, F2_1),
                                Vars2_1 = [[N2_1 | F2_1] | Vars1],
                                {values, S8, V5_2, Bd_1} = xaf_gen_int_expr(S7_2, al_wrap((Depth - 1)), Vars2_1, V4_2, nil),
                                {values, S8, V5_2, ("(let* ((" ++ N1_1 ++ " " ++ E1_3 ++ ") (" ++ N2_1 ++ " " ++ E2_3 ++ ")) " ++ Bd_1 ++ ")")}
                            end
                        end
                    end
                end
            end
    end.

%% Synthesize a full typed integer/fixnum fuzz program (f-help + fuzz-main) compatible with the Lean 4 oracle.
% -spec xaf_gen_int_prog(integer()) -> any().
xaf_gen_int_prog(Seed) ->
    Hvars = [["a" | true], ["b" | true]],
    {values, S2, V1, Hbody} = xaf_gen_int_expr(Seed, 2, Hvars, 0, nil),
    {values, S3, V2, Arg1} = xaf_gen_int_expr(S2, 2, nil, V1, true),
    {values, S4, V3, Arg2} = xaf_gen_int_expr(S3, 2, nil, V2, true),
    {values, S5, V4, Mbody} = xaf_gen_int_expr(S4, 3, nil, V3, nil),
    Src = string_join(
        [
            ("(def f-help ((a i64) (b i64)) " ++ Hbody ++ ")"),
            ("(def fuzz-main () (+ (f-help " ++ Arg1 ++ " " ++ Arg2 ++ ") " ++ Mbody ++ "))")
        ],
        "\n"
    ),
    {values, S5, Src}.

%% Recursively synthesize a random FTree ADT literal up to the requested nesting depth.
% -spec xaf_gen_ftree(integer(), integer()) -> any().
xaf_gen_ftree(Seed, Depth) ->
    case (Depth =< 0) of
        true ->
            {values, S2, Kind} = xaf_rng_range(Seed, 3),
            case (Kind =:= 0) of
                true -> {values, S2, "(FZero)"};
                false ->
                    {values, S3, C} = xaf_rng_pick(S2, xaf_small_int_pool()),
                    {values, S3, ("(FLeaf " ++ C ++ ")")}
            end;
        false ->
            {values, S2_1, Kind_1} = xaf_rng_range(Seed, 4),
            case (Kind_1 =:= 0) of
                true -> {values, S2_1, "(FZero)"};
                false -> case (Kind_1 =:= 1) of
                    true -> {values, S3_1, C_1} = xaf_rng_pick(S2_1, xaf_small_int_pool()),
                    {values, S3_1, ("(FLeaf " ++ C_1 ++ ")")};
                    false -> {values, S3_2, L} = xaf_gen_ftree(S2_1, al_wrap((Depth - 1))),
                    {values, S4, R} = xaf_gen_ftree(S3_2, al_wrap((Depth - 1))),
                    {values, S4, ("(FNode " ++ L ++ " " ++ R ++ ")")}
                end
            end
    end.

%% Synthesize an ADT/struct/nested-match fuzz program exercising FTree constructors, FPair updates, and wildcards.
% -spec xaf_gen_adt_prog(integer()) -> any().
xaf_gen_adt_prog(Seed) ->
    {values, S2, W1} = xaf_rng_pick(Seed, xaf_small_int_pool()),
    {values, S3, W2} = xaf_rng_pick(S2, xaf_small_int_pool()),
    {values, S4, W3} = xaf_rng_pick(S3, xaf_small_int_pool()),
    {values, S5, W4} = xaf_rng_pick(S4, xaf_small_int_pool()),
    {values, S6, T1} = xaf_gen_ftree(S5, 3),
    {values, S7, T2} = xaf_gen_ftree(S6, 2),
    {values, S8, WildKind} = xaf_rng_range(S7, 2),
    {values, S9, UseUpdate} = xaf_rng_range(S8, 2),
    WildTok = case (WildKind =:= 0) of
        true -> "_";
        false -> "t"
    end,
    PExpr = case (UseUpdate =:= 0) of
        true -> ("(make-fpair " ++ W1 ++ " " ++ W2 ++ ")");
        false -> ("(fpair-with-a (make-fpair " ++ W1 ++ " " ++ W2 ++ ") " ++ W3 ++ ")")
    end,
    Src = string_join(
        [
            "(data FTree (FZero) (FLeaf (v i64)) (FNode (l FTree) (r FTree)))",
            "(struct FPair (a i64) (b i64))",
            "(def eval-ft ((tr FTree)) -> i64",
            "  (match tr",
            ("    ((FZero) " ++ W1 ++ ")"),
            "    ((FLeaf v) v)",
            ("    ((FNode (FLeaf x) (FLeaf y)) (+ " ++ W2 ++ " (+ x y)))"),
            ("    ((FNode (FLeaf x) _) (+ " ++ W3 ++ " x))"),
            "    ((FNode l r) (+ (eval-ft l) (eval-ft r)))))",
            "(def mix-fp ((p FPair) (k i64)) -> i64",
            "  (+ (fpair-a p) (+ (fpair-b p) k)))",
            "(def nested-chk ((tr FTree)) -> i64",
            "  (match tr",
            ("    ((FNode (FNode (FLeaf a) _) _) (+ a " ++ W4 ++ "))"),
            "    ((FNode _ (FLeaf b)) b)",
            "    ((FLeaf v) v)",
            ("    (" ++ WildTok ++ " " ++ W1 ++ ")))"),
            "(def fuzz-main () -> i64",
            ("  (let* ((tr1 " ++ T1 ++ ")"),
            ("         (tr2 " ++ T2 ++ ")"),
            ("         (fp " ++ PExpr ++ "))"),
            "    (+ (eval-ft tr1) (+ (nested-chk tr2) (mix-fp fp (eval-ft tr2))))))"
        ],
        "\n"
    ),
    {values, S9, Src}.

%% Synthesize a -O2 stress program covering lexical shadowing, closure capture, FBIP vector loops, aliasing, and LICM.
%% Avoids reserved __xa_licm_0 naming when generating programs destined for the JIT batch harness.
% -spec xaf_gen_o2_stress_prog_ex(integer(), boolean()) -> any().
xaf_gen_o2_stress_prog_ex(Seed, ForJit) ->
    {values, S2, NRaw} = xaf_rng_range(Seed, 20),
    {values, S3, ItRaw} = xaf_rng_range(S2, 35),
    {values, S4, K1} = xaf_rng_pick(S3, xaf_small_int_pool()),
    {values, S5, K2} = xaf_rng_pick(S4, xaf_small_int_pool()),
    {values, S6, K3} = xaf_rng_pick(S5, xaf_small_int_pool()),
    {values, S7, LicmN} = xaf_rng_range(S6, 15),
    Vlen = al_wrap((8 + NRaw)),
    Iters = al_wrap((12 + ItRaw)),
    Ln = al_wrap((3 + LicmN)),
    LicmBind = case al_truthy(ForJit) of
        true -> "    (let ((licm-tmp (f64 999))";
        false -> "    (let ((__xa_licm_0 (f64 999))"
    end,
    Src = string_join(
        [
            "(def- o2-let-shad ((x i64) (y i64) (z i64) g)",
            "  (let ((a (cons x y)) (fx+ g))",
            "    (fx+ (fx+ x y) (fx+ (car a) z))))",
            "(def- o2-let-clo ((x i64) (k i64))",
            "  (let* ((a (cons x k))",
            "         (f (let ((c (car a))) (lambda (u) (+ u c))))",
            "         (k (fx+ k 7)))",
            "    (list (funcall f k) (cdr a))))",
            "(def- o2-iv-loop ((i i64) (n i64) (v i64-vec) (m i64)) -> i64-vec",
            "  (if (fx>= i n) v",
            "    (o2-iv-loop (fx+ i 1) n (i64-vec-set v (fxmod i m) (fx+ i 1)) m)))",
            "(def- o2-fv-loop ((i i64) (n i64) (v f64-vec) (m i64)) -> f64-vec",
            "  (if (fx>= i n) v",
            "    (o2-fv-loop (fx+ i 1) n (f64-vec-set v (fxmod i m) (f64 (fx+ i 2))) m)))",
            "(def- o2-vv-loop ((i i64) (n i64) (v vec) (m i64)) -> vec",
            "  (if (fx>= i n) v",
            "    (o2-vv-loop (fx+ i 1) n (vec-set v (fxmod i m) (fx+ i 3)) m)))",
            "(def- o2-mk-f64-list ((n i64) (acc list)) -> list",
            "  (if (fx<= n 0) acc (o2-mk-f64-list (fx- n 1) (cons (f64 1) acc))))",
            "(def- o2-vec-sum ((v vec) (i i64) (n i64) (acc i64)) -> i64",
            "  (if (fx>= i n) acc (o2-vec-sum v (fx+ i 1) n (fx+ acc (vec-ref v i)))))",
            "(def- o2-licm-loop ((a f64) (b f64) (c f64) (n i64)) -> f64",
            "  (if (fx<= n 0) a",
            LicmBind,
            "          (inv (f64+ (f64+ b b) (f64* c (f64 2)))))",
            "      (o2-licm-loop (f64+ a inv) b c (fx- n 1)))))",
            "(def fuzz-main ()",
            ("  (let* ((sh (o2-let-shad " ++ K1 ++ " " ++ K2 ++ " " ++ K3 ++ " (lambda (u v) (+ u (* v 2)))))"),
            ("         (cl (o2-let-clo " ++ K1 ++ " " ++ K2 ++ "))"),
            ("         (iv0 (i64-vec-make " ++ al_str(Vlen) ++ " 5))"),
            ("         (iv1 (o2-iv-loop 0 " ++ al_str(Iters) ++ " iv0 " ++ al_str(Vlen) ++ "))"),
            ("         (fv0 (f64-vec-from-list (o2-mk-f64-list " ++ al_str(Vlen) ++ " nil)))"),
            ("         (fv1 (o2-fv-loop 0 " ++ al_str(Iters) ++ " fv0 " ++ al_str(Vlen) ++ "))"),
            "         (vv0 (vec 0 0 0 0 0 0 0 0))",
            ("         (vv1 (o2-vv-loop 0 " ++ al_str(Iters) ++ " vv0 8))"),
            "         (al0 (i64-vec-make 4 7))",
            "         (al1 (o2-iv-loop 0 4 al0 4))",
            ("         (lc (f64->int (o2-licm-loop (f64 0) (f64 " ++ K1 ++ ") (f64 " ++ K2 ++ ") " ++ al_str(Ln) ++ "))))"),
            "    (list sh cl (i64-vec-sum iv1) (f64->int (f64-vec-sum fv1))",
            "          (o2-vec-sum vv1 0 8 0) (i64-vec-ref al0 0) (i64-vec-ref al1 0) lc)))"
        ],
        "\n"
    ),
    {values, S7, Src}.

%% Synthesize the default AOT -O2 stress program (including __xa_licm_0 collision testing).
% -spec xaf_gen_o2_stress_prog(integer()) -> any().
xaf_gen_o2_stress_prog(Seed) ->
    xaf_gen_o2_stress_prog_ex(Seed, nil).

%% Pool of out-of-bounds and fixnum-extreme indices for adversarial bounds-check fuzzing.
% -spec xaf_adv_oob_pool() -> xafz_str_list().
xaf_adv_oob_pool() ->
    ["1000", "-1000", "99", "-99", "1152921504606846975", "-1152921504606846976"].

%% Pool of ill-typed runtime values used to provoke dynamic type-tag errors under xa-try.
% -spec xaf_adv_bad_pool() -> xafz_str_list().
xaf_adv_bad_pool() ->
    ["0", "nil", "t", "(vec 1 2)", "'(1 2)", "(f64 1)"].

%% Synthesize one adversarial xa-try check probing OOB indexing or wrong-type string/vector operations.
% -spec xaf_adv_pick_one(integer(), integer()) -> any().
xaf_adv_pick_one(Seed, Idx) ->
    {values, S2, Oob} = xaf_rng_pick(Seed, xaf_adv_oob_pool()),
    {values, S3, Bad} = xaf_rng_pick(S2, xaf_adv_bad_pool()),
    {values, S4, Kind} = xaf_rng_range(S3, 14),
    Expr = case Kind of
        0 -> ("(adv-err-p (xa-try (lambda () (string-ref \"a\" " ++ Oob ++ "))))");
        1 -> ("(adv-err-p (xa-try (lambda () (char-code-at \"abc\" " ++ Oob ++ "))))");
        2 -> ("(adv-err-p (xa-try (lambda () (vec-ref (vec 1 2) " ++ Oob ++ "))))");
        3 -> ("(adv-err-p (xa-try (lambda () (i64-vec-ref (i64-vec-make 2 7) " ++ Oob ++ "))))");
        4 -> ("(adv-err-p (xa-try (lambda () (f64-vec-ref (f64-vec-from-list (list (f64 1) (f64 1))) " ++ Oob ++ "))))");
        5 -> ("(stringp (substring \"abc\" " ++ Oob ++ " 2))");
        6 -> ("(adv-err-p (xa-try (lambda () (string-ref (adv-dyn " ++ Bad ++ ") 0))))");
        7 -> ("(adv-err-p (xa-try (lambda () (substring (adv-dyn " ++ Bad ++ ") 0 1))))");
        8 -> ("(adv-err-p (xa-try (lambda () (string-length (adv-dyn " ++ Bad ++ ")))))");
        9 -> ("(adv-err-p (xa-try (lambda () (char-code (adv-dyn " ++ Bad ++ ")))))");
        10 -> ("(adv-err-p (xa-try (lambda () (string-downcase (adv-dyn " ++ Bad ++ ")))))");
        11 -> ("(adv-err-p (xa-try (lambda () (string-append (adv-dyn " ++ Bad ++ ") \"x\"))))");
        12 -> ("(adv-err-p (xa-try (lambda () (string-eq-at (adv-dyn " ++ Bad ++ ") 0 \"a\"))))");
        _ -> ("(adv-err-p (xa-try (lambda () (string-find (adv-dyn " ++ Bad ++ ") \"a\" 0))))")
    end,
    {values, S4, Expr}.

%% Generate a list of k adversarial safety check expressions for a single fuzz program.
% -spec xaf_adv_gen_list(integer(), integer(), xafz_str_list()) -> any().
xaf_adv_gen_list(Seed, K, Acc) ->
    case (K =< 0) of
        true -> {values, Seed, lists:reverse(Acc)};
        false ->
            {values, S2, E} = xaf_adv_pick_one(Seed, K),
            xaf_adv_gen_list(S2, al_wrap((K - 1)), [E | Acc])
    end.

%% Synthesize a !try adversarial safety program pairing mandatory core probes with randomized OOB/type checks.
% -spec xaf_gen_adv_prog(integer()) -> any().
xaf_gen_adv_prog(Seed) ->
    {values, S2, Checks} = xaf_adv_gen_list(Seed, 7, nil),
    AllChks = ["(adv-err-p (xa-try (lambda () (string-length (adv-dyn 0)))))" | ["(adv-err-p (xa-try (lambda () (char-code (adv-dyn 0)))))" | ["(adv-err-p (xa-try (lambda () (symbol-to-string (adv-dyn 0)))))" | ["(adv-err-p (xa-try (lambda () (string-to-number (adv-dyn 0)))))" | Checks]]]],
    Src = string_join(
        [
            "(def adv-dyn (x) x)",
            "(def adv-err-p (r) (and (vecp r) (eq (at r 0) 'err)))",
            "(def fuzz-main () !try",
            ("  (list " ++ string_join(AllChks, " ") ++ "))")
        ],
        "\n"
    ),
    {values, S2, Src}.

%% Pool of large f64 factors whose product overflows fixnum into BigInt during f64->int conversion.
% -spec xaf_big_f64_mul_pool() -> xafz_str_list().
xaf_big_f64_mul_pool() ->
    ["1500000000", "2000000000", "2500000000", "3000000000", "4000000000", "-2000000000", "-3000000000"].

%% Pool of small prime multipliers for closure and multi-value stress expressions.
% -spec xaf_small_coef_pool() -> xafz_str_list().
xaf_small_coef_pool() ->
    ["2", "3", "5", "7", "11"].

%% First disjoint pool of string keys for HAMT map put/get/del stress.
% -spec xaf_str_key_pool_a() -> xafz_str_list().
xaf_str_key_pool_a() ->
    ["\"ka\"", "\"alpha\"", "\"k0\"", "\"red\""].

%% Second disjoint pool of string keys for HAMT map put/get/del stress.
% -spec xaf_str_key_pool_b() -> xafz_str_list().
xaf_str_key_pool_b() ->
    ["\"kb\"", "\"beta\"", "\"k1\"", "\"blue\""].

%% Third disjoint pool of string keys for HAMT map put/get/del stress.
% -spec xaf_str_key_pool_c() -> xafz_str_list().
xaf_str_key_pool_c() ->
    ["\"kc\"", "\"gamma\"", "\"k2\"", "\"green\""].

%% First disjoint pool of integer keys for HAMT map put/get/del stress.
% -spec xaf_int_key_pool_a() -> xafz_str_list().
xaf_int_key_pool_a() ->
    ["-7", "-3", "101", "505"].

%% Second disjoint pool of integer keys for HAMT map put/get/del stress.
% -spec xaf_int_key_pool_b() -> xafz_str_list().
xaf_int_key_pool_b() ->
    ["77", "202", "999", "-42"].

%% Synthesize a comprehensive stress program targeting builtin shadowing, closures, multi-values, HAMT maps, f64->int BigInt, and GC64K TCO.
% -spec xaf_gen_jit_stress_prog(integer()) -> any().
xaf_gen_jit_stress_prog(Seed) ->
    {values, S1, K1} = xaf_rng_pick(Seed, xaf_small_int_pool()),
    {values, S2, K2} = xaf_rng_pick(S1, xaf_small_int_pool()),
    {values, S3, K3} = xaf_rng_pick(S2, xaf_small_int_pool()),
    {values, S4, C1} = xaf_rng_pick(S3, xaf_small_coef_pool()),
    {values, S5, C2} = xaf_rng_pick(S4, xaf_small_coef_pool()),
    {values, S6, C3} = xaf_rng_pick(S5, xaf_small_coef_pool()),
    {values, S7, Sk1} = xaf_rng_pick(S6, xaf_str_key_pool_a()),
    {values, S8, Sk2} = xaf_rng_pick(S7, xaf_str_key_pool_b()),
    {values, S9, Sk3} = xaf_rng_pick(S8, xaf_str_key_pool_c()),
    {values, S10, Ik1} = xaf_rng_pick(S9, xaf_int_key_pool_a()),
    {values, S11, Ik2} = xaf_rng_pick(S10, xaf_int_key_pool_b()),
    {values, S12, BigMul} = xaf_rng_pick(S11, xaf_big_f64_mul_pool()),
    {values, S13, MvRaw} = xaf_rng_range(S12, 12),
    {values, S14, ItRaw} = xaf_rng_range(S13, 141),
    {values, S15, TopShKind} = xaf_rng_range(S14, 2),
    {values, S16, BiShKind} = xaf_rng_range(S15, 2),
    MvN = al_wrap((4 + MvRaw)),
    TcoIters = al_wrap((120 + ItRaw)),
    TopShDef = case (TopShKind =:= 0) of
        true -> "(def i64-vec-len (x) (cat \"sh:\" (str x)))";
        false -> "(def i64-vec-len (x) (list \"sh\" x (+ x 1)))"
    end,
    BiClo = case (BiShKind =:= 0) of
        true -> ("(lambda (v) (cat \"v:\" (str (+ (* v " ++ C1 ++ ") " ++ C2 ++ "))))");
        false -> ("(lambda (v) (+ (* v " ++ C1 ++ ") " ++ C2 ++ "))")
    end,
    Src = string_join(
        [
            TopShDef,
            ("(def error (x) (if (numberp x) (+ x " ++ K1 ++ ") 0))"),
            "(def- f-id (v) v)",
            "(def f-typed-id ((n int)) -> int n)",
            "(def f-shad-bi (vec-len x) (vec-len x))",
            "(def f-shad-fx (fx+ x y) (fx+ x y))",
            "(def f-shad-fx2 (fx+ x) (progn (fx+ x \"ok\") x))",
            "(def- f-mv2 ((a i64) (b i64))",
            "  (values (+ a b) (- a b)))",
            "(def- f-mv3 ((n i64) (s i64) (p i64))",
            "  (if (fx<= n 0)",
            "    (values s p (+ s p))",
            ("    (f-mv3 (fx- n 1) (+ s n) (+ p (fx* n " ++ C2 ++ ")))))"),
            "(def- f-mk-clo ((base i64) (mult i64))",
            "  (let ((tag (cons base mult)))",
            "    (lambda (u v) (+ (* (+ u (car tag)) (cdr tag)) v))))",
            "(def- f-gc-tco ((i i64) (n i64) (lacc list) (vacc vec) (macc map) (sacc i64))",
            "  (if (fx>= i n)",
            "    (list sacc (len lacc) (vec-ref vacc 0) (vec-ref vacc 3) (len macc))",
            "    (let* ((nv (vec i (fx+ i 1) (fx+ i 2) (fx+ i 3) (fx+ i 4) (fx+ i 5)))",
            "           (nl (cons (fx+ i (vec-ref nv 2)) lacc))",
            "           (nm (put macc (fxmod i 16) (vec-ref nv 1))))",
            "      (f-gc-tco (fx+ i 1) n nl nv nm (fx+ sacc (vec-ref nv 4))))))",
            "(def fuzz-main ()",
            ("  (bind (mv-a mv-b) (f-mv2 " ++ K1 ++ " " ++ K2 ++ ")"),
            ("    (bind (mv-s mv-p mv-t) (f-mv3 " ++ al_str(MvN) ++ " mv-a mv-b)"),
            ("      (let* ((sh-top (f-id (i64-vec-len " ++ K2 ++ ")))"),
            ("             (sh-err (if nil \"dead\" (error " ++ K3 ++ ")))"),
            ("             (sh-bi (f-shad-bi " ++ BiClo ++ " " ++ K1 ++ "))"),
            ("             (sh-fx (f-shad-fx (lambda (u v) (+ u (* v " ++ C3 ++ "))) " ++ K2 ++ " " ++ K3 ++ "))"),
            ("             (sh-fx2 (f-shad-fx2 (lambda (u s) s) (f-typed-id " ++ K2 ++ ")))"),
            ("             (clo (f-mk-clo " ++ K1 ++ " " ++ C2 ++ "))"),
            ("             (fc1 (funcall clo " ++ K2 ++ " " ++ K3 ++ "))"),
            ("             (fc2 (apply clo (list " ++ K3 ++ " " ++ K1 ++ ")))"),
            ("             (m0 (map " ++ Sk1 ++ " " ++ K1 ++ " " ++ Ik1 ++ " " ++ K2 ++ "))"),
            ("             (m1 (put (put m0 " ++ Sk2 ++ " " ++ K3 ++ ") " ++ Ik2 ++ " (+ " ++ K1 ++ " " ++ K2 ++ ")))"),
            ("             (m2 (del m1 " ++ Sk1 ++ "))"),
            ("             (m3 (put (del m2 " ++ Ik1 ++ ") " ++ Sk3 ++ " (+ " ++ K2 ++ " " ++ K3 ++ ")))"),
            ("             (m-res (list (get m0 " ++ Sk1 ++ ") (has m2 " ++ Sk1 ++ ") (has m1 " ++ Sk1 ++ ")"),
            ("                          (get m3 " ++ Sk2 ++ ") (get m3 " ++ Sk3 ++ ") (has m3 " ++ Ik1 ++ ")"),
            ("                          (get m3 " ++ Ik2 ++ ") (len m3)))"),
            ("             (fi-sm (f64->int (f64+ (f64 " ++ K1 ++ ") (f64* (f64 " ++ K2 ++ ") (f64 " ++ C3 ++ ")))))"),
            ("             (ii-sm (int (f64- (f64 " ++ K3 ++ ") (f64 " ++ K1 ++ "))))"),
            ("             (fb-big (f64* (f64 1000000000) (f64 " ++ BigMul ++ ")))"),
            "             (bi1 (f64->int fb-big))",
            "             (bi2 (int fb-big))",
            ("             (bi-res (list bi1 (+ bi1 " ++ K1 ++ ") bi2 (- bi2 " ++ K2 ++ ") (+ bi1 bi2)))"),
            ("             (tco-res (f-gc-tco 0 " ++ al_str(TcoIters) ++ " nil (vec 0 0 0 0) (map) 0)))"),
            "        (list sh-top sh-err sh-bi sh-fx sh-fx2",
            "              (list mv-a mv-b mv-s mv-p mv-t)",
            "              (list fc1 fc2) m-res",
            "              (list fi-sm ii-sm) bi-res tco-res)))))"
        ],
        "\n"
    ),
    {values, S16, Src}.

%% Return the 5 deterministic curated regression programs run under --self-test across all generator families.
% -spec xaf_curated_cases() -> xafz_job_list().
xaf_curated_cases() ->
    [
        [
            0,
            "curated-int-boundary",
            string_join(
                [
                    "(def f-help ((a i64) (b i64)) -> i64",
                    "  (if (fx< a b) (fx+ a 1) (fx- b 1)))",
                    "(def fuzz-main ()",
                    "  (let* ((x 1152921504606846975)",
                    "         (y (- 0 1152921504606846976))",
                    "         (z (fx+ x 1)))",
                    "    (+ (+ x y) (+ z (f-help x 0)))))"
                ],
                "\n"
            )
        ],
        [
            1,
            "curated-adt-struct",
            string_join(
                [
                    "(data FTree (FZero) (FLeaf (v i64)) (FNode (l FTree) (r FTree)))",
                    "(struct FPair (a i64) (b i64))",
                    "(def eval-ft ((tr FTree)) -> i64",
                    "  (match tr",
                    "    ((FZero) 0)",
                    "    ((FLeaf v) v)",
                    "    ((FNode (FLeaf x) (FLeaf y)) (+ x y))",
                    "    ((FNode l r) (+ (eval-ft l) (eval-ft r)))))",
                    "(def fuzz-main () -> i64",
                    "  (let ((p (fpair-with-a (make-fpair 10 20) 30))",
                    "        (tr (FNode (FLeaf 7) (FNode (FLeaf 8) (FZero)))))",
                    "    (match tr",
                    "      ((FNode (FLeaf a) (FNode (FLeaf b) _)) (+ (+ a b) (+ (fpair-a p) (fpair-b p))))",
                    "      (t (eval-ft tr)))))"
                ],
                "\n"
            )
        ],
        [
            2,
            "curated-o2-stress",
            string_join(
                [
                    "(def- o2-shad ((x i64) (y i64) (z i64) g)",
                    "  (let ((a (cons x y)) (fx+ g))",
                    "    (fx+ (fx+ x y) (fx+ (car a) z))))",
                    "(def- o2-iv ((i i64) (n i64) (v i64-vec)) -> i64-vec",
                    "  (if (fx>= i n) v (o2-iv (fx+ i 1) n (i64-vec-set v i (fx* i 2)))))",
                    "(def- o2-licm ((a f64) (b f64) (n i64)) -> f64",
                    "  (if (fx<= n 0) a (let ((__xa_licm_0 (f64 777))) (o2-licm (f64+ a (f64+ b b)) b (fx- n 1)))))",
                    "(def fuzz-main ()",
                    "  (let ((v (o2-iv 0 10 (i64-vec-make 10 0))))",
                    "    (list (o2-shad 3 4 5 (lambda (u v) (+ u (* v 2)))) (i64-vec-sum v) (f64->int (o2-licm (f64 0) (f64 3) 4)))))"
                ],
                "\n"
            )
        ],
        [
            3,
            "curated-adv-safety",
            string_join(
                [
                    "(def adv-dyn (x) x)",
                    "(def adv-err-p (r) (and (vecp r) (eq (at r 0) 'err)))",
                    "(def fuzz-main () !try",
                    "  (list",
                    "    (adv-err-p (xa-try (lambda () (string-ref \"a\" 1000))))",
                    "    (adv-err-p (xa-try (lambda () (string-ref \"a\" -1000))))",
                    "    (adv-err-p (xa-try (lambda () (string-ref (adv-dyn 0) 0))))",
                    "    (adv-err-p (xa-try (lambda () (string-length (adv-dyn 0)))))",
                    "    (adv-err-p (xa-try (lambda () (char-code (adv-dyn 0)))))",
                    "    (adv-err-p (xa-try (lambda () (substring (adv-dyn 0) 0 1))))",
                    "    (adv-err-p (xa-try (lambda () (char-code-at \"abc\" 99))))",
                    "    (adv-err-p (xa-try (lambda () (vec-ref (vec 1 2) 9))))))"
                ],
                "\n"
            )
        ],
        [
            4,
            "curated-jit-shadow-hamt-mv",
            string_join(
                [
                    "(def i64-vec-len (x) (cat \"sh:\" (str x)))",
                    "(def error (x) (if (numberp x) (+ x 11) 0))",
                    "(def- f-id (v) v)",
                    "(def f-typed-id ((n int)) -> int n)",
                    "(def f-shad-bi (vec-len x) (vec-len x))",
                    "(def f-shad-fx (fx+ x y) (fx+ x y))",
                    "(def f-shad-fx2 (fx+ x) (progn (fx+ x \"ok\") x))",
                    "(def- f-mv2 ((a i64) (b i64)) (values (+ a b) (- a b)))",
                    "(def- f-mv3 ((n i64) (s i64) (p i64))",
                    "  (if (fx<= n 0) (values s p (+ s p))",
                    "    (f-mv3 (fx- n 1) (+ s n) (+ p (fx* n 3)))))",
                    "(def- f-mk-clo ((base i64) (mult i64))",
                    "  (let ((tag (cons base mult)))",
                    "    (lambda (u v) (+ (* (+ u (car tag)) (cdr tag)) v))))",
                    "(def- f-gc-tco ((i i64) (n i64) (lacc list) (vacc vec) (macc map) (sacc i64))",
                    "  (if (fx>= i n)",
                    "    (list sacc (len lacc) (vec-ref vacc 0) (vec-ref vacc 3) (len macc))",
                    "    (let* ((nv (vec i (fx+ i 1) (fx+ i 2) (fx+ i 3) (fx+ i 4) (fx+ i 5)))",
                    "           (nl (cons (fx+ i (vec-ref nv 2)) lacc))",
                    "           (nm (put macc (fxmod i 16) (vec-ref nv 1))))",
                    "      (f-gc-tco (fx+ i 1) n nl nv nm (fx+ sacc (vec-ref nv 4))))))",
                    "(def fuzz-main ()",
                    "  (bind (mv-a mv-b) (f-mv2 17 5)",
                    "    (bind (mv-s mv-p mv-t) (f-mv3 10 mv-a mv-b)",
                    "      (let* ((sh-top (f-id (i64-vec-len 42)))",
                    "             (sh-err (if nil \"dead\" (error 9)))",
                    "             (sh-bi (f-shad-bi (lambda (v) (cat \"v:\" (str (+ v 5)))) 7))",
                    "             (sh-fx (f-shad-fx (lambda (u v) (+ u (* v 3))) 4 6))",
                    "             (sh-fx2 (f-shad-fx2 (lambda (u s) s) (f-typed-id 7)))",
                    "             (clo (f-mk-clo 10 3))",
                    "             (fc1 (funcall clo 4 5))",
                    "             (fc2 (apply clo (list 6 7)))",
                    "             (m0 (map \"alpha\" 10 -7 20))",
                    "             (m1 (put (put m0 \"beta\" 30) 202 40))",
                    "             (m2 (del m1 \"alpha\"))",
                    "             (m3 (put (del m2 -7) \"gamma\" 50))",
                    "             (m-res (list (get m0 \"alpha\") (has m2 \"alpha\") (has m1 \"alpha\")",
                    "                          (get m3 \"beta\") (get m3 \"gamma\") (has m3 -7)",
                    "                          (get m3 202) (len m3)))",
                    "             (fi-sm (f64->int (f64+ (f64 7) (f64* (f64 11) (f64 3)))))",
                    "             (ii-sm (int (f64- (f64 42) (f64 17))))",
                    "             (fb-big (f64* (f64 1000000000) (f64 2000000000)))",
                    "             (bi1 (f64->int fb-big))",
                    "             (bi2 (int fb-big))",
                    "             (bi-res (list bi1 (+ bi1 1) bi2 (+ bi2 2) (+ bi1 bi2)))",
                    "             (tco-res (f-gc-tco 0 180 nil (vec 0 0 0 0) (map) 0)))",
                    "        (list sh-top sh-err sh-bi sh-fx sh-fx2",
                    "              (list mv-a mv-b mv-s mv-p mv-t)",
                    "              (list fc1 fc2) m-res",
                    "              (list fi-sm ii-sm) bi-res tco-res)))))"
                ],
                "\n"
            )
        ]
    ].

%% Locate an executable Lean 4 binary from an explicit path, owner-verified ~/.local/~/.elan installs, or PATH.
% !caps: (!fs-ro !exec)
% -spec xaf_resolve_lean(any()) -> any().
xaf_resolve_lean(Explicit) ->
    case ((not (Explicit =:= nil orelse Explicit =:= [])) andalso al_truthy(xaf_executable_p(Explicit))) of
        true -> Explicit;
        false ->
            ShCmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) for c in \"$HOME/.local/lean4/bin/lean\" \"$HOME/.local/bin/lean\" \"$HOME/.elan/bin/lean\"; do if [ -f \"$c\" ] && [ -x \"$c\" ] && chk \"${c%/*}\" && chk \"$c\"; then printf '%s' \"$c\"; exit 0; fi; done ;; esac ;; esac; p=$(command -v lean 2>/dev/null || true); case \"$p\" in /*) if [ -f \"$p\" ] && [ -x \"$p\" ]; then printf '%s' \"$p\"; fi ;; esac",
            Ex = sys_exec(["/bin/sh", "-c", ShCmd], ""),
            Found = case (al_nth(0, Ex) =:= 0) of
                true -> xaf_trim(al_nth(1, Ex));
                false -> ""
            end,
            case ((al_len(Found) > 0) andalso al_truthy(xaf_executable_p(Found))) of
                true -> Found;
                false -> case al_truthy(xaf_executable_p("/usr/local/bin/lean")) of
                    true -> "/usr/local/bin/lean";
                    false -> case al_truthy(xaf_executable_p("/usr/bin/lean")) of
                        true -> "/usr/bin/lean";
                        false -> nil
                    end
                end
            end
    end.

%% Execute a subprocess and classify exit codes into ok output, normal failure, or signal crash diagnostics.
% !caps: !exec
% -spec xaf_run_cmd(xafz_str_list(), string()) -> any().
xaf_run_cmd(Argv, Label) ->
    Res = sys_exec(Argv, ""),
    Rc = al_nth(0, Res),
    Out = al_nth(1, Res),
    Err = al_nth(2, Res),
    case ((Rc < 0) orelse (Rc >= 128)) of
        true -> {values, nil, (Label ++ " SIGNAL CRASH rc=" ++ al_str(Rc) ++ " out=" ++ xaf_trunc(Out, 160) ++ " err=" ++ xaf_trunc(Err, 160))};
        false -> case (not (Rc =:= 0)) of
            true -> {values, nil, (Label ++ " failed rc=" ++ al_str(Rc) ++ " out=" ++ xaf_trunc(Out, 160) ++ " err=" ++ xaf_trunc(Err, 160))};
            false -> {values, true, Out}
        end
    end.

%% Parenthesize negative integer literals so they parse unambiguously in Lean 4 theorem statements.
% -spec xaf_format_lean_int(string()) -> string().
xaf_format_lean_int(S) ->
    case ((al_len(S) > 0) andalso (al_at(S, 0) =:= 45)) of
        true -> ("(" ++ S ++ ")");
        false -> S
    end.

%% Scan forward from an offset to the next LF byte or end of string.
% -spec xaf_find_nl(string(), integer(), integer()) -> integer().
xaf_find_nl(S, I, N) ->
    xaf_scan_left_while(S, I, N, fun(C) -> (not (C =:= 10)) end).

%% Whitelist standard Lean 4 kernel axioms (propext, Classical.choice, Quot.sound) for oracle proofs.
% -spec xaf_allowed_axiom_p(string()) -> boolean().
xaf_allowed_axiom_p(Ax) ->
    ((Ax =:= "propext") orelse (Ax =:= "Classical.choice") orelse (Ax =:= "Quot.sound")).

%% Validate every comma-separated axiom name reported by Lean's #print axioms against the whitelist.
% -spec xaf_check_axioms_csv(string(), integer(), integer()) -> xafz_ok_any().
xaf_check_axioms_csv(S, I, N) ->
    case (I > N) of
        true -> [true];
        false ->
            Comma = string_find(S, ",", I),
            End = case (Comma < 0) of
                true -> N;
                false -> Comma
            end,
            Item = xaf_trim(al_sub(S, I, End)),
            Nxt = case (Comma < 0) of
                true -> al_wrap((N + 1));
                false -> al_wrap((Comma + 1))
            end,
            case (al_len(Item) =:= 0) of
                true -> xaf_check_axioms_csv(S, Nxt, N);
                false -> case al_truthy(xaf_allowed_axiom_p(Item)) of
                    true -> xaf_check_axioms_csv(S, Nxt, N);
                    false -> [nil | Item]
                end
            end
    end.

%% Scan Lean 4 output line by line to reject warnings/forbidden axioms and require an oracle_match axiom report.
% -spec xaf_verify_oracle_axioms_loop(string(), integer(), integer(), boolean()) -> xafz_ok_any().
xaf_verify_oracle_axioms_loop(Text, I, N, FoundOk) ->
    case (I >= N) of
        true ->
            case al_truthy(FoundOk) of
                true -> [true];
                false -> [nil | "missing #print axioms oracle_match report"]
            end;
        false ->
            Nl = xaf_find_nl(Text, I, N),
            Line = al_sub(Text, I, Nl),
            Nxt = case (Nl < N) of
                true -> al_wrap((Nl + 1));
                false -> N
            end,
            Low = string:lowercase(Line),
            case al_truthy(xaf_contains(Low, "warning:")) of
                true -> [nil | ("lean emitted warning: " ++ xaf_trunc(Line, 160))];
                false ->
                    NoaxP = xaf_contains(Line, "'oracle_match' does not depend on any axioms"),
                    DepPos = string_find(Line, "' depends on axioms: [", 0),
                    case al_truthy(NoaxP) of
                        true -> xaf_verify_oracle_axioms_loop(Text, Nxt, N, true);
                        false -> case (DepPos >= 0) of
                            true -> Lb = al_wrap((DepPos + 22)),
                            Rb = string_find(Line, "]", Lb),
                            case (Rb < 0) of
                                true -> [nil | ("malformed axiom line: " ++ xaf_trunc(Line, 160))];
                                false ->
                                    Chk = xaf_check_axioms_csv(al_sub(Line, Lb, Rb), 0, al_wrap((Rb - Lb))),
                                    case al_null(al_car(Chk)) of
                                        true -> [nil | ("forbidden axiom in Lean oracle: " ++ al_cdr(Chk))];
                                        false ->
                                            xaf_verify_oracle_axioms_loop(
                                                Text,
                                                Nxt,
                                                N,
                                                case FoundOk of
                                                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                    _ ->
                                                        xaf_contains(Line, "'oracle_match' depends on axioms:")
                                                end
                                            )
                                    end
                            end;
                            false -> xaf_verify_oracle_axioms_loop(Text, Nxt, N, FoundOk)
                        end
                    end
            end
    end.

%% Extract a fuzz case to Lean 4 via alien-lean, append an oracle_match decide theorem, and kernel-check it with zero sorry/warnings.
% !caps: (!fs !exec)
% -spec xaf_verify_lean_oracle(xafz_cfg(), string(), string(), string(), string()) -> any().
xaf_verify_lean_oracle(Cfg, Td, CaseId, Lp, NativeOut) ->
    LeanTool = maps:get("lean", Cfg, nil),
    LeanBin = maps:get("lean-bin", Cfg, nil),
    case ((LeanBin =:= nil orelse LeanBin =:= []) orelse (not al_truthy(xaf_file_exists_p(LeanTool)))) of
        true -> (CaseId ++ " Lean oracle requested but lean tool/binary unavailable");
        false ->
            LeanFile = xaf_path_join(Td, (CaseId ++ ".lean")),
            {values, OkEx, MsgEx} = xaf_run_cmd(
                [LeanTool, "--file", Lp, "--module", "FuzzCheck", "--out", LeanFile],
                (CaseId ++ " alien-lean")
            ),
            case (OkEx =:= nil orelse OkEx =:= []) of
                true -> MsgEx;
                false ->
                    Lsrc = read_file(LeanFile),
                    Lint = xaf_format_lean_int(NativeOut),
                    HasTyped = xaf_contains(Lsrc, "def fuzz_main_typed"),
                    Thm = case al_truthy(HasTyped) of
                        true -> ("\n-- Differential fuzz oracle\n" ++ "theorem oracle_match : FuzzCheck.fuzz_main_typed = " ++ Lint ++ " := by decide\n" ++ "#print axioms oracle_match\n");
                        false -> ("\n-- Differential fuzz oracle (BigInt/AVal)\n" ++ "theorem oracle_match : FuzzCheck.fuzz_main = .int " ++ Lint ++ " := by decide\n" ++ "#print axioms oracle_match\n")
                    end,
                    FullLean = (Lsrc ++ Thm),
                    case al_truthy(xaf_contains(FullLean, "sorry")) of
                        true -> (CaseId ++ " generated Lean file contains sorry");
                        false ->
                            write_file(LeanFile, FullLean),
                            Res = sys_exec([LeanBin, LeanFile], ""),
                            Rc = al_nth(0, Res),
                            Out = al_nth(1, Res),
                            Err = al_nth(2, Res),
                            FullOut = (Out ++ "\n" ++ Err),
                            BtSorry = ("uses " ++ bytes_byte(96) ++ "sorry" ++ bytes_byte(96)),
                            case ((Rc < 0) orelse (Rc >= 128)) of
                                true -> (CaseId ++ " lean SIGNAL CRASH rc=" ++ al_str(Rc));
                                false -> case (not (Rc =:= 0)) of
                                    true -> (CaseId ++ " lean oracle mismatch rc=" ++ al_str(Rc) ++ " expected=" ++ NativeOut ++ " err=" ++ xaf_trunc(Err, 240) ++ " out=" ++ xaf_trunc(Out, 240));
                                    false -> case (al_truthy(xaf_contains(FullOut, "sorryAx")) orelse
                                        al_truthy(xaf_contains(FullOut, "uses 'sorry'")) orelse
                                        al_truthy(xaf_contains(FullOut, BtSorry))) of
                                        true -> (CaseId ++ " lean oracle used sorryAx/sorry");
                                        false -> AxChk = xaf_verify_oracle_axioms_loop(FullOut, 0, al_len(FullOut), nil),
                                        case al_null(al_car(AxChk)) of
                                            true -> (CaseId ++ " lean oracle axiom/warning check failed: " ++ al_cdr(AxChk));
                                            false -> nil
                                        end
                                    end
                                end
                            end
                    end
            end
    end.

%% Run the live alien-ir-verify CFG verifier on a fuzz program and require an explicit IR-VERIFY PASS marker.
% !caps: !exec
% -spec xaf_verify_ir_case(xafz_cfg(), string(), string()) -> any().
xaf_verify_ir_case(Cfg, CaseId, Lp) ->
    case (not al_truthy(maps:get("ir-verify", Cfg, nil))) of
        true -> nil;
        false ->
            IrVer = maps:get("ir-verifier", Cfg, nil),
            Comp = maps:get("compiler", Cfg, nil),
            Res = sys_exec([IrVer, "--compiler", Comp, "--file", Lp], ""),
            Rc = al_nth(0, Res),
            Out = al_nth(1, Res),
            Err = al_nth(2, Res),
            case ((Rc < 0) orelse (Rc >= 128)) of
                true -> (CaseId ++ " alien-ir-verify SIGNAL CRASH rc=" ++ al_str(Rc) ++ " out=" ++ xaf_trunc(Out, 320) ++ " err=" ++ xaf_trunc(Err, 320));
                false -> case (not (Rc =:= 0)) of
                    true -> (CaseId ++ " alien-ir-verify FAILED rc=" ++ al_str(Rc) ++ " out=" ++ xaf_trunc(Out, 320) ++ " err=" ++ xaf_trunc(Err, 320));
                    false -> case (not al_truthy(xaf_contains(Out, "IR-VERIFY PASS"))) of
                        true -> (CaseId ++ " alien-ir-verify missing IR-VERIFY PASS marker" ++ " out=" ++ xaf_trunc(Out, 320) ++ " err=" ++ xaf_trunc(Err, 320));
                        false -> nil
                    end
                end
            end
    end.

%% Compile and execute an adversarial !try case across -O1, -O2, and GC64K, ensuring all guards fire with parity and pass IR verification.
% !caps: !exec
% -spec xaf_verify_adv_case(xafz_cfg(), string(), string(), string()) -> any().
xaf_verify_adv_case(Cfg, Td, CaseId, Lp) ->
    Comp = maps:get("compiler", Cfg, nil),
    Bp1 = xaf_path_join(Td, (CaseId ++ "_o1")),
    Bp2 = xaf_path_join(Td, (CaseId ++ "_o2")),
    {values, OkC1, MC1} = xaf_run_cmd(
        [Comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", Lp, "--out-elf", Bp1],
        (CaseId ++ " compile -O1")
    ),
    case (OkC1 =:= nil orelse OkC1 =:= []) of
        true -> MC1;
        false ->
            {values, OkC2, MC2} = xaf_run_cmd(
                [Comp, "--call", "xa-compile-to-elf-o2", "--aln-file-arg", Lp, "--out-elf", Bp2],
                (CaseId ++ " compile -O2")
            ),
            case (OkC2 =:= nil orelse OkC2 =:= []) of
                true -> MC2;
                false ->
                    {values, Ok1, Out1} = xaf_run_cmd([Bp1, "--call", "fuzz-main"], (CaseId ++ " run -O1")),
                    case (Ok1 =:= nil orelse Ok1 =:= []) of
                        true -> Out1;
                        false ->
                            {values, Ok2, Out2} = xaf_run_cmd([Bp2, "--call", "fuzz-main"], (CaseId ++ " run -O2")),
                            case (Ok2 =:= nil orelse Ok2 =:= []) of
                                true -> Out2;
                                false ->
                                    {values, Okg, Outg} = xaf_run_cmd([Bp2, "--gc-size", "65536", "--call", "fuzz-main"], (CaseId ++ " run GC64K")),
                                    case (Okg =:= nil orelse Okg =:= []) of
                                        true -> Outg;
                                        false ->
                                            S1 = xaf_trim(Out1),
                                            S2 = xaf_trim(Out2),
                                            Sg = xaf_trim(Outg),
                                            case al_truthy(xaf_contains(S1, "nil")) of
                                                true -> (CaseId ++ " adv check returned nil in -O1: " ++ S1);
                                                false -> case (not (S1 =:= S2)) of
                                                    true -> (CaseId ++ " adv -O1 vs -O2 mismatch: O1=" ++ S1 ++ " O2=" ++ S2);
                                                    false -> case (not (S1 =:= Sg)) of
                                                        true -> (CaseId ++ " adv -O2 vs GC64K mismatch: O2=" ++ S2 ++ " GC=" ++ Sg);
                                                        false -> xaf_verify_ir_case(Cfg, CaseId, Lp)
                                                    end
                                                end
                                            end
                                    end
                            end
                    end
            end
    end.

%% Run the full differential pipeline on a pure case: -O1, -O2, GC64K, alien-opt + -O2, alien-eval, optional IR verify, and Lean 4 oracle.
% !caps: (!fs !exec)
% -spec xaf_verify_pure_case(xafz_cfg(), string(), string(), integer(), string()) -> any().
xaf_verify_pure_case(Cfg, Td, CaseId, Mode, Lp) ->
    Comp = maps:get("compiler", Cfg, nil),
    EvalBin = maps:get("eval", Cfg, nil),
    OptBin = maps:get("opt", Cfg, nil),
    Bp1 = xaf_path_join(Td, (CaseId ++ "_o1")),
    Bp2 = xaf_path_join(Td, (CaseId ++ "_o2")),
    LpOpt = xaf_path_join(Td, (CaseId ++ "_opt.aln")),
    BpOpt = xaf_path_join(Td, (CaseId ++ "_opt_o2")),
    {values, OkC1, MC1} = xaf_run_cmd(
        [Comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", Lp, "--out-elf", Bp1],
        (CaseId ++ " compile -O1")
    ),
    case (OkC1 =:= nil orelse OkC1 =:= []) of
        true -> MC1;
        false ->
            {values, OkC2, MC2} = xaf_run_cmd(
                [Comp, "--call", "xa-compile-to-elf-o2", "--aln-file-arg", Lp, "--out-elf", Bp2],
                (CaseId ++ " compile -O2")
            ),
            case (OkC2 =:= nil orelse OkC2 =:= []) of
                true -> MC2;
                false ->
                    {values, Ok1, Out1} = xaf_run_cmd([Bp1, "--call", "fuzz-main"], (CaseId ++ " run -O1")),
                    case (Ok1 =:= nil orelse Ok1 =:= []) of
                        true -> Out1;
                        false ->
                            {values, Ok2, Out2} = xaf_run_cmd([Bp2, "--call", "fuzz-main"], (CaseId ++ " run -O2")),
                            case (Ok2 =:= nil orelse Ok2 =:= []) of
                                true -> Out2;
                                false ->
                                    {values, Okg, Outg} = xaf_run_cmd([Bp2, "--gc-size", "65536", "--call", "fuzz-main"], (CaseId ++ " run GC64K")),
                                    case (Okg =:= nil orelse Okg =:= []) of
                                        true -> Outg;
                                        false ->
                                            S1 = xaf_trim(Out1),
                                            S2 = xaf_trim(Out2),
                                            Sg = xaf_trim(Outg),
                                            case (not (S1 =:= S2)) of
                                                true -> (CaseId ++ " -O1 vs -O2 mismatch: O1=" ++ S1 ++ " O2=" ++ S2);
                                                false -> case (not (S1 =:= Sg)) of
                                                    true -> (CaseId ++ " -O2 vs GC64K mismatch: O2=" ++ S2 ++ " GC=" ++ Sg);
                                                    false -> EOpt = case (not al_truthy(xaf_file_exists_p(OptBin))) of
                                                        true -> (CaseId ++ " alien-opt binary not found: " ++ OptBin);
                                                        false ->
                                                            {values, Oko, Mo} = xaf_run_cmd([OptBin, "--file", Lp, "--out", LpOpt], (CaseId ++ " alien-opt")),
                                                            case (Oko =:= nil orelse Oko =:= []) of
                                                                true -> Mo;
                                                                false ->
                                                                    {values, Okco, Mco} = xaf_run_cmd(
                                                                        [Comp, "--call", "xa-compile-to-elf-o2", "--aln-file-arg", LpOpt, "--out-elf", BpOpt],
                                                                        (CaseId ++ " compile opt-O2")
                                                                    ),
                                                                    case (Okco =:= nil orelse Okco =:= []) of
                                                                        true -> Mco;
                                                                        false ->
                                                                            {values, Okro, Outo} = xaf_run_cmd([BpOpt, "--call", "fuzz-main"], (CaseId ++ " run opt-O2")),
                                                                            case (Okro =:= nil orelse Okro =:= []) of
                                                                                true -> Outo;
                                                                                false -> case (xaf_trim(Outo) =:= S1) of
                                                                                    true -> nil;
                                                                                    false -> (CaseId ++ " OPT-O2 mismatch: O1=" ++ S1 ++ " OPT=" ++ xaf_trim(Outo))
                                                                                end
                                                                            end
                                                                    end
                                                            end
                                                    end,
                                                    case (not (EOpt =:= nil orelse EOpt =:= [])) of
                                                        true -> EOpt;
                                                        false ->
                                                            EEv = case (not al_truthy(xaf_file_exists_p(EvalBin))) of
                                                                true -> (CaseId ++ " alien-eval binary not found: " ++ EvalBin);
                                                                false ->
                                                                    {values, Okev, Outev} = xaf_run_cmd([EvalBin, "--eval-file", Lp, "--call", "fuzz-main"], (CaseId ++ " alien-eval")),
                                                                    case (Okev =:= nil orelse Okev =:= []) of
                                                                        true -> Outev;
                                                                        false -> case (xaf_trim(Outev) =:= S1) of
                                                                            true -> nil;
                                                                            false -> (CaseId ++ " eval mismatch: O1=" ++ S1 ++ " EVAL=" ++ xaf_trim(Outev))
                                                                        end
                                                                    end
                                                            end,
                                                            case (not (EEv =:= nil orelse EEv =:= [])) of
                                                                true -> EEv;
                                                                false ->
                                                                    EIr = xaf_verify_ir_case(Cfg, CaseId, Lp),
                                                                    case (not (EIr =:= nil orelse EIr =:= [])) of
                                                                        true -> EIr;
                                                                        false -> case (al_truthy(maps:get("lean-oracle", Cfg, nil)) andalso ((Mode =:= 0) orelse (Mode =:= 1))) of
                                                                            true -> xaf_verify_lean_oracle(Cfg, Td, CaseId, Lp, S1);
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

%% Materialize a fuzz case source file in the temp workspace and dispatch to either adversarial or pure verification.
% !caps: (!fs !exec)
% -spec xaf_run_case(xafz_cfg(), string(), string(), integer(), string()) -> any().
xaf_run_case(Cfg, Td, CaseId, Mode, Src) ->
    Lp = xaf_path_join(Td, (CaseId ++ ".aln")),
    write_file(Lp, Src),
    case (Mode =:= 3) of
        true -> xaf_verify_adv_case(Cfg, Td, CaseId, Lp);
        false -> xaf_verify_pure_case(Cfg, Td, CaseId, Mode, Lp)
    end.

%% Sequentially execute curated --self-test cases, stopping on the first mismatch while tallying Lean and IR checks.
% !caps: (!fs !exec)
% -spec xaf_run_curated_loop(xafz_cfg(), string(), xafz_job_list(), integer(), integer()) -> any().
xaf_run_curated_loop(Cfg, Td, Cases, LeanCnt, IrCnt) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> {values, nil, LeanCnt, IrCnt};
        false ->
            C = al_car(Cases),
            Mode = al_nth(0, C),
            Cname = al_nth(1, C),
            Src = al_nth(2, C),
            Err = xaf_run_case(Cfg, Td, Cname, Mode, Src),
            case (not (Err =:= nil orelse Err =:= [])) of
                true -> {values, Err, LeanCnt, IrCnt};
                false ->
                    Nlean = case (al_truthy(al_map_get_or(Cfg, "lean-oracle", nil)) andalso ((Mode =:= 0) orelse (Mode =:= 1))) of
                        true -> al_wrap((LeanCnt + 1));
                        false -> LeanCnt
                    end,
                    Nir = case al_truthy(al_map_get_or(Cfg, "ir-verify", nil)) of
                        true -> al_wrap((IrCnt + 1));
                        false -> IrCnt
                    end,
                    xaf_run_curated_loop(Cfg, Td, al_cdr(Cases), Nlean, Nir)
            end
    end.

%% Dispatch a PRNG seed and generator mode (0..4) to the corresponding fuzz program synthesizer.
% -spec xaf_gen_by_mode(integer(), integer()) -> any().
xaf_gen_by_mode(Seed, Mode) ->
    case Mode of
        0 -> xaf_gen_int_prog(Seed);
        1 -> xaf_gen_adt_prog(Seed);
        2 -> xaf_gen_o2_stress_prog(Seed);
        3 -> xaf_gen_adv_prog(Seed);
        _ -> xaf_gen_jit_stress_prog(Seed)
    end.

%% Sequentially synthesize and differentially verify random fuzz cases cycling across all 5 generator modes.
% !caps: (!fs !exec)
% -spec xaf_run_fuzz_loop(xafz_cfg(), string(), integer(), integer(), integer(), integer(), integer()) -> any().
xaf_run_fuzz_loop(Cfg, Td, I, Total, Seed, LeanCnt, IrCnt) ->
    case (I >= Total) of
        true -> {values, nil, LeanCnt, IrCnt, Seed};
        false ->
            Mode = al_mod(I, 5),
            Cid = ("fuzz_" ++ al_str(I)),
            {values, S2, Src} = xaf_gen_by_mode(Seed, Mode),
            Err = xaf_run_case(Cfg, Td, Cid, Mode, Src),
            case (not (Err =:= nil orelse Err =:= [])) of
                true -> {values, Err, LeanCnt, IrCnt, S2};
                false ->
                    Nlean = case (al_truthy(al_map_get_or(Cfg, "lean-oracle", nil)) andalso ((Mode =:= 0) orelse (Mode =:= 1))) of
                        true -> al_wrap((LeanCnt + 1));
                        false -> LeanCnt
                    end,
                    Nir = case al_truthy(al_map_get_or(Cfg, "ir-verify", nil)) of
                        true -> al_wrap((IrCnt + 1));
                        false -> IrCnt
                    end,
                    xaf_run_fuzz_loop(Cfg, Td, al_wrap((I + 1)), Total, S2, Nlean, Nir)
            end
    end.

%% Dispatch a JIT-batch generator mode (0,1,2,4) to a pure synthesizer safe for in-process JIT sandboxing.
% -spec xaf_gen_jit_batch_by_mode(integer(), integer()) -> any().
xaf_gen_jit_batch_by_mode(Seed, Mode) ->
    case Mode of
        0 -> xaf_gen_int_prog(Seed);
        1 -> xaf_gen_adt_prog(Seed);
        2 -> xaf_gen_o2_stress_prog_ex(Seed, true);
        _ -> xaf_gen_jit_stress_prog(Seed)
    end.

%% Synthesize a batch of JIT fuzz cases into one S-expression table while sampling up to 16 cases for alien-eval cross-checking.
% -spec xaf_gen_jit_batch_loop(integer(), integer(), integer(), xafz_str_list(), xafz_eval_case_list(), integer()) -> any().
xaf_gen_jit_batch_loop(I, N, Seed, AccLines, EvalCases, EvalCnt) ->
    case (I >= N) of
        true -> {values, Seed, string_join(lists:reverse(AccLines), "\n"), lists:reverse(EvalCases)};
        false ->
            Mode = xaf_nth_list_or([0, 1, 2, 4], al_mod(I, 4), 0),
            {values, S2, Src} = xaf_gen_jit_batch_by_mode(Seed, Mode),
            Datum = ("(" ++ al_str(I) ++ " " ++ format_sexp(Src) ++ " (" ++ Src ++ "))"),
            TakeEv = ((al_mod(I, 5) =:= 0) andalso (EvalCnt < 16)),
            Nevs = case al_truthy(TakeEv) of
                true -> [[I | Src] | EvalCases];
                false -> EvalCases
            end,
            Nevc = case al_truthy(TakeEv) of
                true -> al_wrap((EvalCnt + 1));
                false -> EvalCnt
            end,
            xaf_gen_jit_batch_loop(al_wrap((I + 1)), N, S2, [Datum | AccLines], Nevs, Nevc)
    end.

%% Return the Alien driver source executed inside --jit-aln to run Tier-1 JIT and sampled Tier-2 seccomp-bpf parity checks.
% -spec xaf_jit_batch_driver_src() -> string().
xaf_jit_batch_driver_src() ->
    string_join(
        [
            "(def xaf-jb-ok-p (r)",
            "  (and (vecp r) (and (fx>= (len r) 2) (eq (at r 0) 'ok))))",
            "(def xaf-jb-loop (cases idx total t2-cnt) (!io !jit)",
            "  (if (null cases)",
            "    (progn",
            "      (print (cat \"BATCH_OK \" (str total) \" \" (str t2-cnt)))",
            "      0)",
            "    (let* ((ent (car cases))",
            "           (cid (nth 0 ent))",
            "           (src-str (nth 1 ent))",
            "           (forms (nth 2 ent))",
            "           (r1 (xa-jit-sandbox forms \"fuzz-main\" nil \"none\" 16777216 500000)))",
            "      (if (not (xaf-jb-ok-p r1))",
            "        (progn",
            "          (print (cat \"BATCH_ERR jit_batch_\" (str cid) \" Tier1 JIT failed: \" (format-sexp r1)))",
            "          1)",
            "        (let ((s1 (format-sexp (at r1 1)))",
            "              (do-t2 (fx= (fxmod idx 4) (fxmod (fxshr idx 2) 4))))",
            "          (if (not do-t2)",
            "            (progn",
            "              (print (cat \"CASE \" (str cid) \" \" s1))",
            "              (xaf-jb-loop (cdr cases) (fx+ idx 1) (fx+ total 1) t2-cnt))",
            "            (let ((r2 (xa-jit-sandbox-isolated src-str \"fuzz-main\" nil \"none\" 16777216 500000 5000)))",
            "              (if (not (xaf-jb-ok-p r2))",
            "                (progn",
            "                  (print (cat \"BATCH_ERR jit_batch_\" (str cid) \" Tier2 seccomp JIT failed: \" (format-sexp r2)))",
            "                  1)",
            "                (let ((s2 (format-sexp (at r2 1))))",
            "                  (if (not (equal s1 s2))",
            "                    (progn",
            "                      (print (cat \"BATCH_ERR jit_batch_\" (str cid) \" Tier1 vs Tier2 seccomp mismatch: T1=\" s1 \" T2=\" s2))",
            "                      1)",
            "                    (progn",
            "                      (print (cat \"CASE \" (str cid) \" \" s1))",
            "                      (xaf-jb-loop (cdr cases) (fx+ idx 1) (fx+ total 1) (fx+ t2-cnt 1)))))))))))))",
            "(def xaf-jit-batch-run (cases) (!io !jit)",
            "  (xaf-jb-loop cases 0 0 0))"
        ],
        "\n"
    ).

%% Parse CASE, BATCH_OK, and BATCH_ERR lines from the JIT batch driver and verify exact case and Tier-2 counts.
% -spec xaf_parse_batch_out_loop(string(), integer(), integer(), integer(), xafz_str_map(), boolean(), integer()) -> any().
xaf_parse_batch_out_loop(Text, I, N, ExpN, ResMap, OkP, T2Cnt) ->
    case (I >= N) of
        true ->
            case (al_truthy(OkP) andalso (al_len(ResMap) =:= ExpN)) of
                true -> {values, true, ResMap, T2Cnt, nil};
                false -> {values, nil, ResMap, T2Cnt, ("jit-batch incomplete output: parsed=" ++ al_str(al_len(ResMap)) ++ " expected=" ++ al_str(ExpN))}
            end;
        false ->
            Nl = xaf_find_nl(Text, I, N),
            Line = xaf_trim(al_sub(Text, I, Nl)),
            Ln = al_len(Line),
            Nxt = case (Nl < N) of
                true -> al_wrap((Nl + 1));
                false -> N
            end,
            case ((Ln >= 10) andalso (al_sub(Line, 0, 10) =:= "BATCH_ERR ")) of
                true -> {values, nil, ResMap, T2Cnt, al_sub(Line, 10, Ln)};
                false -> case ((Ln >= 5) andalso (al_sub(Line, 0, 5) =:= "CASE ")) of
                    true -> Sp = string_find(Line, " ", 5),
                    case (Sp =< 5) of
                        true -> {values, nil, ResMap, T2Cnt, ("malformed CASE line: " ++ xaf_trunc(Line, 160))};
                        false ->
                            CidS = al_sub(Line, 5, Sp),
                            ValS = xaf_trim(al_sub(Line, al_wrap((Sp + 1)), Ln)),
                            xaf_parse_batch_out_loop(Text, Nxt, N, ExpN, al_put(ResMap, CidS, ValS), OkP, T2Cnt)
                    end;
                    false -> case ((Ln >= 9) andalso (al_sub(Line, 0, 9) =:= "BATCH_OK ")) of
                        true -> Sp_1 = string_find(Line, " ", 9),
                        case (Sp_1 =< 9) of
                            true -> {values, nil, ResMap, T2Cnt, ("malformed BATCH_OK line: " ++ xaf_trunc(Line, 160))};
                            false ->
                                CntN = xaf_parse_uint(al_sub(Line, 9, Sp_1)),
                                T2N = xaf_parse_uint(xaf_trim(al_sub(Line, al_wrap((Sp_1 + 1)), Ln))),
                                case ((CntN =:= nil orelse CntN =:= []) orelse
                                    (T2N =:= nil orelse T2N =:= []) orelse
                                    (not ((CntN =:= ExpN) andalso ((ExpN =< 0) orelse (T2N > 0))))) of
                                    true -> {values, nil, ResMap, T2Cnt, ("unexpected BATCH_OK counts: " ++ xaf_trunc(Line, 160))};
                                    false -> xaf_parse_batch_out_loop(Text, Nxt, N, ExpN, ResMap, true, T2N)
                                end
                        end;
                        false -> xaf_parse_batch_out_loop(Text, Nxt, N, ExpN, ResMap, OkP, T2Cnt)
                    end
                end
            end
    end.

%% Locate the first differing line between normal and GC64K JIT batch transcripts for failure diagnostics.
% -spec xaf_first_line_diff(string(), string(), integer(), integer(), integer(), integer(), integer()) -> string().
xaf_first_line_diff(S1, S2, I1, I2, N1, N2, Lno) ->
    case ((I1 >= N1) andalso (I2 >= N2)) of
        true -> "outputs differed only in trailing whitespace";
        false ->
            Nl1 = xaf_find_nl(S1, I1, N1),
            Nl2 = xaf_find_nl(S2, I2, N2),
            L1 = case (I1 >= N1) of
                true -> "<EOF>";
                false -> al_sub(S1, I1, Nl1)
            end,
            L2 = case (I2 >= N2) of
                true -> "<EOF>";
                false -> al_sub(S2, I2, Nl2)
            end,
            Nx1 = case (Nl1 < N1) of
                true -> al_wrap((Nl1 + 1));
                false -> N1
            end,
            Nx2 = case (Nl2 < N2) of
                true -> al_wrap((Nl2 + 1));
                false -> N2
            end,
            case (not (L1 =:= L2)) of
                true -> ("line " ++ al_str(Lno) ++ " NORM=" ++ xaf_trunc(L1, 120) ++ " GC64K=" ++ xaf_trunc(L2, 120));
                false -> xaf_first_line_diff(S1, S2, Nx1, Nx2, N1, N2, al_wrap((Lno + 1)))
            end
    end.

%% Cross-check sampled JIT batch outputs against the standalone alien-eval interpreter.
% !caps: (!fs !exec)
% -spec xaf_verify_jit_eval_loop(string(), string(), xafz_eval_case_list(), xafz_str_map(), integer()) -> any().
xaf_verify_jit_eval_loop(EvalBin, Td, EvalCases, ResMap, Checked) ->
    case (EvalCases =:= nil orelse EvalCases =:= []) of
        true -> {values, nil, Checked};
        false ->
            Ent = al_car(EvalCases),
            Cid = al_car(Ent),
            Src = al_cdr(Ent),
            CidS = al_str(Cid),
            Lp = xaf_path_join(Td, ("jit_ev_" ++ CidS ++ ".aln")),
            case (not maps:is_key(CidS, ResMap)) of
                true -> {values, ("jit_batch_" ++ CidS ++ " missing JIT result for eval cross-check"), Checked};
                false ->
                    Jval = al_map_get_or(ResMap, CidS, ""),
                    write_file(Lp, Src),
                    {values, Okev, Outev} = xaf_run_cmd(
                        [EvalBin, "--eval-file", Lp, "--call", "fuzz-main"],
                        ("jit_batch_" ++ CidS ++ " alien-eval")
                    ),
                    case (Okev =:= nil orelse Okev =:= []) of
                        true -> {values, Outev, Checked};
                        false ->
                            EvS = xaf_trim(Outev),
                            case (not (EvS =:= Jval)) of
                                true -> {values, ("jit_batch_" ++ CidS ++ " JIT vs alien-eval mismatch: JIT=" ++ Jval ++ " EVAL=" ++ EvS), Checked};
                                false -> xaf_verify_jit_eval_loop(EvalBin, Td, al_cdr(EvalCases), ResMap, al_wrap((Checked + 1)))
                            end
                    end
            end
    end.

%% Execute the fast JIT batch harness under normal and GC64K heaps (Tier-1 + Tier-2 seccomp-bpf) and cross-check sampled cases with alien-eval.
% !caps: (!fs !exec)
% -spec xaf_run_jit_batch(xafz_cfg(), string(), integer(), integer()) -> any().
xaf_run_jit_batch(Cfg, Td, JitN, Seed) ->
    case (JitN =< 0) of
        true -> {values, nil, 0, 0};
        false ->
            Comp = maps:get("compiler", Cfg, nil),
            EvalBin = maps:get("eval", Cfg, nil),
            DataLp = xaf_path_join(Td, "jit_batch.aln"),
            DrvLp = xaf_path_join(Td, "jit_batch_drv.aln"),
            {values, _S2, DataSrc, EvalCases} = xaf_gen_jit_batch_loop(0, JitN, (Seed bxor 1659781337), nil, nil, 0),
            write_file(DataLp, DataSrc),
            write_file(DrvLp, xaf_jit_batch_driver_src()),
            {values, Ok1, Out1} = xaf_run_cmd(
                [Comp, "--jit-aln", DrvLp, "--call", "xaf-jit-batch-run", "--aln-file-arg", DataLp],
                "jit-batch Run 1 (Tier1 + Tier2 seccomp)"
            ),
            case (Ok1 =:= nil orelse Ok1 =:= []) of
                true -> {values, Out1, 0, 0};
                false ->
                    {values, Pok1, ResMap, T2Cnt, Perr1} = xaf_parse_batch_out_loop(Out1, 0, al_len(Out1), JitN, #{}, nil, 0),
                    case (Pok1 =:= nil orelse Pok1 =:= []) of
                        true -> {values, ("jit-batch Run 1 failed: " ++ Perr1), 0, 0};
                        false ->
                            {values, Ok2, Out2} = xaf_run_cmd(
                                [
                                    Comp,
                                    "--gc-size",
                                    "65536",
                                    "--jit-aln",
                                    DrvLp,
                                    "--call",
                                    "xaf-jit-batch-run",
                                    "--aln-file-arg",
                                    DataLp
                                ],
                                "jit-batch Run 2 (GC64K Tier1 + Tier2 seccomp)"
                            ),
                            case (Ok2 =:= nil orelse Ok2 =:= []) of
                                true -> {values, Out2, 0, 0};
                                false ->
                                    T1 = xaf_trim(Out1),
                                    T2 = xaf_trim(Out2),
                                    case (not (T1 =:= T2)) of
                                        true -> {values, ("jit-batch normal vs GC64K mismatch: " ++ xaf_first_line_diff(T1, T2, 0, 0, al_len(T1), al_len(T2), 1)), 0, 0};
                                        false ->
                                            {values, Eev, JeCnt} = xaf_verify_jit_eval_loop(EvalBin, Td, EvalCases, ResMap, 0),
                                            case (not (Eev =:= nil orelse Eev =:= [])) of
                                                true -> {values, Eev, 0, 0};
                                                false -> {values, nil, T2Cnt, JeCnt}
                                            end
                                    end
                            end
                    end
            end
    end.

%% Return the smaller of two fixnum integers.
% -spec xaf_min2(integer(), integer()) -> integer().
xaf_min2(A, B) ->
    case (A < B) of
        true -> A;
        false -> B
    end.

%% Pack the read-only worker tool paths and flags into a map for actor pool workers.
% -spec xaf_worker_cfg(string(), string(), string(), string(), boolean(), string(), any(), boolean()) -> xafz_cfg().
xaf_worker_cfg(Comp, OptBin, EvalBin, IrVer, IrVerify, LeanTool, LeanBin, LeanOracle) ->
    M = #{},
    M_1 = al_put(M, "compiler", Comp),
    M_2 = al_put(M_1, "opt", OptBin),
    M_3 = al_put(M_2, "eval", EvalBin),
    M_4 = al_put(M_3, "ir-verifier", IrVer),
    M_5 = al_put(M_4, "ir-verify", IrVerify),
    M_6 = al_put(M_5, "lean", LeanTool),
    M_7 = al_put(M_6, "lean-bin", LeanBin),
    M_8 = al_put(M_7, "lean-oracle", LeanOracle),
    M_8.

%% Execute one queued pool job (either a full differential case or the JIT batch) inside a worker actor.
% !caps: (!fs !exec)
% -spec xaf_exec_pool_job(xafz_cfg(), string(), list()) -> list().
xaf_exec_pool_job(Cfg, Td, Job) ->
    Kind = al_nth(0, Job),
    Idx = al_nth(1, Job),
    case (Kind =:= 'case') of
        true ->
            Cid = al_nth(2, Job),
            Mode = al_nth(3, Job),
            Src = al_nth(4, Job),
            Err = xaf_run_case(Cfg, Td, Cid, Mode, Src),
            [Idx, Cid, Err, 0, 0];
        false ->
            JitN = al_nth(2, Job),
            SeedAfter = al_nth(3, Job),
            {values, Err_1, T2N, JeN} = xaf_run_jit_batch(Cfg, Td, JitN, SeedAfter),
            [Idx, "jit-batch", Err_1, T2N, JeN]
    end.

%% Extract the job index and human-readable case id for active-worker tracking and crash attribution.
% -spec xaf_job_meta(list()) -> list().
xaf_job_meta(Job) ->
    Idx = al_nth(1, Job),
    Cid = case (al_nth(0, Job) =:= 'case') of
        true -> al_nth(2, Job);
        false -> "jit-batch"
    end,
    [Idx, Cid].

%% Receive fuzz jobs from the coordinator, run each under xa-try, and send tagged results back until nil shutdown.
% !caps: (!actors !fs !exec !try)
% -spec xaf_pool_worker_loop(pid(), xafz_cfg(), string()) -> any().
xaf_pool_worker_loop(Parent, Cfg, Td) ->
    Cont = receive
        nil -> nil;
        Job -> Tr = al_try(fun() -> xaf_exec_pool_job(Cfg, Td, Job) end),
        Res = case ((is_tuple(Tr) andalso element(1, Tr) =:= al_vec) andalso (al_vec_get_or(Tr, 0, nil) =:= ok)) of
            true -> al_vec_get_or(Tr, 1, nil);
            false ->
                Meta = xaf_job_meta(Job),
                Idx = al_nth(0, Meta),
                Cid = al_nth(1, Meta),
                [Idx, Cid, ("fuzz worker exception: " ++ al_str(al_vec_get_or(Tr, 1, nil))), 0, 0]
        end,
        (Parent ! [self() | Res]),
        true
    end,
    case al_truthy(Cont) of
        true -> xaf_pool_worker_loop(Parent, Cfg, Td);
        false -> nil
    end.

%% Actor entrypoint that reconstructs worker config from spawn arguments and enters the job loop.
% !caps: (!actors !fs !exec !try)
% -spec xaf_pool_worker(pid(), string(), string(), string(), string(), string(), boolean(), string(), any(), boolean()) -> any().
xaf_pool_worker(Parent, Td, Comp, OptBin, EvalBin, IrVer, IrVerify, LeanTool, LeanBin, LeanOracle) ->
    Cfg = xaf_worker_cfg(Comp, OptBin, EvalBin, IrVer, IrVerify, LeanTool, LeanBin, LeanOracle),
    xaf_pool_worker_loop(Parent, Cfg, Td).

%% Spawn and monitor n worker actors for bounded parallel fuzz execution.
% !caps: (!actors !fs !exec !try)
% -spec xaf_spawn_pool_workers(pid(), integer(), string(), xafz_cfg(), xafz_pid_list()) -> xafz_pid_list().
xaf_spawn_pool_workers(Parent, N, Td, Cfg, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false ->
            Pid = spawn(fun() -> xaf_pool_worker(Parent, Td, maps:get("compiler", Cfg, nil), maps:get("opt", Cfg, nil), maps:get("eval", Cfg, nil), maps:get("ir-verifier", Cfg, nil), maps:get("ir-verify", Cfg, nil), maps:get("lean", Cfg, nil), maps:get("lean-bin", Cfg, nil), maps:get("lean-oracle", Cfg, nil)) end),
            monitor(Pid),
            xaf_spawn_pool_workers(Parent, al_wrap((N - 1)), Td, Cfg, [Pid | Acc])
    end.

%% Prime each spawned worker actor with its first queued job (or nil if fewer jobs than workers).
% !caps: !actors
% -spec xaf_dispatch_init(xafz_pid_list(), xafz_job_list(), integer(), xafz_active_map()) -> any().
xaf_dispatch_init(Pids, Jobs, Pending, Active) ->
    case (Pids =:= nil orelse Pids =:= []) of
        true -> {values, Jobs, Pending, Active};
        false -> case (Jobs =:= nil orelse Jobs =:= []) of
            true -> (al_car(Pids) ! nil),
            xaf_dispatch_init(al_cdr(Pids), nil, Pending, Active);
            false -> Wpid = al_car(Pids),
            Job = al_car(Jobs),
            (Wpid ! Job),
            xaf_dispatch_init(
                al_cdr(Pids),
                al_cdr(Jobs),
                al_wrap((Pending + 1)),
                al_put(Active, Wpid, xaf_job_meta(Job))
            )
        end
    end.

%% Mark all remaining undispatched jobs as failed when no live workers remain after worker crashes.
% -spec xaf_fail_queued(xafz_job_list(), any(), xafz_pool_res_map()) -> xafz_pool_res_map().
xaf_fail_queued(RemJobs, Reason, ResMap) ->
    case (RemJobs =:= nil orelse RemJobs =:= []) of
        true -> ResMap;
        false ->
            Meta = xaf_job_meta(al_car(RemJobs)),
            Idx = al_nth(0, Meta),
            Cid = al_nth(1, Meta),
            Msg = ("fuzz worker crashed on " ++ Cid ++ ": " ++ al_str(Reason)),
            xaf_fail_queued(al_cdr(RemJobs), Reason, al_put(ResMap, Idx, [Cid, Msg, 0, 0]))
    end.

%% Coordinate worker completions, monitor 'down crash notices, and feed queued jobs until all results settle.
% !caps: !actors
% -spec xaf_pool_loop(xafz_job_list(), integer(), xafz_pool_res_map(), xafz_active_map()) -> xafz_pool_res_map().
xaf_pool_loop(RemJobs, Pending, ResMap, Active) ->
    case (Pending =< 0) of
        true -> ResMap;
        false ->
            Wrap = receive AlMsg_1 -> AlMsg_1 end,
            case ((is_list(Wrap) andalso Wrap =/= []) andalso (al_car(Wrap) =:= down)) of
                true ->
                    Wpid = al_nth(1, Wrap),
                    Reason = al_nth(2, Wrap),
                    Meta = al_map_get_or(Active, Wpid, nil),
                    case (Meta =:= nil orelse Meta =:= []) of
                        true -> xaf_pool_loop(RemJobs, Pending, ResMap, Active);
                        false ->
                            Idx = al_nth(0, Meta),
                            Cid = al_nth(1, Meta),
                            Msg = ("fuzz worker crashed on " ++ Cid ++ ": " ++ al_str(Reason)),
                            Nactive = case maps:is_key(Wpid, Active) of
                                true -> maps:remove(Wpid, Active);
                                false -> Active
                            end,
                            Nrm = al_put(ResMap, Idx, [Cid, Msg, 0, 0]),
                            Npend = al_wrap((Pending - 1)),
                            case ((Npend =< 0) andalso (is_list(RemJobs) andalso RemJobs =/= [])) of
                                true -> xaf_pool_loop(nil, 0, xaf_fail_queued(RemJobs, Reason, Nrm), Nactive);
                                false -> xaf_pool_loop(RemJobs, Npend, Nrm, Nactive)
                            end
                    end;
                false ->
                    Wpid_1 = al_car(Wrap),
                    Res = al_cdr(Wrap),
                    Idx_1 = al_nth(0, Res),
                    Nactive_1 = case maps:is_key(Wpid_1, Active) of
                        true -> maps:remove(Wpid_1, Active);
                        false -> Active
                    end,
                    Nrm_1 = al_put(ResMap, Idx_1, al_cdr(Res)),
                    case (RemJobs =:= nil orelse RemJobs =:= []) of
                        true ->
                            (Wpid_1 ! nil),
                            xaf_pool_loop(nil, al_wrap((Pending - 1)), Nrm_1, Nactive_1);
                        false ->
                            Njob = al_car(RemJobs),
                            (Wpid_1 ! Njob),
                            xaf_pool_loop(al_cdr(RemJobs), Pending, Nrm_1, al_put(Nactive_1, Wpid_1, xaf_job_meta(Njob)))
                    end
            end
    end.

%% Wrap curated --self-test cases into indexed actor pool jobs and pre-count expected Lean/IR checks.
% -spec xaf_build_curated_jobs(xafz_job_list(), integer(), boolean(), boolean(), integer(), integer(), xafz_job_list()) -> any().
xaf_build_curated_jobs(Cases, Idx, WantLean, WantIr, LeanCnt, IrCnt, Acc) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> {values, lists:reverse(Acc), Idx, LeanCnt, IrCnt};
        false ->
            C = al_car(Cases),
            Mode = al_nth(0, C),
            Cname = al_nth(1, C),
            Src = al_nth(2, C),
            Job = ['case', Idx, Cname, Mode, Src],
            Nlean = case (al_truthy(WantLean) andalso ((Mode =:= 0) orelse (Mode =:= 1))) of
                true -> al_wrap((LeanCnt + 1));
                false -> LeanCnt
            end,
            Nir = case al_truthy(WantIr) of
                true -> al_wrap((IrCnt + 1));
                false -> IrCnt
            end,
            xaf_build_curated_jobs(al_cdr(Cases), al_wrap((Idx + 1)), WantLean, WantIr, Nlean, Nir, [Job | Acc])
    end.

%% Pre-generate deterministic random fuzz programs into indexed actor pool jobs so parallelism preserves seed order.
% -spec xaf_build_fuzz_jobs(integer(), integer(), integer(), integer(), boolean(), boolean(), integer(), integer(), xafz_job_list()) -> any().
xaf_build_fuzz_jobs(I, Total, Idx, Seed, WantLean, WantIr, LeanCnt, IrCnt, Acc) ->
    case (I >= Total) of
        true -> {values, lists:reverse(Acc), Idx, Seed, LeanCnt, IrCnt};
        false ->
            Mode = al_mod(I, 5),
            Cid = ("fuzz_" ++ al_str(I)),
            {values, S2, Src} = xaf_gen_by_mode(Seed, Mode),
            Job = ['case', Idx, Cid, Mode, Src],
            Nlean = case (al_truthy(WantLean) andalso ((Mode =:= 0) orelse (Mode =:= 1))) of
                true -> al_wrap((LeanCnt + 1));
                false -> LeanCnt
            end,
            Nir = case al_truthy(WantIr) of
                true -> al_wrap((IrCnt + 1));
                false -> IrCnt
            end,
            xaf_build_fuzz_jobs(
                al_wrap((I + 1)),
                Total,
                al_wrap((Idx + 1)),
                S2,
                WantLean,
                WantIr,
                Nlean,
                Nir,
                [Job | Acc]
            )
    end.

%% Scan settled pool results in deterministic index order and return the first missing or failing case error.
% -spec xaf_check_pool_cases(xafz_pool_res_map(), integer(), integer()) -> any().
xaf_check_pool_cases(ResMap, I, Total) ->
    case (I >= Total) of
        true -> nil;
        false ->
            Ent = al_map_get_or(ResMap, I, nil),
            case (Ent =:= nil orelse Ent =:= []) of
                true -> ("missing pool result for case idx=" ++ al_str(I));
                false -> case (not al_null(al_nth(1, Ent))) of
                    true -> al_nth(1, Ent);
                    false -> xaf_check_pool_cases(ResMap, al_wrap((I + 1)), Total)
                end
            end
    end.

%% Run curated, random, and JIT-batch fuzz suites sequentially (--jobs 1).
% !caps: (!fs !exec)
% -spec xaf_run_serial(xafz_cfg(), string(), boolean(), integer(), integer()) -> any().
xaf_run_serial(Cfg, Td, SelfTest, Count, JitN) ->
    {values, ECur, LeanC0, IrC0} = case al_truthy(SelfTest) of
        true -> xaf_run_curated_loop(Cfg, Td, xaf_curated_cases(), 0, 0);
        false -> {values, nil, 0, 0}
    end,
    case (not (ECur =:= nil orelse ECur =:= [])) of
        true -> {values, ECur, LeanC0, IrC0, 0, 0};
        false ->
            {values, ERnd, LeanC1, IrC1, SeedAfter} = xaf_run_fuzz_loop(Cfg, Td, 0, Count, al_map_get_or(Cfg, "seed", 1337), LeanC0, IrC0),
            case (not (ERnd =:= nil orelse ERnd =:= [])) of
                true -> {values, ERnd, LeanC1, IrC1, 0, 0};
                false ->
                    {values, EJb, T2N, JeN} = xaf_run_jit_batch(Cfg, Td, JitN, SeedAfter),
                    case (not (EJb =:= nil orelse EJb =:= [])) of
                        true -> {values, EJb, LeanC1, IrC1, 0, 0};
                        false -> {values, nil, LeanC1, IrC1, T2N, JeN}
                    end
            end
    end.

%% Run curated, random, and JIT-batch fuzz suites across a bounded !actors worker pool with deterministic failure reporting.
% !caps: (!actors !fs !exec !try)
% -spec xaf_run_parallel(xafz_cfg(), string(), boolean(), integer(), integer(), integer()) -> any().
xaf_run_parallel(Cfg, Td, SelfTest, Count, JitN, Jobs) ->
    WantLean = al_map_get_or(Cfg, "lean-oracle", nil),
    WantIr = al_map_get_or(Cfg, "ir-verify", nil),
    Seed0 = al_map_get_or(Cfg, "seed", 1337),
    {values, CurJobs, Idx1, LeanC0, IrC0} = case al_truthy(SelfTest) of
        true -> xaf_build_curated_jobs(xaf_curated_cases(), 0, WantLean, WantIr, 0, 0, nil);
        false -> {values, nil, 0, 0, 0}
    end,
    {values, RndJobs, Idx2, SeedAfter, LeanC1, IrC1} = xaf_build_fuzz_jobs(0, Count, Idx1, Seed0, WantLean, WantIr, LeanC0, IrC0, nil),
    CaseJobs = (CurJobs ++ RndJobs),
    AllJobs = case (JitN > 0) of
        true -> [[jit, Idx2, JitN, SeedAfter] | CaseJobs];
        false -> CaseJobs
    end,
    TotJobs = xaf_list_len(AllJobs),
    case (TotJobs =< 0) of
        true -> {values, nil, LeanC1, IrC1, 0, 0};
        false ->
            Nw = xaf_min2(Jobs, TotJobs),
            Pids = xaf_spawn_pool_workers(self(), Nw, Td, Cfg, nil),
            {values, Rem, Pend, Active} = xaf_dispatch_init(Pids, AllJobs, 0, #{}),
            ResMap = xaf_pool_loop(Rem, Pend, #{}, Active),
            CaseErr = xaf_check_pool_cases(ResMap, 0, Idx2),
            case (not (CaseErr =:= nil orelse CaseErr =:= [])) of
                true -> {values, CaseErr, LeanC1, IrC1, 0, 0};
                false -> case (JitN =< 0) of
                    true -> {values, nil, LeanC1, IrC1, 0, 0};
                    false -> Jres = al_map_get_or(ResMap, Idx2, nil),
                    case (Jres =:= nil orelse Jres =:= []) of
                        true -> {values, "missing pool result for jit-batch", LeanC1, IrC1, 0, 0};
                        false -> case (not al_null(al_nth(1, Jres))) of
                            true -> {values, al_nth(1, Jres), LeanC1, IrC1, 0, 0};
                            false -> {values, nil, LeanC1, IrC1, al_nth(2, Jres), al_nth(3, Jres)}
                        end
                    end
                end
            end
    end.

%% Print CLI usage, flags, and default sibling-binary paths for alien-fuzz.
% !caps: !io
% -spec xaf_print_help() -> integer().
xaf_print_help() ->
    print("Alien Pure Differential Fuzzer + IR Verifier + Batch JIT + Lean 4 Oracle"),
    print(""),
    print("Usage: alien-fuzz [options]"),
    print("  --seed <N>            PRNG seed (default: 1337)"),
    print("  --count <K>           Full ELF/opt/eval/IR fuzz count (default: 15 self-test, 25 default)"),
    print("  --jit-batch <N>       Fast batch JIT/GC64K/seccomp count (default: 40 self-test, 60 default; 0 disables)"),
    print("  --jobs <N>            Parallel worker actors 1..16 (default: 6)"),
    print("  --compiler <path>     Compiler binary (default: next to this executable: alien-compiler)"),
    print("  --eval <path>         Evaluator binary (default: next to this executable: alien-eval)"),
    print("  --opt <path>          Optimizer binary (default: next to this executable: alien-opt)"),
    print("  --ir-verifier <path>  Live IR CFG verifier binary (default: next to this executable: alien-ir-verify)"),
    print("  --ir-verify           Require live IR CFG verification on every full fuzz case"),
    print("  --no-ir-verify        Disable live IR CFG verification"),
    print("  --lean <path>         Lean extractor binary (default: next to this executable: alien-lean)"),
    print("  --lean-bin <path>     Lean 4 binary (auto-detects PATH or ~/.local/lean4/bin/lean)"),
    print("  --lean-oracle         Enable Lean 4 differential oracle"),
    print("  --self-test           Run deterministic curated + random + batch JIT fuzz suite"),
    print("  --help, -h            Show this help message"),
    0.

%% Default helper binaries are siblings of this executable (kernel view via /proc, symlinks
%% resolved), never CWD-relative: running a tool inside an untrusted checkout must not
%% execute that checkout's build/ binaries.  Explicit --flag <path> overrides still win.
%% Scan backward to find the last '/' separator in an absolute executable path.
% -spec xaf_last_slash(string(), integer()) -> integer().
xaf_last_slash(S, I) ->
    case (I < 0) of
        true -> -1;
        false -> case (al_at(S, I) =:= 47) of
            true -> I;
            false -> xaf_last_slash(S, al_wrap((I - 1)))
        end
    end.

%% Resolve the directory containing the running alien-fuzz binary via /proc/$PPID/exe.
% !caps: !exec
% -spec xaf_self_dir() -> any().
xaf_self_dir() ->
    Ex = sys_exec(["/bin/sh", "-c", "/bin/readlink -f \"/proc/$PPID/exe\" 2>/dev/null"], ""),
    Raw = al_nth(1, Ex),
    N0 = al_len(Raw),
    Out = case ((N0 > 0) andalso (al_at(Raw, al_wrap((N0 - 1))) =:= 10)) of
        true -> al_sub(Raw, 0, al_wrap((N0 - 1)));
        false -> Raw
    end,
    N = al_len(Out),
    case ((al_nth(0, Ex) =:= 0) andalso (N > 1) andalso (al_at(Out, 0) =:= 47)) of
        true ->
            I = xaf_last_slash(Out, al_wrap((N - 1))),
            case (I > 0) of
                true -> al_sub(Out, 0, I);
                false -> "/"
            end;
        false -> nil
    end.

%% Construct a sibling binary path under the resolved executable directory.
% -spec xaf_default_path(any(), string()) -> string().
xaf_default_path(Dir, Name) ->
    case (Dir =:= nil orelse Dir =:= []) of
        true -> "";
        false -> case (Dir =:= "/") of
            true -> ("/" ++ Name);
            false -> (Dir ++ "/" ++ Name)
        end
    end.

%% Populate an unset tool-path config key with its default sibling executable path.
% -spec xaf_fill_default(xafz_cfg(), string(), string(), any()) -> xafz_cfg().
xaf_fill_default(Cfg, Key, Name, Dir) ->
    case al_null(al_map_get_or(Cfg, Key, nil)) of
        true -> al_put(Cfg, Key, xaf_default_path(Dir, Name));
        false -> Cfg
    end.

%% Resolve sibling default paths for compiler, eval, opt, ir-verifier, and lean helper binaries.
% !caps: !exec
% -spec xaf_fill_defaults(xafz_cfg()) -> xafz_cfg().
xaf_fill_defaults(Cfg) ->
    Dir = xaf_self_dir(),
    C1 = xaf_fill_default(Cfg, "compiler", "alien-compiler", Dir),
    C2 = xaf_fill_default(C1, "eval", "alien-eval", Dir),
    C3 = xaf_fill_default(C2, "opt", "alien-opt", Dir),
    C4 = xaf_fill_default(C3, "ir-verifier", "alien-ir-verify", Dir),
    xaf_fill_default(C4, "lean", "alien-lean", Dir).

%% Build the initial configuration map with default seed, concurrency, and unset tool overrides.
% -spec xaf_default_cfg() -> xafz_cfg().
xaf_default_cfg() ->
    M = #{},
    M_1 = al_put(M, "seed", 1337),
    M_2 = al_put(M_1, "count", nil),
    M_3 = al_put(M_2, "jit-batch", nil),
    M_4 = al_put(M_3, "jobs", 6),
    M_5 = al_put(M_4, "compiler", nil),
    M_6 = al_put(M_5, "eval", nil),
    M_7 = al_put(M_6, "opt", nil),
    M_8 = al_put(M_7, "ir-verifier", nil),
    M_9 = al_put(M_8, "ir-verify-mode", auto),
    M_10 = al_put(M_9, "ir-verify", nil),
    M_11 = al_put(M_10, "lean", nil),
    M_12 = al_put(M_11, "lean-bin", nil),
    M_13 = al_put(M_12, "lean-oracle", nil),
    M_14 = al_put(M_13, "self-test", nil),
    M_15 = al_put(M_14, "help", nil),
    M_15.

%% Parse and validate alien-fuzz CLI flags into the configuration map.
% -spec xaf_parse_args_loop(xafz_str_list(), xafz_cfg()) -> xafz_ok_any().
xaf_parse_args_loop(Args, Cfg) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> [true | Cfg];
        false ->
            A = al_car(Args),
            Rem = al_cdr(Args),
            case ((A =:= "--help") orelse (A =:= "-h")) of
                true -> xaf_parse_args_loop(Rem, al_put(Cfg, "help", true));
                false -> case (A =:= "--seed") of
                    true -> case (Rem =:= nil orelse Rem =:= []) of
                        true -> [nil | "missing value for --seed"];
                        false ->
                            V = xaf_parse_uint(al_car(Rem)),
                            case ((V =:= nil orelse V =:= []) orelse (V > 4294967295)) of
                                true -> [nil | ("invalid integer for --seed (expected 0..4294967295): " ++ al_car(Rem))];
                                false -> xaf_parse_args_loop(al_cdr(Rem), al_put(Cfg, "seed", V))
                            end
                    end;
                    false -> case (A =:= "--count") of
                        true -> case (Rem =:= nil orelse Rem =:= []) of
                            true -> [nil | "missing value for --count"];
                            false ->
                                V_1 = xaf_parse_uint(al_car(Rem)),
                                case ((V_1 =:= nil orelse V_1 =:= []) orelse (V_1 > 1000000)) of
                                    true -> [nil | ("invalid integer for --count (expected 0..1000000): " ++ al_car(Rem))];
                                    false -> xaf_parse_args_loop(al_cdr(Rem), al_put(Cfg, "count", V_1))
                                end
                        end;
                        false -> case (A =:= "--jit-batch") of
                            true -> case (Rem =:= nil orelse Rem =:= []) of
                                true -> [nil | "missing value for --jit-batch"];
                                false ->
                                    V_2 = xaf_parse_uint(al_car(Rem)),
                                    case ((V_2 =:= nil orelse V_2 =:= []) orelse (V_2 > 1000000)) of
                                        true -> [nil | ("invalid integer for --jit-batch (expected 0..1000000): " ++ al_car(Rem))];
                                        false -> xaf_parse_args_loop(al_cdr(Rem), al_put(Cfg, "jit-batch", V_2))
                                    end
                            end;
                            false -> case (A =:= "--jobs") of
                                true -> case (Rem =:= nil orelse Rem =:= []) of
                                    true -> [nil | "missing value for --jobs"];
                                    false ->
                                        V_3 = xaf_parse_uint(al_car(Rem)),
                                        case ((V_3 =:= nil orelse V_3 =:= []) orelse (V_3 < 1) orelse (V_3 > 16)) of
                                            true -> [nil | ("invalid value for --jobs (expected 1..16): " ++ al_car(Rem))];
                                            false -> xaf_parse_args_loop(al_cdr(Rem), al_put(Cfg, "jobs", V_3))
                                        end
                                end;
                                false -> case (A =:= "--compiler") of
                                    true -> case (Rem =:= nil orelse Rem =:= []) of
                                        true -> [nil | "missing value for --compiler"];
                                        false -> xaf_parse_args_loop(al_cdr(Rem), al_put(Cfg, "compiler", al_car(Rem)))
                                    end;
                                    false -> case (A =:= "--eval") of
                                        true -> case (Rem =:= nil orelse Rem =:= []) of
                                            true -> [nil | "missing value for --eval"];
                                            false -> xaf_parse_args_loop(al_cdr(Rem), al_put(Cfg, "eval", al_car(Rem)))
                                        end;
                                        false -> case (A =:= "--opt") of
                                            true -> case (Rem =:= nil orelse Rem =:= []) of
                                                true -> [nil | "missing value for --opt"];
                                                false -> xaf_parse_args_loop(al_cdr(Rem), al_put(Cfg, "opt", al_car(Rem)))
                                            end;
                                            false -> case (A =:= "--ir-verifier") of
                                                true -> case (Rem =:= nil orelse Rem =:= []) of
                                                    true -> [nil | "missing value for --ir-verifier"];
                                                    false -> xaf_parse_args_loop(al_cdr(Rem), al_put(Cfg, "ir-verifier", al_car(Rem)))
                                                end;
                                                false -> case (A =:= "--ir-verify") of
                                                    true -> xaf_parse_args_loop(Rem, al_put(Cfg, "ir-verify-mode", on));
                                                    false -> case (A =:= "--no-ir-verify") of
                                                        true -> xaf_parse_args_loop(Rem, al_put(Cfg, "ir-verify-mode", off));
                                                        false -> case (A =:= "--lean") of
                                                            true -> case (Rem =:= nil orelse Rem =:= []) of
                                                                true -> [nil | "missing value for --lean"];
                                                                false -> xaf_parse_args_loop(al_cdr(Rem), al_put(Cfg, "lean", al_car(Rem)))
                                                            end;
                                                            false -> case (A =:= "--lean-bin") of
                                                                true -> case (Rem =:= nil orelse Rem =:= []) of
                                                                    true -> [nil | "missing value for --lean-bin"];
                                                                    false -> xaf_parse_args_loop(al_cdr(Rem), al_put(Cfg, "lean-bin", al_car(Rem)))
                                                                end;
                                                                false -> case (A =:= "--lean-oracle") of
                                                                    true -> xaf_parse_args_loop(Rem, al_put(Cfg, "lean-oracle", true));
                                                                    false -> case (A =:= "--self-test") of
                                                                        true -> xaf_parse_args_loop(Rem, al_put(Cfg, "self-test", true));
                                                                        false -> [nil | ("unknown argument: " ++ A)]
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
                            end
                        end
                    end
                end
            end
    end.

%% Strip trailing LF/CR bytes up to end using the shared right-scan helper.
% -spec xaf_rstrip_nl_loop(string(), integer()) -> string().
xaf_rstrip_nl_loop(S, End) ->
    Hi = xaf_scan_right_while(S, End, 0, fun xaf_is_nl/1),
    case (Hi =< 0) of
        true -> "";
        false -> al_sub(S, 0, Hi)
    end.

%% Strip trailing newline bytes from a string.
% -spec xaf_rstrip_nl(string()) -> string().
xaf_rstrip_nl(S) ->
    xaf_rstrip_nl_loop(S, al_len(S)).

%% Create a private (umask 077) temporary workspace directory for per-run fuzz artifacts.
% !caps: !exec
% -spec xaf_mktemp_dir() -> xafz_ok_str().
xaf_mktemp_dir() ->
    Ex = sys_exec(
        ["/bin/sh", "-c", "PATH=/usr/bin:/bin; umask 077; mktemp -d \"${TMPDIR:-/tmp}/xa_fuzz.XXXXXXXX\""],
        ""
    ),
    Rc = al_nth(0, Ex),
    Td = xaf_rstrip_nl(al_nth(1, Ex)),
    case ((Rc =:= 0) andalso (al_len(Td) > 0) andalso (al_at(Td, 0) =:= 47)) of
        true -> [true | Td];
        false -> [nil | "failed to create private temporary directory"]
    end.

%% Remove the temporary fuzz workspace, print the timed PASS/SKIP/FAIL summary, and return the exit status.
% !caps: (!io !exec)
% -spec xaf_cleanup_and_exit(any(), any(), any(), string()) -> integer().
xaf_cleanup_and_exit(Td, T0, OkP, Msg) ->
    _Rm = case ((not (Td =:= nil orelse Td =:= [])) andalso (al_len(Td) > 0) andalso (al_at(Td, 0) =:= 47)) of
        true -> sys_exec(["/bin/rm", "-rf", "--", Td], "");
        false -> nil
    end,
    Ms = xaf_ms_since(T0),
    case al_truthy(OkP) of
        true ->
            case (OkP =:= "skip") of
                true -> print(("FUZZ PASSED WITH SKIPPED CHECKS (lean not found; Lean oracle NOT verified) (" ++ al_str(Ms) ++ " ms): " ++ Msg));
                false -> print(("FUZZ PASS (" ++ al_str(Ms) ++ " ms): " ++ Msg))
            end,
            0;
        false ->
            print(("FUZZ FAIL (" ++ al_str(Ms) ++ " ms): " ++ Msg)),
            1
    end.

%% Standalone alien-fuzz entrypoint: parse flags, preflight tools, run serial/parallel fuzz suites, and report results.
% !caps: (!io !fs !exec !actors !try)
% -spec xa_cli_main() -> integer().
xa_cli_main() ->
    T0 = sys_time_ns(),
    Pres = xaf_parse_args_loop(al_cdr(sys_argv()), xaf_default_cfg()),
    case al_null(al_car(Pres)) of
        true ->
            print(("alien-fuzz: error: " ++ al_cdr(Pres))),
            2;
        false ->
            Cfg0 = xaf_fill_defaults(al_cdr(Pres)),
            case al_truthy(maps:get("help", Cfg0, nil)) of
                true -> xaf_print_help();
                false ->
                    SelfTest = maps:get("self-test", Cfg0, nil),
                    RawCnt = maps:get("count", Cfg0, nil),
                    Count = case (RawCnt =:= nil orelse RawCnt =:= []) of
                        true ->
                            case al_truthy(SelfTest) of
                                true -> 15;
                                false -> 25
                            end;
                        false -> RawCnt
                    end,
                    RawJb = maps:get("jit-batch", Cfg0, nil),
                    JitN = case (RawJb =:= nil orelse RawJb =:= []) of
                        true ->
                            case al_truthy(SelfTest) of
                                true -> 40;
                                false -> 60
                            end;
                        false -> RawJb
                    end,
                    LeanBin = xaf_resolve_lean(maps:get("lean-bin", Cfg0, nil)),
                    LeanSkip = case (LeanBin =:= nil orelse LeanBin =:= []) of
                        true ->
                            case maps:get("lean-oracle", Cfg0, nil) of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    SelfTest
                            end;
                        false -> nil
                    end,
                    _Lsk = case al_truthy(LeanSkip) of
                        true -> print("[SKIP] Lean 4 differential oracle: lean not found");
                        false -> nil
                    end,
                    WantLean = case (not (LeanBin =:= nil orelse LeanBin =:= [])) of
                        true ->
                            case maps:get("lean-oracle", Cfg0, nil) of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    SelfTest
                            end;
                        false -> nil
                    end,
                    IrVer = maps:get("ir-verifier", Cfg0, nil),
                    IrMode0 = maps:get("ir-verify-mode", Cfg0, nil),
                    IrMode = case (al_truthy(SelfTest) andalso (IrMode0 =:= auto)) of
                        true -> on;
                        false -> IrMode0
                    end,
                    IrAvail = xaf_executable_p(IrVer),
                    WantIr = case (IrMode =:= on) of
                        true -> true;
                        false -> case (IrMode =:= off) of
                            true -> nil;
                            false -> IrAvail
                        end
                    end,
                    Cfg1 = al_put(Cfg0, "lean-bin", LeanBin),
                    Cfg2 = al_put(Cfg1, "lean-oracle", WantLean),
                    Cfg = al_put(Cfg2, "ir-verify", WantIr),
                    Comp = maps:get("compiler", Cfg, nil),
                    OptBin = maps:get("opt", Cfg, nil),
                    EvalBin = maps:get("eval", Cfg, nil),
                    Jobs = maps:get("jobs", Cfg, nil),
                    case (not al_truthy(xaf_file_exists_p(Comp))) of
                        true -> print(("alien-fuzz: compiler not found: " ++ Comp)),
                        1;
                        false -> case (not al_truthy(xaf_file_exists_p(OptBin))) of
                            true -> print(("alien-fuzz: optimizer not found: " ++ OptBin)),
                            1;
                            false -> case (not al_truthy(xaf_file_exists_p(EvalBin))) of
                                true -> print(("alien-fuzz: evaluator not found: " ++ EvalBin)),
                                1;
                                false -> case ((IrMode =:= on) andalso (not al_truthy(IrAvail))) of
                                    true -> print(("alien-fuzz: --ir-verify enabled but verifier not executable: " ++ IrVer)),
                                    1;
                                    false -> TdRes = xaf_mktemp_dir(),
                                    case al_null(al_car(TdRes)) of
                                        true ->
                                            print(("alien-fuzz: " ++ al_cdr(TdRes))),
                                            1;
                                        false ->
                                            Td = al_cdr(TdRes),
                                            {values, RunErr, LeanC1, IrC1, T2N, JeN} = case (Jobs =< 1) of
                                                true -> xaf_run_serial(Cfg, Td, SelfTest, Count, JitN);
                                                false -> xaf_run_parallel(Cfg, Td, SelfTest, Count, JitN, Jobs)
                                            end,
                                            case (not (RunErr =:= nil orelse RunErr =:= [])) of
                                                true -> xaf_cleanup_and_exit(Td, T0, nil, RunErr);
                                                false ->
                                                    CurN = case al_truthy(SelfTest) of
                                                        true -> xaf_list_len(xaf_curated_cases());
                                                        false -> 0
                                                    end,
                                                    Tot = al_wrap((al_wrap((CurN + Count)) + JitN)),
                                                    xaf_cleanup_and_exit(
                                                        Td,
                                                        T0,
                                                        case al_truthy(LeanSkip) of
                                                            true -> "skip";
                                                            false -> true
                                                        end,
                                                        ("cases=" ++ al_str(Tot) ++ " curated=" ++ al_str(CurN) ++ " random=" ++ al_str(Count) ++ " seed=" ++ al_str(maps:get("seed", Cfg, nil)) ++ " lean_oracles=" ++ al_str(LeanC1) ++ case al_truthy(LeanSkip) of
                                                            true -> "(SKIPPED: lean not found)";
                                                            false -> ""
                                                        end ++ " ir_verified=" ++ al_str(IrC1) ++ " jit_batch=" ++ al_str(JitN) ++ " tier2_seccomp=" ++ al_str(T2N) ++ " jit_eval=" ++ al_str(JeN) ++ " mismatches=0 crashes=0")
                                                    )
                                            end
                                    end
                                end
                            end
                        end
                    end
            end
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_div(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    Q = A div B,
    case (A rem B =/= 0) andalso ((A < 0) =/= (B < 0)) of
        true -> Q - 1;
        false -> Q
    end;
al_div(A, B) when is_float(A), is_float(B) ->
    A / B.

al_mod(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    M = A rem B,
    case (M =/= 0) andalso ((M < 0) =/= (B < 0)) of
        true -> M + B;
        false -> M
    end.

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

al_map_get_or(M, K, D) when is_map(M) ->
    case maps:find(K, M) of
        {ok, V} -> V;
        error -> D
    end;
al_map_get_or(_, _, _) -> erlang:error(badarg).

al_vec_get_or({al_vec, L}, I, D) when is_integer(I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    case K >= 0 andalso K < Len of
        true -> lists:nth(K + 1, L);
        false -> D
    end;
al_vec_get_or(_, _, _) -> erlang:error(badarg).

al_list_head_or(nil, D) -> D;
al_list_head_or([], D) -> D;
al_list_head_or([H | _], _) -> H;
al_list_head_or(_, _) -> erlang:error(badarg).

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

al_sub({al_vec, L}, I, J) -> {al_vec, lists:sublist(L, I + 1, J - I)};
al_sub(L, I, J) when is_list(L) -> lists:sublist(L, I + 1, J - I).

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

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

