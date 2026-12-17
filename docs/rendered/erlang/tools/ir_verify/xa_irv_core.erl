% [Alien pure view (erlang) | 186 fns, 0 structs | 13 effectful]
% effects: sys-exec=4
-module(alien_mod).
-export([xav_fail3/1, xav_write_stdout/1, xav_write_stderr/1, xav_err/1, xav_rev_append/2, xav_append_fast/2, xav_list_all_p/2, xav_list_any_p/2, xav_list_fold/3, xav_list_len_loop/2, xav_list_len/1, xav_ms_since/1, xav_is_ws/1, xav_trim_left/3, xav_trim_right/3, xav_trim/1, xav_rstrip_nl_loop/2, xav_rstrip_nl/1, xav_trunc/2, xav_str_starts_with_p/2, xav_str_ends_with_p/2, xav_str_contains_p/2, xav_all_digits_p/3, xav_is_hex_char_p/1, xav_all_hex_loop/3, xav_all_hex_p/1, xav_hex_val/1, xav_parse_hex_loop/4, xav_parse_hex/1, xav_path_join/2, xav_file_exists_p/1, xav_executable_p/1, xav_resolve_tool/1, xav_mktemp_dir/0, xav_rm_rf/1, xav_run_cmd/2, xav_split_lines_loop/4, xav_split_lines/1, xav_map_union/2, xav_set_eq_p/2, xav_rs_get/2, xav_rs_put/3, xav_rs_del/2, xav_rslots_merge_val/2, xav_rslots_merge_left/3, xav_rslots_merge_right/4, xav_rslots_eq_p/2, xav_rslots_merge/2, xav_rs_word_bad_p/5, xav_rs_word_drop_fx/3, xav_nfx_p/2, xav_nfx_set/2, xav_nfx_clr/2, xav_nfx_put/3, xav_reg_name/1, xav_lbl_key/1, xav_valid_cc_p/1, xav_trap_label_p/1, xav_rt_variadic_name_p/1, xav_build_set_loop/2, xav_build_mask_map_loop/3, xav_rt_i64_unbox_p/1, xav_rt_strict_noalloc_set/0, xav_amir_nhr_hdr_meta/1, xav_rt_rax_only_set/0, xav_rt_cca_preserve_set/0, xav_rt_xmm_preserve_set/0, xav_rt_xmm_partial_map/0, xav_make_rt_tables/0, xav_rt_tbl/3, xav_rt_in_nhr_p/2, xav_rt_in_raw_mv_p/2, xav_rt_in_ipra_p/2, xav_bit/1, xav_norm_callee_fn/1, xav_mv_user_call_p/1, xav_call_clobber_masks/3, xav_reg_ok_p/1, xav_i32_ok_p/1, xav_i64_ok_p/1, xav_check_fpx_inst/5, xav_lbl_operand_ok_p/1, xav_check_inst_bounds/5, xav_is_tg_sublabel_p/1, xav_is_term_inst_p/1, xav_index_fn_loop/11, xav_index_fn/1, xav_jtbl_label_at/4, xav_collect_jtbl_succs_loop/5, xav_jtbl_succs/3, xav_block_succs/7, xav_x64_lower_edges/0, xav_x64_lower_edge_non_edges/0, xav_x64_lower_edge_data_syms/0, xav_x64_lower_edges_err/1, xav_x64_lower_edge_names/2, xav_a64_gc_om_tc_store/6, xav_a64_gc_mir_fix_mod/4, xav_a64_gc_cmp_fxm/3, xav_a64_gc_csel_om/6, xav_a64_csp_mark_tag0_lanes/3, xav_a64_csp_step_csel/4, xav_a64_csp_tmap_entry/2, xav_a64_csp_tmap_join/2, xav_a64_csp_clob_flags_p/1, xav_a64_csp_step_tmap/6, xav_a64_csp_refine_reg_one/3, xav_a64_csp_refine_vid/3, xav_a64_csp_refine_tmap_zero/3]).
-export_type([xai_str_list/0, xai_int_list/0, xai_str_set/0, xai_int_set/0, xai_str_int_map/0, xai_blk_meta_map/0, xai_int_int_map/0, xai_int_list_map/0, xai_jtbl_map/0, xai_fp_map/0, xai_str_str_map/0, xai_str_pair/0, xai_str_pair_list/0, xai_int_pair/0, xai_int_pair_list/0, xai_rslots_map/0, xai_rslots_ov/0, xai_blk_vec/0, xai_inst_map/0, xai_inst_vec/0, xai_amir_st/0, xai_state_map/0, xai_cfg_map/0, xai_sym_cache/0, xai_p1_state/0, xai_p1_state_map/0, xai_rpo_frame/0, xai_edge/0, xai_edge_list/0, xai_pred/1, xai_neg_checker/0, xai_neg_case_list/0]).

%% Homogeneous container & callback type aliases shared across IR, AIR, and MIR verification.
-type xai_str_list() :: list(string()).

-type xai_int_list() :: list(integer()).

-type xai_str_set() :: #{string() => boolean()}.

-type xai_int_set() :: #{integer() => boolean()}.

-type xai_str_int_map() :: #{string() => integer()}.

-type xai_blk_meta_map() :: #{string() => {boolean(), boolean()}}.

-type xai_int_int_map() :: #{integer() => integer()}.

-type xai_int_list_map() :: #{integer() => xai_int_list()}.

-type xai_jtbl_map() :: #{string() => xai_int_list()}.

-type xai_fp_map() :: #{integer() => any()}.

-type xai_str_str_map() :: #{string() => string()}.

-type xai_str_pair() :: {string(), string()}.

-type xai_str_pair_list() :: list(xai_str_pair()).

-type xai_int_pair() :: {integer(), integer()}.

-type xai_int_pair_list() :: list(xai_int_pair()).

-type xai_rslots_map() :: any().

-type xai_rslots_ov() :: #{integer() => any()}.

-type xai_blk_vec() :: list(xai_int_pair()).

-type xai_inst_map() :: #{integer() => list()}.

-type xai_inst_vec() :: list(any()).

-type xai_amir_st() :: list(any()).

-type xai_state_map() :: #{integer() => xai_amir_st()}.

-type xai_cfg_map() :: #{string() => any()}.

-type xai_sym_cache() :: #{string() => atom()}.

-type xai_p1_state() :: list(xai_str_set()).

-type xai_p1_state_map() :: #{integer() => xai_p1_state()}.

-type xai_rpo_frame() :: {integer(), xai_int_list()}.

-type xai_edge() :: {integer(), xai_amir_st()}.

-type xai_edge_list() :: list(xai_edge()).

-type xai_pred(A) :: fun((A) -> boolean()).

-type xai_neg_checker() :: fun((any()) -> {boolean(), string()}).

-type xai_neg_case_list() :: list({string(), any()}).

%% Inline operand extractors for short IR instruction lists (avoid out-of-line rt_b_nth calls on hot paths).
% @macro
xav_i1(X) ->
    [car, [cdr, X]].

%% Extract 3rd element (index 2) of a proper instruction list via inline car/cdr loads.
% @macro
xav_i2(X) ->
    [car, [cdr, [cdr, X]]].

%% Extract 4th element (index 3) of a proper instruction list via inline car/cdr loads.
% @macro
xav_i3(X) ->
    [car, [cdr, [cdr, [cdr, X]]]].

%% Extract 5th element (index 4) of a proper instruction list via inline car/cdr loads.
% @macro
xav_i4(X) ->
    [car, [cdr, [cdr, [cdr, [cdr, X]]]]].

%% Extract 6th element (index 5) of a proper instruction list via inline car/cdr loads.
% @macro
xav_i5(X) ->
    [car, [cdr, [cdr, [cdr, [cdr, [cdr, X]]]]]].

%% Inline single-bit register mask (1 << r) for hot MIR dataflow loops.
% @macro
xav_bitm(R) ->
    [fxshl, 1, R].

%% Inline bit-test predicate on an abstract-state flags word.
% @macro
xav_flag_pm(Flags, Bit) ->
    ['not', ['fx=', [fxand, Flags, Bit], 0]].

%% Hygienic multi-value error-chain binder.
%% Each step is:
%%   ((ok-var ... err-var) expr [custom-err-expr])
%%   (let ((var expr) ...))
%%   (guard pred-expr err-expr)
% @macro
xav_bind_ok(FailFn, Steps, Body) ->
    case (Steps =:= nil orelse Steps =:= []) of
        true ->
            case (Body =:= nil orelse Body =:= []) of
                true -> nil;
                false ->
                    case al_null(al_cdr(Body)) of
                        true -> al_car(Body);
                        false -> ([progn] ++ Body)
                    end
            end;
        false ->
            St = al_car(Steps),
            case (al_car(St) =:= 'let') of
                true -> ['let*', al_car(al_cdr(St)), (['xav-bind-ok'] ++ [FailFn] ++ [al_cdr(Steps)] ++ Body)];
                false ->
                    case (al_car(St) =:= guard) of
                        true -> ['if', ['not', al_car(al_cdr(St))], [FailFn, al_nth(2, St)], (['xav-bind-ok'] ++ [FailFn] ++ [al_cdr(Steps)] ++ Body)];
                        false ->
                            Vars = al_car(St),
                            Expr = al_car(al_cdr(St)),
                            Okv = al_car(Vars),
                            ErrExpr = case al_pairp(al_cdr(al_cdr(St))) of
                                true -> al_nth(2, St);
                                false -> al_car(lists:reverse(Vars))
                            end,
                            [bind, Vars, Expr, ['if', [null, Okv], [FailFn, ErrExpr], (['xav-bind-ok'] ++ [FailFn] ++ [al_cdr(Steps)] ++ Body)]]
                    end
            end
    end.

%% Prepend multiple (list ...) instruction specs onto acc in order.
% @macro
xav_push_insts(Acc, Specs) ->
    case (Specs =:= nil orelse Specs =:= []) of
        true -> Acc;
        false -> [cons, ([list] ++ al_car(Specs)), (['xav-push-insts'] ++ [Acc] ++ al_cdr(Specs))]
    end.

%% Negative fault-injection test builders (unframed / framed with canonical prologue & epilogue).
% @macro
xav_neg_case(Name, Noalloc, Insts) ->
    [cons, Name, [list, [list, [quote, 'xa-ir-dump'], Noalloc, nil, ([list] ++ Insts)]]].

%% Build a negative IR fault-injection test wrapped in canonical framed prologue/epilogue.
% @macro
xav_neg_framed(Name, Noalloc, FnName, Nslots, Body) ->
    (['xav-neg-case'] ++ [Name] ++ [Noalloc] ++ [[list, 0, FnName]] ++ [[list, 18, 5]] ++ [[list, 1, 5, 4]] ++ [[list, 20, Nslots]] ++ [[list, 18, 3]] ++ [[list, 18, 14]] ++ [[list, 18, 15]] ++ Body ++ [[list, 2, 15, 5, -32]] ++ [[list, 2, 14, 5, -24]] ++ [[list, 2, 3, 5, -16]] ++ [[list, 1, 4, 5]] ++ [[list, 19, 5]] ++ [[list, 21]]).

%% Return a 3-value failure tuple for xav-bind-ok error-chaining.
% -spec xav_fail3(string()) -> {boolean(), any(), string()}.
xav_fail3(Msg) ->
    {values, nil, nil, Msg}.

%% Write text to stdout without duplicating a trailing newline.
% !caps: !io
% -spec xav_write_stdout(string()) -> any().
xav_write_stdout(S) ->
    N = al_len(S),
    case (N =:= 0) of
        true -> nil;
        false -> case (al_at(S, al_wrap((N - 1))) =:= 10) of
            true -> print(al_sub(S, 0, al_wrap((N - 1))));
            false -> print(S)
        end
    end.

%% Write text to stderr (falling back to stdout when /dev/stderr is absent).
% !caps: (!io !fs-ro)
% -spec xav_write_stderr(string()) -> any().
xav_write_stderr(S) ->
    N = al_len(S),
    case (N =:= 0) of
        true -> nil;
        false -> case (not al_null(sys_stat("/dev/stderr"))) of
            true -> case (al_at(S, -1) =:= 10) of
                true -> print_err(al_sub(S, 0, al_wrap((N - 1))));
                false -> print_err(S)
            end;
            false -> xav_write_stdout(S)
        end
    end.

%% Print a formatted CLI error to stderr and return failure exit code 1.
% !caps: (!io !fs-ro)
% -spec xav_err(string()) -> integer().
xav_err(Msg) ->
    xav_write_stderr(("alien-ir-verify: error: " ++ Msg ++ "\n")),
    1.

%% Tail-recursively prepend reversed list elements onto a tail without stack growth.
% -spec xav_rev_append(list(A), list(A)) -> list(A).
xav_rev_append(Rxs, Tail) ->
    case (Rxs =:= nil orelse Rxs =:= []) of
        true -> Tail;
        false -> xav_rev_append(al_cdr(Rxs), al_cons(al_car(Rxs), Tail))
    end.

%% Concatenate two lists in O(n) via tail-recursive reverse-append for large IR streams.
% -spec xav_append_fast(list(A), list(A)) -> list(A).
xav_append_fast(Xs, Ys) ->
    xav_rev_append(lists:reverse(Xs), Ys).

%% Return true if every element of a list satisfies an effect-polymorphic predicate.
% !caps: !e
% -spec xav_list_all_p(fun((A) -> boolean()), list(A)) -> boolean().
xav_list_all_p(Pred, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case al_truthy(Pred(al_car(Xs))) of
            true -> xav_list_all_p(Pred, al_cdr(Xs));
            false -> nil
        end
    end.

%% Return true if any element of a list satisfies an effect-polymorphic predicate.
% !caps: !e
% -spec xav_list_any_p(fun((A) -> boolean()), list(A)) -> boolean().
xav_list_any_p(Pred, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case al_truthy(Pred(al_car(Xs))) of
            true -> true;
            false -> xav_list_any_p(Pred, al_cdr(Xs))
        end
    end.

%% Left-fold a list using an effect-polymorphic accumulator step function.
% !caps: !e
% -spec xav_list_fold(fun((B, A) -> B), B, list(A)) -> B.
xav_list_fold(F, Acc, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xav_list_fold(F, F(Acc, al_car(Xs)), al_cdr(Xs))
    end.

%% Tail-recursive proper-list length counter returning -1 on improper/dotted lists (4x unrolled).
% -spec xav_list_len_loop(any(), integer()) -> integer().
xav_list_len_loop(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> case (not (is_list(Xs) andalso Xs =/= [])) of
            true -> -1;
            false -> T1 = al_cdr(Xs),
            case (T1 =:= nil orelse T1 =:= []) of
                true -> al_wrap((Acc + 1));
                false -> case (not (is_list(T1) andalso T1 =/= [])) of
                    true -> -1;
                    false -> T2 = al_cdr(T1),
                    case (T2 =:= nil orelse T2 =:= []) of
                        true -> al_wrap((Acc + 2));
                        false -> case (not (is_list(T2) andalso T2 =/= [])) of
                            true -> -1;
                            false -> T3 = al_cdr(T2),
                            case (T3 =:= nil orelse T3 =:= []) of
                                true -> al_wrap((Acc + 3));
                                false -> case (not (is_list(T3) andalso T3 =/= [])) of
                                    true -> -1;
                                    false -> xav_list_len_loop(al_cdr(T3), al_wrap((Acc + 4)))
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Return proper list length or -1 for dotted lists during strict instruction arity checks.
%% Unrolls lengths 0..6 inline to avoid recursive calls on 1..6-element IR instructions.
% -spec xav_list_len(any()) -> integer().
xav_list_len(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> 0;
        false -> case (not (is_list(Xs) andalso Xs =/= [])) of
            true -> -1;
            false -> T1 = al_cdr(Xs),
            case (T1 =:= nil orelse T1 =:= []) of
                true -> 1;
                false -> case (not (is_list(T1) andalso T1 =/= [])) of
                    true -> -1;
                    false -> T2 = al_cdr(T1),
                    case (T2 =:= nil orelse T2 =:= []) of
                        true -> 2;
                        false -> case (not (is_list(T2) andalso T2 =/= [])) of
                            true -> -1;
                            false -> T3 = al_cdr(T2),
                            case (T3 =:= nil orelse T3 =:= []) of
                                true -> 3;
                                false -> case (not (is_list(T3) andalso T3 =/= [])) of
                                    true -> -1;
                                    false -> T4 = al_cdr(T3),
                                    case (T4 =:= nil orelse T4 =:= []) of
                                        true -> 4;
                                        false -> case (not (is_list(T4) andalso T4 =/= [])) of
                                            true -> -1;
                                            false -> T5 = al_cdr(T4),
                                            case (T5 =:= nil orelse T5 =:= []) of
                                                true -> 5;
                                                false -> case (not (is_list(T5) andalso T5 =/= [])) of
                                                    true -> -1;
                                                    false -> T6 = al_cdr(T5),
                                                    case (T6 =:= nil orelse T6 =:= []) of
                                                        true -> 6;
                                                        false -> case (not (is_list(T6) andalso T6 =/= [])) of
                                                            true -> -1;
                                                            false -> xav_list_len_loop(T6, 6)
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

%% Compute clamped non-negative elapsed milliseconds since a sys-time-ns timestamp.
% !caps: !io
% -spec xav_ms_since(any()) -> integer().
xav_ms_since(T0) ->
    Dt = (sys_time_ns() - T0),
    case (Dt < 0) of
        true -> 0;
        false -> al_div(Dt, 1000000)
    end.

%% Return true if a byte is ASCII space, tab, LF, or CR.
% -spec xav_is_ws(integer()) -> boolean().
xav_is_ws(Cc) ->
    ((Cc =:= 32) orelse (Cc =:= 9) orelse (Cc =:= 10) orelse (Cc =:= 13)).

%% Scan forward past leading ASCII whitespace and return the first non-whitespace index.
% -spec xav_trim_left(string(), integer(), integer()) -> integer().
xav_trim_left(S, I, N) ->
    case (I >= N) of
        true -> N;
        false -> case al_truthy(xav_is_ws(al_at(S, I))) of
            true -> xav_trim_left(S, al_wrap((I + 1)), N);
            false -> I
        end
    end.

%% Scan backward past trailing ASCII whitespace and return the trimmed end index.
% -spec xav_trim_right(string(), integer(), integer()) -> integer().
xav_trim_right(S, End, Lo) ->
    case (End =< Lo) of
        true -> Lo;
        false -> case al_truthy(xav_is_ws(al_at(S, al_wrap((End - 1))))) of
            true -> xav_trim_right(S, al_wrap((End - 1)), Lo);
            false -> End
        end
    end.

%% Strip leading and trailing ASCII whitespace from a string.
% -spec xav_trim(string()) -> string().
xav_trim(S) ->
    N = al_len(S),
    Lo = xav_trim_left(S, 0, N),
    Hi = xav_trim_right(S, N, Lo),
    case (Lo >= Hi) of
        true -> "";
        false -> al_sub(S, Lo, Hi)
    end.

%% Tail-recursively trim trailing CR/LF bytes from command output.
% -spec xav_rstrip_nl_loop(string(), integer()) -> string().
xav_rstrip_nl_loop(S, End) ->
    case (End =< 0) of
        true -> "";
        false ->
            Cc = al_at(S, al_wrap((End - 1))),
            case ((Cc =:= 10) orelse (Cc =:= 13)) of
                true -> xav_rstrip_nl_loop(S, al_wrap((End - 1)));
                false -> al_sub(S, 0, End)
            end
    end.

%% Strip trailing CR/LF characters from a string.
% -spec xav_rstrip_nl(string()) -> string().
xav_rstrip_nl(S) ->
    xav_rstrip_nl_loop(S, al_len(S)).

%% Cap diagnostic stdout/stderr snippets to a maximum byte length.
% -spec xav_trunc(string(), integer()) -> string().
xav_trunc(S, Maxn) ->
    case (al_len(S) =< Maxn) of
        true -> S;
        false -> al_sub(S, 0, Maxn)
    end.

%% Match a literal prefix without an interpreted per-byte loop.
% -spec xav_str_starts_with_p(string(), string()) -> boolean().
xav_str_starts_with_p(S, Pfx) ->
    string_eq_at(S, 0, Pfx).

%% Match a literal suffix, rejecting shorter strings before computing the offset.
% -spec xav_str_ends_with_p(string(), string()) -> boolean().
xav_str_ends_with_p(S, Sfx) ->
    Start = al_wrap((al_len(S) - al_len(Sfx))),
    case (Start >= 0) of true -> string_eq_at(S, Start, Sfx); false -> nil end.

%% Return true if haystack contains the literal substring.
% -spec xav_str_contains_p(string(), string()) -> boolean().
xav_str_contains_p(Hay, Needle) ->
    (string_find(Hay, Needle, 0) >= 0).

%% Verify that every byte in a string slice is an ASCII decimal digit (0-9).
% -spec xav_all_digits_p(string(), integer(), integer()) -> boolean().
xav_all_digits_p(S, I, End) ->
    case (I >= End) of
        true -> true;
        false ->
            Cc = al_at(S, I),
            case ((Cc >= 48) andalso (Cc =< 57)) of
                true -> xav_all_digits_p(S, al_wrap((I + 1)), End);
                false -> nil
            end
    end.

%% Return true if a byte is an ASCII hexadecimal digit.
% -spec xav_is_hex_char_p(integer()) -> boolean().
xav_is_hex_char_p(Cc) ->
    (((Cc >= 48) andalso (Cc =< 57)) orelse
        ((Cc >= 97) andalso (Cc =< 102)) orelse
        ((Cc >= 65) andalso (Cc =< 70))).

%% Tail-recursive hex-character check over a string range.
% -spec xav_all_hex_loop(string(), integer(), integer()) -> boolean().
xav_all_hex_loop(S, I, End) ->
    case (I >= End) of
        true -> true;
        false -> case al_truthy(xav_is_hex_char_p(al_at(S, I))) of
            true -> xav_all_hex_loop(S, al_wrap((I + 1)), End);
            false -> nil
        end
    end.

%% Return true if a non-empty string consists solely of hexadecimal digits.
% -spec xav_all_hex_p(string()) -> boolean().
xav_all_hex_p(S) ->
    N = al_len(S),
    case (N =:= 0) of
        true -> nil;
        false -> xav_all_hex_loop(S, 0, N)
    end.

%% Decode a single ASCII hex digit byte to 0..15, or -1 if invalid.
% -spec xav_hex_val(integer()) -> integer().
xav_hex_val(Cc) ->
    case ((Cc >= 48) andalso (Cc =< 57)) of
        true -> al_wrap((Cc - 48));
        false -> case ((Cc >= 97) andalso (Cc =< 102)) of
            true -> al_wrap((Cc - 87));
            false -> case ((Cc >= 65) andalso (Cc =< 70)) of
                true -> al_wrap((Cc - 55));
                false -> -1
            end
        end
    end.

%% Accumulate an unsigned hexadecimal integer from ASCII bytes, returning nil on invalid bytes.
% -spec xav_parse_hex_loop(string(), integer(), integer(), any()) -> any().
xav_parse_hex_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            D = xav_hex_val(al_at(S, I)),
            case (D < 0) of
                true -> nil;
                false -> xav_parse_hex_loop(S, al_wrap((I + 1)), N, ((Acc * 16) + D))
            end
    end.

%% Parse an optional-0x hexadecimal string (used for objdump addresses and immediates).
% -spec xav_parse_hex(string()) -> any().
xav_parse_hex(S) ->
    S1 = case al_truthy(xav_str_starts_with_p(S, "0x")) of
        true -> al_sub(S, 2, al_len(S));
        false -> S
    end,
    N = al_len(S1),
    case (N =:= 0) of
        true -> nil;
        false -> xav_parse_hex_loop(S1, 0, N, 0)
    end.

%% Join a directory path and filename with a single slash separator.
% -spec xav_path_join(string(), string()) -> string().
xav_path_join(Dir, Name) ->
    N = al_len(Dir),
    case (N =:= 0) of
        true -> Name;
        false -> case (al_at(Dir, al_wrap((N - 1))) =:= 47) of
            true -> (Dir ++ Name);
            false -> (Dir ++ "/" ++ Name)
        end
    end.

%% Return true if path exists and is a regular file (S_IFREG) under guarded sys-stat (failing closed on EACCES/ELOOP/FIFO).
% !caps: (!fs-ro !try)
% -spec xav_file_exists_p(string()) -> boolean().
xav_file_exists_p(Path) ->
    Sr = al_try(fun() -> sys_stat(Path) end),
    St = case ((is_tuple(Sr) andalso element(1, Sr) =:= al_vec) andalso (al_at(Sr, 0) =:= ok)) of
        true -> al_at(Sr, 1);
        false -> nil
    end,
    ((not (St =:= nil orelse St =:= [])) andalso ((al_nth(2, St) band 61440) =:= 32768)).

%% Return true if path is an existing regular file (S_IFREG) with any execute bit set, failing closed on stat errors.
% !caps: (!fs-ro !try)
% -spec xav_executable_p(string()) -> boolean().
xav_executable_p(Path) ->
    Sr = al_try(fun() -> sys_stat(Path) end),
    St = case ((is_tuple(Sr) andalso element(1, Sr) =:= al_vec) andalso (al_at(Sr, 0) =:= ok)) of
        true -> al_at(Sr, 1);
        false -> nil
    end,
    ((not (St =:= nil orelse St =:= [])) andalso
        ((al_nth(2, St) band 61440) =:= 32768) andalso
        (not ((al_nth(2, St) band 73) =:= 0))).

%% Locate an optional host binary (objdump, as) in standard bin dirs, safe ~/.local/bin, or PATH.
% !caps: (!fs-ro !exec !try)
% -spec xav_resolve_tool(string()) -> string() | nil.
xav_resolve_tool(Name) ->
    case al_truthy(xav_executable_p(("/usr/bin/" ++ Name))) of
        true -> ("/usr/bin/" ++ Name);
        false -> case al_truthy(xav_executable_p(("/bin/" ++ Name))) of
            true -> ("/bin/" ++ Name);
            false -> case al_truthy(xav_executable_p(("/usr/local/bin/" ++ Name))) of
                true -> ("/usr/local/bin/" ++ Name);
                false -> ShCmd = "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; case \"$1\" in ''|.|*/*|*..*) exit 1;; esac; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) p=\"$HOME/.local/bin/$1\"; if [ -f \"$p\" ] && [ -x \"$p\" ] && chk \"$HOME/.local/bin\" && chk \"$p\"; then printf '%s' \"$p\"; exit 0; fi ;; esac ;; esac; p=$(command -v \"$1\" 2>/dev/null); case \"$p\" in /*) printf '%s' \"$p\" ;; esac",
                Ex = sys_exec(["/bin/sh", "-c", ShCmd, "_", Name], ""),
                Found = case (al_nth(0, Ex) =:= 0) of
                    true -> xav_trim(al_nth(1, Ex));
                    false -> ""
                end,
                case ((al_len(Found) > 0) andalso al_truthy(xav_executable_p(Found))) of
                    true -> Found;
                    false -> nil
                end
            end
        end
    end.

%% Create a umask-077 private scratch directory for temporary IR, ELF, and GAS artifacts.
% !caps: !exec
% -spec xav_mktemp_dir() -> {boolean(), string()}.
xav_mktemp_dir() ->
    Ex = sys_exec(
        [
            "/bin/sh",
            "-c",
            "PATH=/usr/bin:/bin; umask 077; base=\"${TMPDIR:-/tmp}\"; case \"$base\" in /*) ;; *) base=/tmp ;; esac; d=$(mktemp -d -- \"$base/xa_irv.XXXXXXXX\") && chmod 00700 -- \"$d\" && printf '%s' \"$d\""
        ],
        ""
    ),
    Rc = al_nth(0, Ex),
    Td = xav_rstrip_nl(al_nth(1, Ex)),
    case ((Rc =:= 0) andalso (al_len(Td) > 0) andalso (al_at(Td, 0) =:= 47)) of
        true -> al_cons(true, Td);
        false -> al_cons(nil, "failed to create private temporary directory")
    end.

%% Recursively delete an absolute scratch directory after verification completes.
% !caps: !exec
% -spec xav_rm_rf(string() | nil) -> any().
xav_rm_rf(Td) ->
    case ((not (Td =:= nil orelse Td =:= [])) andalso (al_len(Td) > 0) andalso (al_at(Td, 0) =:= 47)) of
        true -> sys_exec(["/bin/rm", "-rf", "--", Td], "");
        false -> nil
    end.

%% Run a subprocess via sys-exec and flag signal crashes or non-zero exits with truncated diagnostics.
% !caps: !exec
% -spec xav_run_cmd(xai_str_list(), string()) -> {boolean(), string()}.
xav_run_cmd(Argv, Label) ->
    Res = sys_exec(Argv, ""),
    Rc = al_nth(0, Res),
    Out = al_nth(1, Res),
    Err = al_nth(2, Res),
    case ((Rc < 0) orelse (Rc >= 128)) of
        true -> {values, nil, (Label ++ " SIGNAL CRASH rc=" ++ al_str(Rc) ++ " out=" ++ xav_trunc(Out, 180) ++ " err=" ++ xav_trunc(Err, 180))};
        false -> case (not (Rc =:= 0)) of
            true -> {values, nil, (Label ++ " failed rc=" ++ al_str(Rc) ++ " out=" ++ xav_trunc(Out, 180) ++ " err=" ++ xav_trunc(Err, 180))};
            false -> {values, true, Out}
        end
    end.

%% Tail-recursively split a buffer on LF bytes using bytes-find-byte.
% -spec xav_split_lines_loop(string(), integer(), integer(), xai_str_list()) -> xai_str_list().
xav_split_lines_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false ->
            Nl = bytes_find_byte(S, I, 10),
            case (Nl < 0) of
                true -> lists:reverse(al_cons(al_sub(S, I, N), Acc));
                false -> xav_split_lines_loop(S, al_wrap((Nl + 1)), N, al_cons(al_sub(S, I, Nl), Acc))
            end
    end.

%% Split subprocess output into a list of newline-delimited lines.
% -spec xav_split_lines(string()) -> xai_str_list().
xav_split_lines(S) ->
    xav_split_lines_loop(S, 0, al_len(S), nil).

%% Insert the entries of set `src` missing from set `dst` into `dst` (an unordered zero-allocation map-fold: the
%% union does not depend on the visiting order, so no sorted key list is built).
% local
% -spec xav_map_union_into(xai_str_set(), xai_str_set()) -> xai_str_set().
xav_map_union_into(Src, Dst) ->
    al_map_fold(fun(Acc, K, V) -> case maps:is_key(K, Acc) of
        true -> Acc;
        false -> al_put(Acc, K, V)
    end end, Dst, Src).

%% Union the P1 sets, retaining either input unchanged when they already agree.
% -spec xav_map_union(xai_str_set(), xai_str_set()) -> xai_str_set().
xav_map_union(A, B) ->
    case (A =:= B) of
        true -> A;
        false -> case (al_len(A) =:= 0) of
            true -> B;
            false -> case (al_len(B) =:= 0) of
                true -> A;
                false -> case (al_len(A) < al_len(B)) of
                    true -> xav_map_union_into(A, B);
                    false -> xav_map_union_into(B, A)
                end
            end
        end
    end.

%% Compare boolean sets without materializing and sorting their keys.
% -spec xav_set_eq_p(#{K => boolean()}, #{K => boolean()}) -> boolean().
xav_set_eq_p(A, B) ->
    (A =:= B).

%% Encode a live rslots tag (`nil`, `'fx`, `'nfx`, `'nfx-nil`, `'uninit`, `t`, `'clob`, `'adr`) into a 3-bit code
%% `0..7`, or `-1` for any other tag (such as legacy `'alloc`, which routes to the overflow HAMT map losslessly).
%% `'clob` (code 6) marks a frame spill of a call-clobbered dead register (top of the join lattice); `'adr` (code 7)
%% marks an R2-03 address spill right below `'clob`.
% local
% -spec xav_rs_enc(any()) -> integer().
xav_rs_enc(V) ->
    case (V =:= nil orelse V =:= []) of
        true -> 0;
        false -> case (V =:= fx) of
            true -> 1;
            false -> case (V =:= nfx) of
                true -> 2;
                false -> case (V =:= 'nfx-nil') of
                    true -> 3;
                    false -> case (V =:= uninit) of
                        true -> 4;
                        false -> case (V =:= true) of
                            true -> 5;
                            false -> case (V =:= clob) of
                                true -> 6;
                                false -> case (V =:= adr) of
                                    true -> 7;
                                    false -> -1
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Decode a 3-bit rslots code `0..7` back to its symbolic/boolean tag.
% local
% -spec xav_rs_dec(integer()) -> any().
xav_rs_dec(C) ->
    case C of
        0 -> nil;
        1 -> fx;
        2 -> nfx;
        3 -> 'nfx-nil';
        4 -> uninit;
        6 -> clob;
        7 -> adr;
        _ -> true
    end.

%% Replace 3-bit lane `slot` (`0..18`, bits `0..56`, leaving bits `57..60` always zero) in word `w` with code `c` (`0..7`).
% local
% -spec xav_rs_set_lane(integer(), integer(), integer()) -> integer().
xav_rs_set_lane(W, Slot, C) ->
    Sh = al_wrap((Slot * 3)),
    ((W band (al_wrap((7 bsl (Sh band 63))) bxor -1)) bor al_wrap((C bsl (Sh band 63)))).

%% Read slot tag at rbp-relative offset `off` from compact bit-packed `rs` (`i64` for slots 0..18, or `(w0 w1 . ov)`).
% -spec xav_rs_get(xai_rslots_map(), integer()) -> any().
xav_rs_get(Rs, Off) ->
    case (Rs =:= 0) of
        true -> nil;
        false -> case (((Off band 7) =:= 0) andalso (Off =< -16)) of
            true -> Slot = (al_wrap((-16 - Off)) bsr 3),
            case (Slot < 19) of
                true -> W0 = case is_number(Rs) of
                    true -> Rs;
                    false -> al_car(Rs)
                end,
                C = ((W0 bsr (al_wrap((Slot * 3)) band 63)) band 7),
                case (not (C =:= 0)) of
                    true -> xav_rs_dec(C);
                    false -> case is_number(Rs) of
                        true -> nil;
                        false -> Ov = al_cdr(al_cdr(Rs)),
                        case (al_len(Ov) =:= 0) of
                            true -> nil;
                            false -> maps:get(Off, Ov, nil)
                        end
                    end
                end;
                false -> case is_number(Rs) of
                    true -> nil;
                    false -> case (Slot < 38) of
                        true -> C_1 = ((al_car(al_cdr(Rs)) bsr (al_wrap((al_wrap((Slot - 19)) * 3)) band 63)) band 7),
                        case (not (C_1 =:= 0)) of
                            true -> xav_rs_dec(C_1);
                            false ->
                                Ov_1 = al_cdr(al_cdr(Rs)),
                                case (al_len(Ov_1) =:= 0) of
                                    true -> nil;
                                    false -> maps:get(Off, Ov_1, nil)
                                end
                        end;
                        false -> Ov_2 = al_cdr(al_cdr(Rs)),
                        case (al_len(Ov_2) =:= 0) of
                            true -> nil;
                            false -> maps:get(Off, Ov_2, nil)
                        end
                    end
                end
            end;
            false -> case is_number(Rs) of
                true -> nil;
                false -> Ov_3 = al_cdr(al_cdr(Rs)),
                case (al_len(Ov_3) =:= 0) of
                    true -> nil;
                    false -> maps:get(Off, Ov_3, nil)
                end
            end
        end
    end.

%% Update slot tag at rbp-relative offset `off` in compact bit-packed `rs`, preserving eq when unchanged,
%% keeping slots `0..18` (`-16..-160`) as an unboxed 57-bit fixnum, slots `19..37` (`-168..-312`) in `w1`,
%% and routing deeper slots or unknown tags to the overflow HAMT map `ov`.
% -spec xav_rs_put(xai_rslots_map(), integer(), any()) -> xai_rslots_map().
xav_rs_put(Rs, Off, Val) ->
    C = xav_rs_enc(Val),
    case ((C >= 0) andalso ((Off band 7) =:= 0) andalso (Off =< -16) andalso (Off >= -160)) of
        true -> Slot = (al_wrap((-16 - Off)) bsr 3),
        W0 = case is_number(Rs) of
            true -> Rs;
            false -> al_car(Rs)
        end,
        Nw0 = xav_rs_set_lane(W0, Slot, C),
        case is_number(Rs) of
            true -> case (Nw0 =:= W0) of
                true -> Rs;
                false -> Nw0
            end;
            false -> W1 = al_car(al_cdr(Rs)),
            Ov = al_cdr(al_cdr(Rs)),
            Nov = case ((al_len(Ov) > 0) andalso maps:is_key(Off, Ov)) of
                true -> maps:remove(Off, Ov);
                false -> Ov
            end,
            case ((Nw0 =:= W0) andalso (Nov =:= Ov)) of
                true -> Rs;
                false -> case ((W1 =:= 0) andalso (al_len(Nov) =:= 0)) of
                    true -> Nw0;
                    false -> [Nw0 | al_cons(W1, Nov)]
                end
            end
        end;
        false -> case ((C >= 0) andalso ((Off band 7) =:= 0) andalso (Off =< -168) andalso (Off >= -312)) of
            true -> Slot_1 = al_wrap(((al_wrap((-16 - Off)) bsr 3) - 19)),
            W0_1 = case is_number(Rs) of
                true -> Rs;
                false -> al_car(Rs)
            end,
            W1_1 = case is_number(Rs) of
                true -> 0;
                false -> al_car(al_cdr(Rs))
            end,
            Ov_1 = case is_number(Rs) of
                true -> #{};
                false -> al_cdr(al_cdr(Rs))
            end,
            Nw1 = xav_rs_set_lane(W1_1, Slot_1, C),
            Nov_1 = case ((al_len(Ov_1) > 0) andalso maps:is_key(Off, Ov_1)) of
                true -> maps:remove(Off, Ov_1);
                false -> Ov_1
            end,
            case ((Nw1 =:= W1_1) andalso (Nov_1 =:= Ov_1)) of
                true -> Rs;
                false -> case ((Nw1 =:= 0) andalso (al_len(Nov_1) =:= 0)) of
                    true -> W0_1;
                    false -> [W0_1 | al_cons(Nw1, Nov_1)]
                end
            end;
            false -> W0a = case is_number(Rs) of
                true -> Rs;
                false -> al_car(Rs)
            end,
            W1a = case is_number(Rs) of
                true -> 0;
                false -> al_car(al_cdr(Rs))
            end,
            Ov_2 = case is_number(Rs) of
                true -> #{};
                false -> al_cdr(al_cdr(Rs))
            end,
            W0_2 = case (((Off band 7) =:= 0) andalso (Off =< -16) andalso (Off >= -160)) of
                true -> xav_rs_set_lane(W0a, (al_wrap((-16 - Off)) bsr 3), 0);
                false -> W0a
            end,
            W1_2 = case (((Off band 7) =:= 0) andalso (Off =< -168) andalso (Off >= -312)) of
                true -> xav_rs_set_lane(W1a, al_wrap(((al_wrap((-16 - Off)) bsr 3) - 19)), 0);
                false -> W1a
            end,
            Oldv = case (al_len(Ov_2) =:= 0) of
                true -> nil;
                false -> maps:get(Off, Ov_2, nil)
            end,
            case ((W0_2 =:= W0a) andalso (W1_2 =:= W1a) andalso (Oldv =:= Val)) of
                true -> Rs;
                false ->
                    Nov_2 = case (Val =:= nil orelse Val =:= []) of
                        true -> maps:remove(Off, Ov_2);
                        false -> al_put(Ov_2, Off, Val)
                    end,
                    case ((W1_2 =:= 0) andalso (al_len(Nov_2) =:= 0)) of
                        true -> W0_2;
                        false -> [W0_2 | al_cons(W1_2, Nov_2)]
                    end
            end
        end
    end.

%% Delete slot tag at rbp-relative offset `off` from compact bit-packed `rs`.
% -spec xav_rs_del(xai_rslots_map(), integer()) -> xai_rslots_map().
xav_rs_del(Rs, Off) ->
    case (Rs =:= 0) of
        true -> Rs;
        false -> xav_rs_put(Rs, Off, nil)
    end.

%% Join two 3-bit slot codes `ca`, `cb` using the exact `xav-rslots-merge-val` lattice.
% local
% -spec xav_rs_merge_code(integer(), integer()) -> integer().
xav_rs_merge_code(Ca, Cb) ->
    case ((Ca =:= 6) orelse (Cb =:= 6)) of
        true -> 6;
        false -> case ((Ca =:= 7) orelse (Cb =:= 7)) of
            true -> 7;
            false -> case ((Ca =:= 5) orelse (Cb =:= 5)) of
                true -> 5;
                false -> case ((Ca =:= 4) orelse (Cb =:= 4)) of
                    true -> 4;
                    false -> case ((Ca =:= 2) orelse (Cb =:= 2)) of
                        true -> 2;
                        false -> case ((Ca =:= 3) orelse (Cb =:= 3)) of
                            true -> 3;
                            false -> case ((Ca =:= 1) andalso (Cb =:= 1)) of
                                true -> 1;
                                false -> 0
                            end
                        end
                    end
                end
            end
        end
    end.

%% Merge differing 3-bit lanes of two 57-bit fixnum slot words `wa`, `wb` (19 lanes, bounded by `sh < 57`).
% local
% -spec xav_rs_merge_word(integer(), integer(), integer(), integer()) -> integer().
xav_rs_merge_word(Wa, Wb, Diff, Sh) ->
    case ((Diff =:= 0) orelse (Sh >= 57)) of
        true -> Wa;
        false -> case ((Diff band 7) =:= 0) of
            true -> xav_rs_merge_word(Wa, Wb, (Diff bsr 3), al_wrap((Sh + 3)));
            false -> Ca = ((Wa bsr (Sh band 63)) band 7),
            Cb = ((Wb bsr (Sh band 63)) band 7),
            Cm = xav_rs_merge_code(Ca, Cb),
            Wa1 = case (Cm =:= Ca) of
                true -> Wa;
                false -> ((Wa band (al_wrap((7 bsl (Sh band 63))) bxor -1)) bor al_wrap((Cm bsl (Sh band 63))))
            end,
            xav_rs_merge_word(Wa1, Wb, (Diff bsr 3), al_wrap((Sh + 3)))
        end
    end.

%% Join stack-slot taints. A call-clobbered dead spill (`'clob`) dominates `'adr`, which dominates plain raw taint;
%% an allocation pointer survives only when both paths agree.
xav_rslots_merge_val(Va, Vb) ->
    case ((Va =:= clob) orelse (Vb =:= clob)) of
        true -> clob;
        false -> case ((Va =:= adr) orelse (Vb =:= adr)) of
            true -> adr;
            false -> case ((Va =:= true) orelse (Vb =:= true)) of
                true -> true;
                false -> case ((Va =:= alloc) andalso (Vb =:= alloc)) of
                    true -> alloc;
                    false -> case ((Va =:= alloc) orelse (Vb =:= alloc)) of
                        true -> true;
                        false -> case ((Va =:= uninit) orelse (Vb =:= uninit)) of
                            true -> uninit;
                            false -> case ((Va =:= nfx) orelse (Vb =:= nfx)) of
                                true -> nfx;
                                false -> case ((Va =:= 'nfx-nil') orelse (Vb =:= 'nfx-nil')) of
                                    true -> 'nfx-nil';
                                    false -> case ((Va =:= fx) andalso (Vb =:= fx)) of
                                        true -> fx;
                                        false -> nil
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Update only left-hand overflow slots whose taint changes in the join.
% -spec xav_rslots_merge_left(xai_int_list(), xai_rslots_ov(), xai_rslots_ov()) -> xai_rslots_ov().
xav_rslots_merge_left(Ks, A, B) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> A;
        false ->
            K = al_car(Ks),
            Old = maps:get(K, A, nil),
            V = xav_rslots_merge_val(Old, maps:get(K, B, nil)),
            xav_rslots_merge_left(
                al_cdr(Ks),
                case (V =:= Old) of
                    true -> A;
                    false -> case (V =:= nil orelse V =:= []) of
                        true -> maps:remove(K, A);
                        false -> al_put(A, K, V)
                    end
                end,
                B
            )
    end.

%% Add right-only overflow slots not in `orig-a`, demoting allocation pointers that lack left-hand proof.
% -spec xav_rslots_merge_right(xai_int_list(), xai_rslots_ov(), xai_rslots_ov(), xai_rslots_ov()) -> xai_rslots_ov().
xav_rslots_merge_right(Ks, OrigA, Acc, B) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            K = al_car(Ks),
            V = case maps:is_key(K, OrigA) of
                true -> nil;
                false -> xav_rslots_merge_val(nil, maps:get(K, B, nil))
            end,
            xav_rslots_merge_right(
                al_cdr(Ks),
                OrigA,
                case (V =:= nil orelse V =:= []) of
                    true -> Acc;
                    false -> al_put(Acc, K, V)
                end,
                B
            )
    end.

%% Fast pointer-first equality for overflow HAMT rslots maps (zero `map-keys` sort).
% local
% -spec xav_rslots_ov_eq_p(xai_rslots_ov(), xai_rslots_ov()) -> boolean().
xav_rslots_ov_eq_p(A, B) ->
    case (A =:= B) of
        true -> true;
        false -> case (not (al_len(A) =:= al_len(B))) of
            true -> nil;
            false -> case (al_len(A) =:= 0) of
                true -> true;
                false -> al_map_fold(fun(Ok, K, Va) -> case al_truthy(Ok) of
        true ->
            (maps:is_key(K, B) andalso (Va =:= maps:get(K, B, nil)));
        false -> nil
    end end, true, A)
            end
        end
    end.

%% Fast O(1) equality for compact bit-packed `rslots` (1 instruction for <= 19-slot frames).
% -spec xav_rslots_eq_p(xai_rslots_map(), xai_rslots_map()) -> boolean().
xav_rslots_eq_p(A, B) ->
    case (A =:= B) of
        true -> true;
        false -> case (is_number(A) orelse is_number(B)) of
            true -> nil;
            false -> case (al_car(A) =:= al_car(B)) of
                true ->
                    case (al_car(al_cdr(A)) =:= al_car(al_cdr(B))) of
                        true ->
                            xav_rslots_ov_eq_p(al_cdr(al_cdr(A)), al_cdr(al_cdr(B)));
                        false -> nil
                    end;
                false -> nil
            end
        end
    end.

%% Fold overflow keys `ks` into `acc` using full `(xav-rs-get a k)` / `(xav-rs-get b k)` so mixed packed+overflow slots stay canonical.
% local
% -spec xav_rslots_merge_ov_keys(xai_int_list(), xai_rslots_map(), xai_rslots_map(), xai_rslots_map()) -> xai_rslots_map().
xav_rslots_merge_ov_keys(Ks, A, B, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            K = al_car(Ks),
            V = xav_rslots_merge_val(xav_rs_get(A, K), xav_rs_get(B, K)),
            xav_rslots_merge_ov_keys(al_cdr(Ks), A, B, xav_rs_put(Acc, K, V))
    end.

%% True when any overflow key in `ks` falls in the 38-slot packed range (`-312..-16`, 8-aligned; only synthetic legacy `'alloc` slots).
% local
% -spec xav_rs_ov_has_packed_p(xai_int_list()) -> boolean().
xav_rs_ov_has_packed_p(Ks) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            K = al_car(Ks),
            ((K =< -16) andalso (K >= -312) andalso ((K band 7) =:= 0))
        end) of
            true -> true;
            false -> xav_rs_ov_has_packed_p(al_cdr(Ks))
        end
    end.

%% Merge two compact bit-packed `rslots` values with zero allocation for <= 19-slot frames and shared-HAMT fast paths.
% -spec xav_rslots_merge(xai_rslots_map(), xai_rslots_map()) -> xai_rslots_map().
xav_rslots_merge(A, B) ->
    case (A =:= B) of
        true -> A;
        false -> case (is_number(A) andalso is_number(B)) of
            true -> xav_rs_merge_word(A, B, (A bxor B), 0);
            false -> W0a = case is_number(A) of
                true -> A;
                false -> al_car(A)
            end,
            W1a = case is_number(A) of
                true -> 0;
                false -> al_car(al_cdr(A))
            end,
            Ova = case is_number(A) of
                true -> #{};
                false -> al_cdr(al_cdr(A))
            end,
            W0b = case is_number(B) of
                true -> B;
                false -> al_car(B)
            end,
            W1b = case is_number(B) of
                true -> 0;
                false -> al_car(al_cdr(B))
            end,
            Ovb = case is_number(B) of
                true -> #{};
                false -> al_cdr(al_cdr(B))
            end,
            Nw0 = case (W0a =:= W0b) of
                true -> W0a;
                false -> xav_rs_merge_word(W0a, W0b, (W0a bxor W0b), 0)
            end,
            Nw1 = case (W1a =:= W1b) of
                true -> W1a;
                false -> xav_rs_merge_word(W1a, W1b, (W1a bxor W1b), 0)
            end,
            case ((Ova =:= Ovb) orelse ((al_len(Ova) =:= 0) andalso (al_len(Ovb) =:= 0))) of
                true -> case ((Nw1 =:= 0) andalso (al_len(Ova) =:= 0)) of
                    true -> Nw0;
                    false -> case ((not is_number(A)) andalso (Nw0 =:= W0a) andalso (Nw1 =:= W1a)) of
                        true -> A;
                        false -> [Nw0 | al_cons(Nw1, Ova)]
                    end
                end;
                false -> Ka = case (al_len(Ova) =:= 0) of
                    true -> nil;
                    false -> maps:keys(Ova)
                end,
                Kb = case (al_len(Ovb) =:= 0) of
                    true -> nil;
                    false -> maps:keys(Ovb)
                end,
                case (al_truthy(xav_rs_ov_has_packed_p(Ka)) orelse al_truthy(xav_rs_ov_has_packed_p(Kb))) of
                    true ->
                        Base = case (Nw1 =:= 0) of
                            true -> Nw0;
                            false -> [Nw0 | al_cons(Nw1, #{})]
                        end,
                        R1 = case (Ka =:= nil orelse Ka =:= []) of
                            true -> Base;
                            false -> xav_rslots_merge_ov_keys(Ka, A, B, Base)
                        end,
                        R2 = case (Kb =:= nil orelse Kb =:= []) of
                            true -> R1;
                            false -> xav_rslots_merge_ov_keys(Kb, A, B, R1)
                        end,
                        case al_truthy(xav_rslots_eq_p(A, R2)) of
                            true -> A;
                            false -> R2
                        end;
                    false ->
                        Nov0 = case (Ka =:= nil orelse Ka =:= []) of
                            true -> Ova;
                            false -> xav_rslots_merge_left(Ka, Ova, Ovb)
                        end,
                        Nov = case (Kb =:= nil orelse Kb =:= []) of
                            true -> Nov0;
                            false -> xav_rslots_merge_right(Kb, Ova, Nov0, Ovb)
                        end,
                        case ((Nw1 =:= 0) andalso (al_len(Nov) =:= 0)) of
                            true -> Nw0;
                            false -> case ((not is_number(A)) andalso (Nw0 =:= W0a) andalso (Nw1 =:= W1a) andalso (Nov =:= Ova)) of
                                true -> A;
                                false -> [Nw0 | al_cons(Nw1, Nov)]
                            end
                        end
                end
            end
        end
    end.

%% True when any slot in 57-bit word `w` (starting at `slot`, bounded to `rem` lanes) is raw (`5/6/7`) below `hi` or `'uninit` (`4`) below `lo`.
% -spec xav_rs_word_bad_p(integer(), integer(), integer(), integer(), integer()) -> boolean().
xav_rs_word_bad_p(W, Slot, Rem, Lo, Hi) ->
    case ((W =:= 0) orelse (Rem =< 0) orelse (Slot >= Hi)) of
        true -> nil;
        false -> C = (W band 7),
        case ((C >= 5) orelse ((C =:= 4) andalso (Slot < Lo))) of
            true -> true;
            false -> xav_rs_word_bad_p((W bsr 3), al_wrap((Slot + 1)), al_wrap((Rem - 1)), Lo, Hi)
        end
    end.

%% Clear every `'fx` (code 1) 3-bit lane in 57-bit word `w` to `0` (`nil`), bounded by `sh < 57`.
% -spec xav_rs_word_drop_fx(integer(), integer(), integer()) -> integer().
xav_rs_word_drop_fx(W, Cur, Sh) ->
    case ((Cur =:= 0) orelse (Sh >= 57)) of
        true -> W;
        false -> case ((Cur band 7) =:= 1) of
            true -> xav_rs_word_drop_fx(
                (W band (al_wrap((7 bsl (Sh band 63))) bxor -1)),
                (Cur bsr 3),
                al_wrap((Sh + 3))
            );
            false -> xav_rs_word_drop_fx(W, (Cur bsr 3), al_wrap((Sh + 3)))
        end
    end.

%% Test whether GPR `r` is marked non-fixnum-tagged in the 16-bit `nfx` mask.
% -spec xav_nfx_p(integer(), integer()) -> boolean().
xav_nfx_p(Nfx, R) ->
    (not ((Nfx band xav_bit(R)) =:= 0)).

%% Set GPR `r`'s non-fixnum bit in the 16-bit `nfx` mask.
% -spec xav_nfx_set(integer(), integer()) -> integer().
xav_nfx_set(Nfx, R) ->
    (Nfx bor xav_bit(R)).

%% Clear GPR `r`'s non-fixnum bit in the low 16 bits of `nfx`, preserving packed MUST-nil bits 16..59.
% -spec xav_nfx_clr(integer(), integer()) -> integer().
xav_nfx_clr(Nfx, R) ->
    (Nfx band (xav_bit(R) bxor -1)).

%% Set or clear GPR `r`'s non-fixnum bit in `nfx` according to `flag`.
% -spec xav_nfx_put(integer(), integer(), any()) -> integer().
xav_nfx_put(Nfx, R, Flag) ->
    case al_truthy(Flag) of
        true -> xav_nfx_set(Nfx, R);
        false -> xav_nfx_clr(Nfx, R)
    end.

%% Format an x86-64 GPR index (0..15) as its canonical register name for diagnostics.
% -spec xav_reg_name(integer()) -> string().
xav_reg_name(R) ->
    case R of
        0 -> "rax";
        1 -> "rcx";
        2 -> "rdx";
        3 -> "rbx";
        4 -> "rsp";
        5 -> "rbp";
        6 -> "rsi";
        7 -> "rdi";
        8 -> "r8";
        9 -> "r9";
        10 -> "r10";
        11 -> "r11";
        12 -> "r12";
        13 -> "r13";
        14 -> "r14";
        15 -> "r15";
        _ -> ("r?" ++ al_str(R))
    end.

%% Normalize numeric or string IR labels into a unified map key.
xav_lbl_key(Lbl) ->
    case is_number(Lbl) of
        true -> (".L#" ++ al_str(Lbl));
        false -> Lbl
    end.

%% Validate that a conditional jump/cmov mnemonic suffix is one of the 14 supported x86-64 codes.
% -spec xav_valid_cc_p(any()) -> boolean().
xav_valid_cc_p(Cc) ->
    case (not is_list(Cc)) of
        true -> nil;
        false ->
            ((Cc =:= "e") orelse
                (Cc =:= "ne") orelse
                (Cc =:= "l") orelse
                (Cc =:= "le") orelse
                (Cc =:= "g") orelse
                (Cc =:= "ge") orelse
                (Cc =:= "b") orelse
                (Cc =:= "be") orelse
                (Cc =:= "a") orelse
                (Cc =:= "ae") orelse
                (Cc =:= "o") orelse
                (Cc =:= "no") orelse
                (Cc =:= "s") orelse
                (Cc =:= "ns"))
    end.

%% Non-returning trap/error/unwind labels in Alien runtime (audited against src/xa_rt_*.aln;
%% NEVER wildcard rt_sb_ or rt_sandbox_ because rt_sandbox_tick & rt_sb_chk_cap return normally!).
%% Dispatches on byte 3 after confirming the "rt_" prefix for O(1) rejection of non-trap symbols.
% -spec xav_trap_label_p(any()) -> boolean().
xav_trap_label_p(Lbl) ->
    case (not (is_list(Lbl) andalso (al_len(Lbl) >= 6) andalso al_truthy(string_eq_at(Lbl, 0, "rt_")))) of
        true -> nil;
        false ->
            case al_at(Lbl, 3) of
                98 -> ((Lbl =:= "rt_b_error") orelse
                    (Lbl =:= "rt_b_error_str") orelse
                    (Lbl =:= "rt_b_error_sb") orelse
                    (Lbl =:= "rt_bytes_notstr") orelse
                    (Lbl =:= "rt_bad_ret"));
                99 -> ((Lbl =:= "rt_cap_err") orelse (Lbl =:= "rt_contract_err"));
                100 -> (Lbl =:= "rt_div_zero");
                101 -> case al_truthy(string_eq_at(Lbl, 0, "rt_err_")) of
                    true ->
                        (not (Lbl =:= "rt_err_i64_msg"));
                    false -> nil
                end;
                102 -> ((Lbl =:= "rt_fatal") orelse (Lbl =:= "rt_fx_ovf"));
                103 -> (Lbl =:= "rt_gc_oom");
                105 -> (Lbl =:= "rt_io_err");
                111 -> ((Lbl =:= "rt_oom") orelse (Lbl =:= "rt_oob_err"));
                112 -> (Lbl =:= "rt_prim_oob");
                115 -> case string_eq_at(Lbl, 0, "rt_sb_unwind") of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        ((Lbl =:= "rt_sandbox_fuel_err") orelse
                            (Lbl =:= "rt_sandbox_mem_err") orelse
                            (Lbl =:= "rt_sandbox_stack_err") orelse
                            (Lbl =:= "rt_sb_stack_err") orelse
                            (Lbl =:= "rt_sb_cap_err") orelse
                            (Lbl =:= "rt_sb_bad_lim") orelse
                            (Lbl =:= "rt_sb_bad_arity") orelse
                            (Lbl =:= "rt_sb_fn_notstr") orelse
                            (Lbl =:= "rt_sb_nested_err") orelse
                            (Lbl =:= "rt_sb_nested_sb_err") orelse
                            (Lbl =:= "rt_sb_nested_try_err") orelse
                            (Lbl =:= "rt_sb_do_longjmp"))
                end;
                116 -> (Lbl =:= "rt_type_err");
                117 -> (Lbl =:= "rt_unwind_return");
                _ -> nil
            end
    end.

%% O(1) byte-dispatched check for variadic `(rdi=argc, rsi=argv)` runtime helpers matching `xa-be-x64-rt-variadic-p`.
% -spec xav_rt_variadic_name_p(string()) -> boolean().
xav_rt_variadic_name_p(Lbl) ->
    case (not ((al_len(Lbl) >= 8) andalso al_truthy(string_eq_at(Lbl, 0, "rt_b_")))) of
        true -> nil;
        false ->
            case al_at(Lbl, 5) of
                97 -> ((Lbl =:= "rt_b_append") orelse (Lbl =:= "rt_b_apply") orelse (Lbl =:= "rt_b_add"));
                101 -> (Lbl =:= "rt_b_error");
                102 -> ((Lbl =:= "rt_b_funcall") orelse (Lbl =:= "rt_b_fx_sub_v"));
                108 -> (Lbl =:= "rt_b_list");
                109 -> ((Lbl =:= "rt_b_mul") orelse (Lbl =:= "rt_b_map_new"));
                112 -> ((Lbl =:= "rt_b_print") orelse (Lbl =:= "rt_b_print_err"));
                115 -> ((Lbl =:= "rt_b_string_append") orelse (Lbl =:= "rt_b_sub"));
                118 -> (Lbl =:= "rt_b_vec");
                120 -> ((Lbl =:= "rt_b_xa_jit_sandbox") orelse
                    (Lbl =:= "rt_b_xa_jit_sandbox_stats") orelse
                    (Lbl =:= "rt_b_xa_jit_sandbox_isolated"));
                _ -> nil
            end
    end.

%% Populate a HAMT membership set from a list of keys via checked higher-order fold.
% -spec xav_build_set_loop(list(K), #{K => boolean()}) -> #{K => boolean()}.
xav_build_set_loop(Xs, M) ->
    xav_list_fold(fun(Acc, X) -> al_put(Acc, X, true) end, M, Xs).

%% Map a list of keys to a shared value via checked higher-order fold.
% -spec xav_build_mask_map_loop(list(K), V, #{K => V}) -> #{K => V}.
xav_build_mask_map_loop(Xs, Mask, M) ->
    xav_list_fold(fun(Acc, X) -> al_put(Acc, X, Mask) end, M, Xs).

%% Identifies runtime calls whose result in `rax` is raw/unboxed or undefined/clobbered (never a valid GC-traced
%% Alien `val`): integer/u64/bool unboxers and probes, float/vector-scratch helpers returning in `xmm0` or frame
%% scratch, void helpers, and raw/void-returning `rt_ffi_*` helpers.
xav_rt_i64_unbox_p(Tgt) ->
    case (Tgt =:= "rt_val_to_i64") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (Tgt =:= "rt_val_to_raw_i64") of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (Tgt =:= "rt_w1d_val_to_low_u64") of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case (Tgt =:= "rt_w1d_in_nursery") of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    case (Tgt =:= "rt_w1d_strbuf_writable") of
                                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                        _ ->
                                            case (Tgt =:= "rt_w1d_vec_writable") of
                                                AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                _ ->
                                                    case (Tgt =:= "rt_w1f_u8_copy_fast") of
                                                        AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
                                                        _ ->
                                                            case (Tgt =:= "rt_x64_u8_copy_fast") of
                                                                AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8;
                                                                _ ->
                                                                    case (Tgt =:= "rt_x64_u8_copy_avx512") of
                                                                        AlOr_9 when AlOr_9 =/= nil, AlOr_9 =/= false -> AlOr_9;
                                                                        _ ->
                                                                            case (Tgt =:= "rt_w1d_hash_seed") of
                                                                                AlOr_10 when AlOr_10 =/= nil, AlOr_10 =/= false -> AlOr_10;
                                                                                _ ->
                                                                                    case (Tgt =:= "rt_b_i64_bit_raw") of
                                                                                        AlOr_11 when AlOr_11 =/= nil, AlOr_11 =/= false -> AlOr_11;
                                                                                        _ ->
                                                                                            case (Tgt =:= "rt_cmp") of
                                                                                                AlOr_12 when AlOr_12 =/= nil, AlOr_12 =/= false -> AlOr_12;
                                                                                                _ ->
                                                                                                    case (Tgt =:= "rt_cmp_i") of
                                                                                                        AlOr_13 when AlOr_13 =/= nil, AlOr_13 =/= false -> AlOr_13;
                                                                                                        _ ->
                                                                                                            case (Tgt =:= "rt_equal_bool") of
                                                                                                                AlOr_14 when AlOr_14 =/= nil, AlOr_14 =/= false -> AlOr_14;
                                                                                                                _ ->
                                                                                                                    case (Tgt =:= "rt_f32_to_f16") of
                                                                                                                        AlOr_15 when AlOr_15 =/= nil, AlOr_15 =/= false -> AlOr_15;
                                                                                                                        _ ->
                                                                                                                            case (Tgt =:= "rt_f64_unbox") of
                                                                                                                                AlOr_16 when AlOr_16 =/= nil, AlOr_16 =/= false -> AlOr_16;
                                                                                                                                _ ->
                                                                                                                                    case (Tgt =:= "rt_f64_from_i64_u") of
                                                                                                                                        AlOr_17 when AlOr_17 =/= nil, AlOr_17 =/= false -> AlOr_17;
                                                                                                                                        _ ->
                                                                                                                                            case (Tgt =:= "rt_f64_both") of
                                                                                                                                                AlOr_18 when AlOr_18 =/= nil, AlOr_18 =/= false -> AlOr_18;
                                                                                                                                                _ ->
                                                                                                                                                    case (Tgt =:= "rt_f16_to_f32") of
                                                                                                                                                        AlOr_19 when AlOr_19 =/= nil, AlOr_19 =/= false -> AlOr_19;
                                                                                                                                                        _ ->
                                                                                                                                                            case (Tgt =:= "rt_b_f64_vec_sum_u") of
                                                                                                                                                                AlOr_20 when AlOr_20 =/= nil, AlOr_20 =/= false -> AlOr_20;
                                                                                                                                                                _ ->
                                                                                                                                                                    case (Tgt =:= "rt_b_f64_vec_dot_u") of
                                                                                                                                                                        AlOr_21 when AlOr_21 =/= nil, AlOr_21 =/= false -> AlOr_21;
                                                                                                                                                                        _ ->
                                                                                                                                                                            case (Tgt =:= "rt_ext_bytes_f32_dot_at_u") of
                                                                                                                                                                                AlOr_22 when AlOr_22 =/= nil, AlOr_22 =/= false -> AlOr_22;
                                                                                                                                                                                _ ->
                                                                                                                                                                                    case (Tgt =:= "rt_ext_bytes_f32_l2_at_u") of
                                                                                                                                                                                        AlOr_23 when AlOr_23 =/= nil, AlOr_23 =/= false -> AlOr_23;
                                                                                                                                                                                        _ ->
                                                                                                                                                                                            case (Tgt =:= "rt_fma_soft_f64") of
                                                                                                                                                                                                AlOr_24 when AlOr_24 =/= nil, AlOr_24 =/= false -> AlOr_24;
                                                                                                                                                                                                _ ->
                                                                                                                                                                                                    case (Tgt =:= "rt_fma_soft_f32") of
                                                                                                                                                                                                        AlOr_25 when AlOr_25 =/= nil, AlOr_25 =/= false -> AlOr_25;
                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                            case (Tgt =:= "rt_fmsub_soft_f64") of
                                                                                                                                                                                                                AlOr_26 when AlOr_26 =/= nil, AlOr_26 =/= false -> AlOr_26;
                                                                                                                                                                                                                _ ->
                                                                                                                                                                                                                    case (Tgt =:= "rt_fmsub_soft_f32") of
                                                                                                                                                                                                                        AlOr_27 when AlOr_27 =/= nil, AlOr_27 =/= false -> AlOr_27;
                                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                                            case (Tgt =:= "rt_soft_f64_floor") of
                                                                                                                                                                                                                                AlOr_28 when AlOr_28 =/= nil, AlOr_28 =/= false -> AlOr_28;
                                                                                                                                                                                                                                _ ->
                                                                                                                                                                                                                                    case (Tgt =:= "rt_soft_f64_ceil") of
                                                                                                                                                                                                                                        AlOr_29 when AlOr_29 =/= nil, AlOr_29 =/= false -> AlOr_29;
                                                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                                                            case (Tgt =:= "rt_soft_f64_trunc") of
                                                                                                                                                                                                                                                AlOr_30 when AlOr_30 =/= nil, AlOr_30 =/= false -> AlOr_30;
                                                                                                                                                                                                                                                _ ->
                                                                                                                                                                                                                                                    case (Tgt =:= "rt_soft_f64_round") of
                                                                                                                                                                                                                                                        AlOr_31 when AlOr_31 =/= nil, AlOr_31 =/= false -> AlOr_31;
                                                                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                                                                            case (Tgt =:= "rt_rem_slot") of
                                                                                                                                                                                                                                                                AlOr_32 when AlOr_32 =/= nil, AlOr_32 =/= false -> AlOr_32;
                                                                                                                                                                                                                                                                _ ->
                                                                                                                                                                                                                                                                    case (Tgt =:= "rt_arena_enter") of
                                                                                                                                                                                                                                                                        AlOr_33 when AlOr_33 =/= nil, AlOr_33 =/= false -> AlOr_33;
                                                                                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                                                                                            case (Tgt =:= "rt_arena_unwind_to") of
                                                                                                                                                                                                                                                                                AlOr_34 when AlOr_34 =/= nil, AlOr_34 =/= false -> AlOr_34;
                                                                                                                                                                                                                                                                                _ ->
                                                                                                                                                                                                                                                                                    case (Tgt =:= "rt_arena_unwind_to_depth") of
                                                                                                                                                                                                                                                                                        AlOr_35 when AlOr_35 =/= nil, AlOr_35 =/= false -> AlOr_35;
                                                                                                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                                                                                                            case (Tgt =:= "rt_arena_exit_mv") of
                                                                                                                                                                                                                                                                                                AlOr_36 when AlOr_36 =/= nil, AlOr_36 =/= false -> AlOr_36;
                                                                                                                                                                                                                                                                                                _ ->
                                                                                                                                                                                                                                                                                                    case (Tgt =:= "rt_sandbox_tick") of
                                                                                                                                                                                                                                                                                                        AlOr_37 when AlOr_37 =/= nil, AlOr_37 =/= false -> AlOr_37;
                                                                                                                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                                                                                                                            case (Tgt =:= "rt_ffi_f64_dot_ptr_u") of
                                                                                                                                                                                                                                                                                                                AlOr_38 when AlOr_38 =/= nil, AlOr_38 =/= false -> AlOr_38;
                                                                                                                                                                                                                                                                                                                _ ->
                                                                                                                                                                                                                                                                                                                    case (Tgt =:= "rt_ffi_read_f64_u") of
                                                                                                                                                                                                                                                                                                                        AlOr_39 when AlOr_39 =/= nil, AlOr_39 =/= false -> AlOr_39;
                                                                                                                                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                                                                                                                                            case (Tgt =:= "rt_ffi_read_f32_u") of
                                                                                                                                                                                                                                                                                                                                AlOr_40 when AlOr_40 =/= nil, AlOr_40 =/= false -> AlOr_40;
                                                                                                                                                                                                                                                                                                                                _ ->
                                                                                                                                                                                                                                                                                                                                    case (Tgt =:= "rt_ffi_cleanup_pop_one") of
                                                                                                                                                                                                                                                                                                                                        AlOr_41 when AlOr_41 =/= nil, AlOr_41 =/= false -> AlOr_41;
                                                                                                                                                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                                                                                                                                                            case (Tgt =:= "rt_ffi_cleanup_unwind") of
                                                                                                                                                                                                                                                                                                                                                AlOr_42 when AlOr_42 =/= nil, AlOr_42 =/= false -> AlOr_42;
                                                                                                                                                                                                                                                                                                                                                _ ->
                                                                                                                                                                                                                                                                                                                                                    case (Tgt =:= "rt_ffi_set_last_err") of
                                                                                                                                                                                                                                                                                                                                                        AlOr_43 when AlOr_43 =/= nil, AlOr_43 =/= false -> AlOr_43;
                                                                                                                                                                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                                                                                                                                                                            case (Tgt =:= "rt_ffi_clear_last_err") of
                                                                                                                                                                                                                                                                                                                                                                AlOr_44 when AlOr_44 =/= nil, AlOr_44 =/= false -> AlOr_44;
                                                                                                                                                                                                                                                                                                                                                                _ ->
                                                                                                                                                                                                                                                                                                                                                                    case (Tgt =:= "rt_ffi_set_last_err_val") of
                                                                                                                                                                                                                                                                                                                                                                        AlOr_45 when AlOr_45 =/= nil, AlOr_45 =/= false -> AlOr_45;
                                                                                                                                                                                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                                                                                                                                                                                            case (Tgt =:= "rt_ffi_set_last_err_val_h") of
                                                                                                                                                                                                                                                                                                                                                                                AlOr_46 when AlOr_46 =/= nil, AlOr_46 =/= false -> AlOr_46;
                                                                                                                                                                                                                                                                                                                                                                                _ ->
                                                                                                                                                                                                                                                                                                                                                                                    case case is_list(Tgt) of true -> string_eq_at(Tgt, 0, "rt_ffi_val_to_"); false -> nil end of
                                                                                                                                                                                                                                                                                                                                                                                        AlOr_47 when AlOr_47 =/= nil, AlOr_47 =/= false -> AlOr_47;
                                                                                                                                                                                                                                                                                                                                                                                        _ ->
                                                                                                                                                                                                                                                                                                                                                                                            (xav_amir_vec_scratch_size(Tgt) > 0)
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
            end
    end.

%% Strictly non-allocating rt_* helpers (verified via CFG fixed-point over src/xa_rt_*.aln)
% -spec xav_rt_strict_noalloc_set() -> xai_str_set().
xav_rt_strict_noalloc_set() ->
    xav_build_set_loop(
        [
            "rt_b_car",
            "rt_b_cdr",
            "rt_b_cadr",
            "rt_b_cddr",
            "rt_b_caar",
            "rt_b_cdar",
            "rt_b_null",
            "rt_b_not",
            "rt_b_pairp",
            "rt_b_symbolp",
            "rt_b_stringp",
            "rt_b_numberp",
            "rt_b_vecp",
            "rt_b_mapp",
            "rt_b_slicep",
            "rt_b_pidp",
            "rt_b_f64p",
            "rt_b_i64_vecp",
            "rt_b_f64_vecp",
            "rt_b_f32_vecp",
            "rt_b_i32_vecp",
            "rt_b_u8_vecp",
            "rt_b_functionp",
            "rt_b_futurep",
            "rt_b_string_length",
            "rt_b_vec_len",
            "rt_b_map_len",
            "rt_b_slice_len",
            "rt_b_i64_vec_len",
            "rt_b_f64_vec_len",
            "rt_b_f32_vec_len",
            "rt_b_i32_vec_len",
            "rt_b_u8_vec_len",
            "rt_b_len",
            "rt_b_length",
            "rt_b_char_code",
            "rt_b_char_code_at",
            "rt_b_eq",
            "rt_b_equal",
            "rt_equal_bool",
            "rt_cmp",
            "rt_cmp_i",
            "rt_b_fx_add",
            "rt_b_fx_sub",
            "rt_b_fx_sub_v",
            "rt_b_fx_mul",
            "rt_b_fx_div",
            "rt_b_fx_mod",
            "rt_b_fx_lt",
            "rt_b_fx_gt",
            "rt_b_fx_le",
            "rt_b_fx_ge",
            "rt_b_fx_eq",
            "rt_b_lt",
            "rt_b_le",
            "rt_b_gt",
            "rt_b_ge",
            "rt_b_num_eq",
            "rt_b_fxand",
            "rt_b_fxor",
            "rt_b_fxxor",
            "rt_b_fxshl",
            "rt_b_fxshr",
            "rt_b_bytes_skip_ws",
            "rt_b_bytes_scan_atom",
            "rt_b_bytes_find_byte",
            "rt_b_bytes_u32_at",
            "rt_b_bytes_u16_at",
            "rt_b_bytes_u56_at",
            "rt_b_bytes_u16be_at",
            "rt_b_bytes_u32be_at",
            "rt_b_fxmulhi",
            "rt_w1d_val_to_low_u64",
            "rt_b_u64_add_carry",
            "rt_b_u64_sub_borrow",
            "rt_b_u64_eq",
            "rt_b_u64_lt",
            "rt_b_u64_le",
            "rt_b_u64_gt",
            "rt_b_u64_ge",
            "rt_b_i64_bit_raw",
            "rt_b_i64_popcnt",
            "rt_b_i64_ctz",
            "rt_b_i64_clz",
            "rt_b_bytes_byte",
            "rt_b_bytes_find_non_ascii",
            "rt_b_bytes_find_byte_in",
            "rt_b_crc32_ieee_str",
            "rt_b_crc32_ieee_u8_vec",
            "rt_b_adler32_update",
            "rt_b_adler32_combine",
            "rt_ext_bytes_len",
            "rt_ext_bytes_u8_at",
            "rt_ext_bytes_u16_at",
            "rt_ext_bytes_u32_at",
            "rt_ext_bytes_eq",
            "rt_ext_bytes_eq_str_at",
            "rt_ext_bytes_cmp_str_range",
            "rt_ext_bytes_crc32c",
            "rt_ext_bytes_f32_dot_at_u",
            "rt_ext_bytes_f32_l2_at_u",
            "rt_mut_bytes_len",
            "rt_mut_bytes_u8_at",
            "rt_mut_bytes_u16_at",
            "rt_mut_bytes_u32_at",
            "rt_mut_bytes_set_u8",
            "rt_mut_bytes_set_u16",
            "rt_mut_bytes_set_u32",
            "rt_mut_bytes_set_i64",
            "rt_mut_bytes_fill",
            "rt_mut_bytes_copy_from",
            "rt_mut_bytes_swizzle4",
            "rt_mut_bytes_color_conv",
            "rt_mut_bytes_png_unfilter",
            "rt_mut_bytes_yuv420_to_rgba",
            "rt_b_bytes_find_json_special",
            "rt_b_bytes_skip_json_ws",
            "rt_b_bytes_find_html_special",
            "rt_fma_soft_f64",
            "rt_fma_soft_f32",
            "rt_fmsub_soft_f64",
            "rt_fmsub_soft_f32",
            "rt_w1d_strbuf_writable",
            "rt_w1d_in_nursery",
            "rt_w1d_vec_writable",
            "rt_w1d_hash_seed",
            "rt_x64_wr_slow",
            "rt_w1f_u8_copy_fast",
            "rt_x64_u8_copy_fast",
            "rt_x64_u8_copy_avx512",
            "rt_b_i32_vec_ref",
            "rt_b_u8_vec_ref",
            "rt_b_u8_vec_u16_at",
            "rt_b_u8_vec_u32_at",
            "rt_b_u8_vec_u56_at",
            "rt_b_u8_vec_find",
            "rt_b_u8_vec_sum",
            "rt_b_nth",
            "rt_b_assoc",
            "rt_b_member",
            "rt_b_f64_vec_sum_u",
            "rt_b_f64_vec_dot_u",
            "rt_b_map_get",
            "rt_b_map_has",
            "rt_b_map_get_raw",
            "rt_b_map_has_raw",
            "rt_b_map_get_sym_raw",
            "rt_b_map_has_sym_raw",
            "rt_b_map_get_id_sub",
            "rt_b_map_get_str_sub",
            "rt_map_get_str_range",
            "rt_b_string_eq_at",
            "rt_b_string_find",
            "rt_b_slice_ref",
            "rt_b_slice_eq",
            "rt_str_range_eq",
            "rt_b_f64_eq",
            "rt_b_f64_lt",
            "rt_b_f64_gt",
            "rt_f64_unbox",
            "rt_f64_from_i64_u",
            "rt_f64_both",
            "rt_big_cmp_abs",
            "rt_crc32c_hw",
            "rt_el_core",
            "rt_ryu_ent_mv",
            "rt_slice_chk",
            "rt_sha256_blocks_shani",
            "rt_sha1_blocks_shani",
            "rt_ffi_find_json_special",
            "rt_ffi_skip_json_ws",
            "rt_ffi_span_eq",
            "rt_ffi_memeq",
            "rt_ffi_copy_at",
            "rt_ffi_memcpy",
            "rt_ffi_memset",
            "rt_ffi_read_u8",
            "rt_ffi_write_u8",
            "rt_ffi_read_i64_fx",
            "rt_ffi_read_i32",
            "rt_ffi_read_u32",
            "rt_ffi_write_i32",
            "rt_ffi_read_u16",
            "rt_ffi_write_u16",
            "rt_ffi_write_i64",
            "rt_ffi_write_f64",
            "rt_ffi_write_f32",
            "rt_ffi_read_f64_u",
            "rt_ffi_read_f32_u",
            "rt_ffi_write_f64_u",
            "rt_ffi_write_f32_u",
            "rt_ffi_err_int_ovf",
            "rt_ffi_read_u32_be",
            "rt_ffi_write_u32_be",
            "rt_ffi_write_u64_be",
            "rt_ffi_f64_dot_ptr_u",
            "rt_ffi_scan_copy_json_str",
            "rt_ffi_parse_i64_to",
            "rt_ffi_parse_f64_to",
            "rt_ffi_zc_aes128_gcm_seal",
            "rt_ffi_zc_aes128_gcm_open",
            "rt_ffi_zc_aes128_gcm_open_noclobb",
            "rt_ffi_zc_aes256_gcm_seal",
            "rt_ffi_zc_aes256_gcm_open",
            "rt_ffi_zc_aes256_gcm_open_noclobb",
            "rt_ffi_zc_chacha20_poly1305_seal",
            "rt_ffi_zc_chacha20_poly1305_open",
            "rt_ffi_zc_chacha20_poly1305_open_noclobb",
            "rt_ffi_zc_sha256",
            "rt_ffi_zc_hmac_sha256",
            "rt_ffi_zc_hmac_sha256_trunc",
            "rt_ffi_zc_aes128_ecb_block",
            "rt_ffi_zc_aes256_ecb_block",
            "rt_ffi_zc_chacha20_block",
            "rt_ffi_zc_chacha20_hp_mask",
            "rt_ffi_zc_chacha20_xor",
            "rt_ffi_zc_aes128_ecb_ctx_init",
            "rt_ffi_zc_aes128_ecb_ctx_encrypt_block",
            "rt_ffi_zc_aes128_ecb_ctx_hp_mask",
            "rt_ffi_zc_aes128_ecb_ctx_wipe",
            "rt_ffi_zc_aes256_ecb_ctx_init",
            "rt_ffi_zc_aes256_ecb_ctx_encrypt_block",
            "rt_ffi_zc_aes256_ecb_ctx_hp_mask",
            "rt_ffi_zc_aes256_ecb_ctx_wipe",
            "rt_ffi_zc_aes128_gcm_ctx_init",
            "rt_ffi_zc_aes128_gcm_ctx_seal",
            "rt_ffi_zc_aes128_gcm_ctx_open",
            "rt_ffi_zc_aes128_gcm_ctx_open_noclobb",
            "rt_ffi_zc_aes128_gcm_ctx_wipe",
            "rt_ffi_zc_aes256_gcm_ctx_init",
            "rt_ffi_zc_aes256_gcm_ctx_seal",
            "rt_ffi_zc_aes256_gcm_ctx_open",
            "rt_ffi_zc_aes256_gcm_ctx_open_noclobb",
            "rt_ffi_zc_aes256_gcm_ctx_wipe",
            "rt_ffi_zc_hkdf_sha256_extract",
            "rt_ffi_zc_hkdf_sha256_expand",
            "rt_ffi_zc_hkdf_sha256_expand_label",
            "rt_b_secret_slot_aes128_hp_mask5",
            "rt_ffi_read_leb128_to",
            "rt_ffi_read_zigzag_to",
            "rt_ffi_read_zigzag_array",
            "rt_ffi_write_i64_dec",
            "rt_ffi_write_leb128",
            "rt_ffi_write_zigzag",
            "rt_ffi_write_zigzag_from",
            "rt_ffi_write_zigzag_array",
            "rt_ffi_crc32",
            "rt_ffi_crc32c",
            "rt_ffi_find_byte",
            "rt_ffi_write_i32_vec",
            "rt_val_to_i64",
            "rt_val_to_raw_i64",
            "rt_rem_slot",
            "rt_cell_set",
            "rt_sandbox_tick",
            "rt_sb_chk_cap",
            "rt_tail_guard_chk",
            "rt_arena_unwind_to",
            "rt_arena_unwind_to_depth",
            "rt_fma_soft_f64",
            "rt_fma_soft_f32",
            "rt_fmsub_soft_f64",
            "rt_fmsub_soft_f32",
            "rt_fma_soft_v2f64",
            "rt_fma_soft_v4f32",
            "rt_f16_to_f32",
            "rt_f32_to_f16",
            "rt_f16_widen_v",
            "rt_f16_narrow_v",
            "rt_soft_f64_floor",
            "rt_soft_f64_ceil",
            "rt_soft_f64_trunc",
            "rt_soft_f64_round"
        ],
        #{}
    ).

%% Decode an uncounted no-heap-regs `[rbp - 8]` tag `0x5A5A5A00 | (q12 << 4) | q13` into its 8-bit `(q12<<4)|q13`
%% payload (with `q12`/`q13` in `{0, 2..6}`, at least one non-zero and distinct), or `0` for any other immediate.
% -spec xav_amir_nhr_hdr_meta(integer()) -> integer().
xav_amir_nhr_hdr_meta(Imm) ->
    case (not ((Imm bsr 8) =:= 5921370)) of
        true -> 0;
        false ->
            Q12 = ((Imm bsr 4) band 15),
            Q13 = (Imm band 15),
            Ok12 = ((Q12 =:= 0) orelse ((Q12 >= 2) andalso (Q12 =< 6))),
            Ok13 = ((Q13 =:= 0) orelse ((Q13 >= 2) andalso (Q13 =< 6))),
            case (al_truthy(Ok12) andalso
                al_truthy(Ok13) andalso
                ((Q12 > 0) orelse (Q13 > 0)) andalso
                ((Q12 =:= 0) orelse (Q13 =:= 0) orelse (not (Q12 =:= Q13)))) of
                true -> (Imm band 255);
                false -> 0
            end
    end.

%% Leaf rt_* helpers proven by x86-64 disassembly to ONLY write rax(0) on all returning paths (preserve all other GPRs and all XMM0..15).
% -spec xav_rt_rax_only_set() -> xai_str_set().
xav_rt_rax_only_set() ->
    xav_build_set_loop(
        ["rt_b_car", "rt_b_cdr", "rt_b_map_len", "rt_b_string_length", "rt_b_char_code", "rt_sb_chk_cap"],
        #{}
    ).

%% Leaf rt_* helpers proven by x86-64 disassembly to clobber only (rax, rcx, rdx, rsi) and preserve rdi, r8..r11, and XMM0..15.
% -spec xav_rt_cca_preserve_set() -> xai_str_set().
xav_rt_cca_preserve_set() ->
    xav_build_set_loop(["rt_b_char_code_at"], #{}).

%% Audited allowlist of rt_* helpers proven XMM/YMM-clean (zero XMM/YMM writes, zero vzeroupper, zero GC or indirect calls
%% across all returning paths in x86-64 templates). Any rt_* helper NOT listed here or in xav-rt-xmm-partial-map fails
%% closed and clobbers ALL xmm0..15 (65535).
% -spec xav_rt_xmm_preserve_set() -> xai_str_set().
xav_rt_xmm_preserve_set() ->
    xav_build_set_loop(
        [
            "rt_rem_slot",
            "rt_val_to_i64",
            "rt_val_to_raw_i64",
            "rt_slice_chk",
            "rt_sandbox_tick",
            "rt_sb_chk_cap",
            "rt_b_fx_add",
            "rt_b_fx_sub",
            "rt_b_fx_sub_v",
            "rt_b_fx_mul",
            "rt_b_fx_div",
            "rt_b_fx_mod",
            "rt_b_fx_lt",
            "rt_b_fx_gt",
            "rt_b_fx_le",
            "rt_b_fx_ge",
            "rt_b_fx_eq",
            "rt_b_fxand",
            "rt_b_fxor",
            "rt_b_fxxor",
            "rt_b_fxshl",
            "rt_b_fxshr",
            "rt_b_eq",
            "rt_b_car",
            "rt_b_cdr",
            "rt_b_cadr",
            "rt_b_cddr",
            "rt_b_caar",
            "rt_b_cdar",
            "rt_b_nth",
            "rt_b_null",
            "rt_b_not",
            "rt_b_pairp",
            "rt_b_symbolp",
            "rt_b_stringp",
            "rt_b_numberp",
            "rt_b_vecp",
            "rt_b_mapp",
            "rt_b_slicep",
            "rt_b_pidp",
            "rt_b_f64p",
            "rt_b_i64_vecp",
            "rt_b_f64_vecp",
            "rt_b_f32_vecp",
            "rt_b_i32_vecp",
            "rt_b_u8_vecp",
            "rt_b_functionp",
            "rt_b_futurep",
            "rt_b_len",
            "rt_b_length",
            "rt_b_string_length",
            "rt_b_vec_len",
            "rt_b_map_len",
            "rt_b_slice_len",
            "rt_b_i64_vec_len",
            "rt_b_f64_vec_len",
            "rt_b_f32_vec_len",
            "rt_b_i32_vec_len",
            "rt_b_u8_vec_len",
            "rt_b_i32_vec_ref",
            "rt_b_u8_vec_ref",
            "rt_b_u8_vec_u16_at",
            "rt_b_u8_vec_u32_at",
            "rt_b_u8_vec_u56_at",
            "rt_b_u8_vec_sum",
            "rt_b_char_code",
            "rt_b_char_code_at",
            "rt_b_slice_ref",
            "rt_b_symbol_to_string",
            "rt_b_bytes_byte",
            "rt_b_bytes_u32_at",
            "rt_b_bytes_u16_at",
            "rt_b_bytes_u56_at",
            "rt_b_bytes_u16be_at",
            "rt_b_bytes_u32be_at",
            "rt_b_fxmulhi",
            "rt_w1d_val_to_low_u64",
            "rt_b_u64_add_carry",
            "rt_b_u64_sub_borrow",
            "rt_b_u64_eq",
            "rt_b_u64_lt",
            "rt_b_u64_le",
            "rt_b_u64_gt",
            "rt_b_u64_ge",
            "rt_b_i64_bit_raw",
            "rt_b_i64_popcnt",
            "rt_b_i64_ctz",
            "rt_b_i64_clz",
            "rt_w1d_strbuf_writable",
            "rt_b_bytes_write_file",
            "rt_b_make_map",
            "rt_b_map_get_id_sub",
            "rt_b_write_file",
            "rt_b_write_stdout",
            "rt_b_print_str",
            "rt_b_print_err_str",
            "rt_b_error_str",
            "rt_b_append_file",
            "rt_b_write_elf_raw",
            "rt_b_cli_args",
            "rt_b_sys_mkdir",
            "rt_b_sys_rename",
            "rt_b_sys_unlink",
            "rt_b_unix_accept",
            "rt_b_unix_close",
            "rt_b_unix_connect",
            "rt_b_unix_listen",
            "rt_b_unix_write",
            "rt_b_unix_write_bounded",
            "rt_b_proc_write",
            "rt_b_proc_wait"
        ],
        #{}
    ).

%% Audited partial XMM clobber masks for non-vzeroupper rt_* helpers whose x86-64 disassembly touches a bounded
%% subset of XMM registers. Any routine that executes vzeroupper (clobbering upper YMM0..15) is omitted so it
%% fails closed to 65535.
% -spec xav_rt_xmm_partial_map() -> xai_str_int_map().
xav_rt_xmm_partial_map() ->
    _Th1 = #{},
    _Th2 = xav_build_mask_map_loop(["rt_b_string_ref"], 1, _Th1),
    _Th3 = xav_build_mask_map_loop(
        ["rt_cmp", "rt_cmp_i", "rt_b_lt", "rt_b_gt", "rt_b_le", "rt_b_ge", "rt_b_num_eq"],
        3,
        _Th2
    ),
    _Th4 = xav_build_mask_map_loop(
        [
            "rt_b_f64_i64",
            "rt_b_f64_sqrt",
            "rt_b_f64_to_int",
            "rt_b_f64_to_str",
            "rt_b_f64_vec_from_list",
            "rt_b_print",
            "rt_b_print_err",
            "rt_b_at",
            "rt_b_format_sexp"
        ],
        15,
        _Th3
    ),
    _Th5 = xav_build_mask_map_loop(
        [
            "rt_b_f64",
            "rt_b_f64_add",
            "rt_b_f64_sub",
            "rt_b_f64_mul",
            "rt_b_f64_div",
            "rt_b_f64_floor",
            "rt_b_f64_ceil",
            "rt_b_f64_trunc",
            "rt_b_f64_eq",
            "rt_b_f64_lt",
            "rt_b_f64_gt",
            "rt_b_int",
            "rt_b_f64_vec_set",
            "rt_fbip_f64_vec_set"
        ],
        32783,
        _Th4
    ),
    xav_build_mask_map_loop(["rt_b_sha256", "rt_b_hmac_sha256", "rt_b_node_connect"], 32767, _Th5).

%% Tables record passed around: (list strict-noalloc-set rax-only-set cca-set xmm-preserve-set xmm-partial-map)
% -spec xav_make_rt_tables() -> list().
xav_make_rt_tables() ->
    [
        xav_rt_strict_noalloc_set(),
        xav_rt_rax_only_set(),
        xav_rt_cca_preserve_set(),
        xav_rt_xmm_preserve_set(),
        xav_rt_xmm_partial_map()
    ].

%% Fallback k-step walk for legacy list-shaped runtime tables.
% local
% -spec xav_rt_tbl_list(any(), integer(), any()) -> any().
xav_rt_tbl_list(RtTbls, K, Dflt) ->
    case (not (is_list(RtTbls) andalso RtTbls =/= [])) of
        true -> Dflt;
        false -> case (K =< 0) of
            true -> al_car(RtTbls);
            false -> xav_rt_tbl_list(al_cdr(RtTbls), al_wrap((K - 1)), Dflt)
        end
    end.

%% Slot `k` of the runtime tables record (O(1) on vec `tbls`, k-step walk on legacy list `rt-tbls`), or `dflt`.
% -spec xav_rt_tbl(any(), integer(), any()) -> any().
xav_rt_tbl(RtTbls, K, Dflt) ->
    case (is_tuple(RtTbls) andalso element(1, RtTbls) =:= al_vec) of
        true ->
            case ((K >= 0) andalso (K < al_len(RtTbls))) of
                true -> al_at(RtTbls, K);
                false -> Dflt
            end;
        false -> xav_rt_tbl_list(RtTbls, K, Dflt)
    end.

%% Return true if `fn-name` is in `mir-nhr` (O(1) cached slot 18 on per-fn vec `rt-tbls`, else map lookup).
% -spec xav_rt_in_nhr_p(any(), string()) -> boolean().
xav_rt_in_nhr_p(RtTbls, FnName) ->
    case ((is_tuple(RtTbls) andalso element(1, RtTbls) =:= al_vec) andalso (al_len(RtTbls) >= 22)) of
        true -> al_at(RtTbls, 18);
        false ->
            Mnhr = xav_rt_tbl(RtTbls, 5, nil),
            ((not (Mnhr =:= nil orelse Mnhr =:= [])) andalso maps:is_key(FnName, Mnhr))
    end.

%% Return true if `fn-name` is a bound AIR-L `raw-mv` function (O(1) cached slot 19 on per-fn vec `rt-tbls`).
% -spec xav_rt_in_raw_mv_p(any(), string()) -> boolean().
xav_rt_in_raw_mv_p(RtTbls, FnName) ->
    case ((is_tuple(RtTbls) andalso element(1, RtTbls) =:= al_vec) andalso (al_len(RtTbls) >= 22)) of
        true -> al_at(RtTbls, 19);
        false ->
            Rm = xav_rt_tbl(RtTbls, 16, nil),
            ((not (Rm =:= nil orelse Rm =:= [])) andalso maps:is_key(FnName, Rm))
    end.

%% Return true if `fn-name` is in `mir-ipra` (O(1) cached slot 21 on per-fn vec `rt-tbls`).
% -spec xav_rt_in_ipra_p(any(), string()) -> boolean().
xav_rt_in_ipra_p(RtTbls, FnName) ->
    case ((is_tuple(RtTbls) andalso element(1, RtTbls) =:= al_vec) andalso (al_len(RtTbls) >= 22)) of
        true -> al_at(RtTbls, 21);
        false ->
            Mp = xav_rt_tbl(RtTbls, 13, nil),
            ((not (Mp =:= nil orelse Mp =:= [])) andalso maps:is_key(FnName, Mp))
    end.

%% Convert a register index 0..15 into its single-bit 16-bit mask.
% -spec xav_bit(integer()) -> integer().
xav_bit(R) ->
    al_wrap((1 bsl (R band 63))).

%% Normalize a callee label: strip "$u" suffix so xfn_12$u resolves to xfn_12
xav_norm_callee_fn(Lbl) ->
    case (is_list(Lbl) andalso al_truthy(xav_str_ends_with_p(Lbl, "$u"))) of
        true -> al_sub(Lbl, 0, al_wrap((al_len(Lbl) - 2)));
        false -> Lbl
    end.

%% True for an indirect call, a direct user-function call, or a closure dispatcher that runs the callee and
%% forwards its multi-value return registers (rt_b_funcall tail-jumps into rt_call_clo; rt_b_apply into its apply loop).
% -spec xav_mv_user_call_p(any()) -> boolean().
xav_mv_user_call_p(Lbl) ->
    ((Lbl =:= nil orelse Lbl =:= []) orelse
        (Lbl =:= "rt_call_clo") orelse
        (Lbl =:= "rt_b_apply") orelse
        (Lbl =:= "rt_b_funcall") orelse
        (not al_truthy(xav_str_starts_with_p(Lbl, "rt_")))).

%% Returns (values gpr-set-clob gpr-clear-clob xmm-set-clob xmm-clear-clob) for a call target
% -spec xav_call_clobber_masks(any(), any(), xai_str_int_map()) -> {integer(), integer(), integer(), integer()}.
xav_call_clobber_masks(Lbl, RtTbls, FnMvMin) ->
    RaxOnly = case (is_tuple(RtTbls) andalso element(1, RtTbls) =:= al_vec) of
        true -> al_at(RtTbls, 1);
        false -> al_nth(1, RtTbls)
    end,
    CcaSet = case (is_tuple(RtTbls) andalso element(1, RtTbls) =:= al_vec) of
        true -> al_at(RtTbls, 2);
        false -> al_nth(2, RtTbls)
    end,
    XmmPres = case (is_tuple(RtTbls) andalso element(1, RtTbls) =:= al_vec) of
        true -> al_at(RtTbls, 3);
        false -> al_nth(3, RtTbls)
    end,
    XmmPart = case (is_tuple(RtTbls) andalso element(1, RtTbls) =:= al_vec) of
        true -> al_at(RtTbls, 4);
        false -> al_nth(4, RtTbls)
    end,
    case al_truthy(xav_mv_user_call_p(Lbl)) of
        true -> IsF64abi = case is_list(Lbl) of true -> xav_str_ends_with_p(Lbl, "$f64"); false -> nil end,
        Mvn0 = case ((not (Lbl =:= nil orelse Lbl =:= [])) andalso
            (not al_truthy(xav_str_starts_with_p(Lbl, "rt_")))) of
            true -> al_map_get_or(FnMvMin, xav_norm_callee_fn(Lbl), 1);
            false -> 1
        end,
        Mvn = case (Mvn0 > 4) of
            true -> 1;
            false -> Mvn0
        end,
        Gclr = case (Mvn >= 4) of
            true -> 263;
            false -> case (Mvn =:= 3) of
                true -> 7;
                false -> case (Mvn =:= 2) of
                    true -> 5;
                    false -> 1
                end
            end
        end,
        Gset = (4038 band (Gclr bxor 65535)),
        case al_truthy(IsF64abi) of
            true -> {values, 4039, 0, 65534, 1};
            false -> {values, Gset, Gclr, 65535, 0}
        end;
        false -> case (Lbl =:= "rt_apply_tp") of
            true -> {values, 3014, 1025, 65535, 0};
            false -> case (Lbl =:= "rt_x64_wr_slow") of
                true -> {values, 2048, 1024, 0, 0};
                false -> case maps:is_key(Lbl, RaxOnly) of
                    true -> {values, 0, 1, 0, 0};
                    false -> case maps:is_key(Lbl, CcaSet) of
                        true -> {values, 70, 1, 0, 0};
                        false -> case maps:is_key(Lbl, XmmPres) of
                            true -> {values, 4038, 1, 0, 0};
                            false -> case maps:is_key(Lbl, XmmPart) of
                                true -> {values, 4038, 1, maps:get(Lbl, XmmPart, nil), 0};
                                false -> case (xav_amir_vec_scratch_size(Lbl) > 0) of
                                    true -> {values, 4038, 65537, 65535, 0};
                                    false -> {values, 4038, 1, 65535, 0}
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Check that an operand is a valid x86-64 GPR/XMM/YMM register index in 0..15 (an exact fixnum, never an f64).
% -spec xav_reg_ok_p(any()) -> boolean().
xav_reg_ok_p(X) ->
    case al_truthy(fixnump(X)) of true -> ((X >= 0) andalso (X =< 15)); false -> nil end.

%% Check that a displacement or immediate is an exact integer (never an f64) fitting in a signed 32-bit integer.
% -spec xav_i32_ok_p(any()) -> boolean().
xav_i32_ok_p(X) ->
    case al_truthy(fixnump(X)) of
        true ->
            ((X >= -2147483648) andalso (X =< 2147483647));
        false -> nil
    end.

%% Check that a 64-bit immediate is an exact integer (never an f64) within signed/unsigned 64-bit bounds.
% -spec xav_i64_ok_p(any()) -> boolean().
xav_i64_ok_p(X) ->
    (is_number(X) andalso
        (not is_float(X)) andalso
        (X >= -9223372036854775808) andalso
        (X =< 18446744073709551615)).

%% Check exact arity and register/immediate classes for the W13-D numeric MIR forms.
% -spec xav_check_fpx_inst(any(), string(), integer(), integer(), integer()) -> string() | nil.
xav_check_fpx_inst(Ins, FnName, Idx, Op, Alen) ->
    S = xav_i2(Ins),
    U = xav_i3(Ins),
    Ok = case al_truthy(xav_reg_ok_p(xav_i1(Ins))) of
        true ->
            case Op of
                AlCase_1 when AlCase_1 =:= 215; AlCase_1 =:= 216 -> case (Alen =:= 4) of
                    true ->
                        case al_truthy(xav_reg_ok_p(S)) of true -> xav_reg_ok_p(U); false -> nil end;
                    false -> nil
                end;
                220 -> case (Alen =:= 3) of
                    true ->
                        case al_truthy(fixnump(S)) of true -> ((S >= 0) andalso (S =< 255)); false -> nil end;
                    false -> nil
                end;
                AlCase_2 when AlCase_2 =:= 221; AlCase_2 =:= 223 -> case (Alen =:= 4) of
                    true ->
                        case al_truthy(xav_reg_ok_p(S)) of
                            true ->
                                case al_truthy(fixnump(U)) of true -> ((U >= 0) andalso (U =< 255)); false -> nil end;
                            false -> nil
                        end;
                    false -> nil
                end;
                226 -> case (Alen =:= 4) of
                    true ->
                        case al_truthy(xav_reg_ok_p(S)) of
                            true ->
                                case al_truthy(fixnump(U)) of true -> (U =:= 0); false -> nil end;
                            false -> nil
                        end;
                    false -> nil
                end;
                _ -> case (Alen =:= 3) of true -> xav_reg_ok_p(S); false -> nil end
            end;
        false -> nil
    end,
    case al_truthy(Ok) of
        true -> nil;
        false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid numeric SIMD operand in op " ++ al_str(Op))
    end.

%% Check that a branch, call, or RIP-relative label operand is a non-empty string or numeric ID.
% -spec xav_lbl_operand_ok_p(any()) -> boolean().
xav_lbl_operand_ok_p(X) ->
    ((is_list(X) andalso (al_len(X) > 0)) orelse is_number(X)).

%% Analysis 1: validate opcode range 0..139, arity, register/immediate bounds, SIB rsp-index ban, and label targets.
% -spec xav_check_inst_bounds(any(), string(), integer(), #{string() => V}, xai_str_set()) -> any().
xav_check_inst_bounds(Ins, FnName, Idx, LocalLbls, FnEntries) ->
    case (not (is_list(Ins) andalso Ins =/= [])) of
        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": instruction is not a list");
        false ->
            Op = al_car(Ins),
            Alen = xav_list_len(Ins),
            case ((not is_number(Op)) orelse (Op < 0) orelse ((Op > 139) andalso (not (Op =:= 142)))) of
                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": opcode out of range 0..139 (or 142): " ++ al_str(Op));
                false ->
                    case Op of
                        0 -> case (not ((Alen =:= 2) andalso al_truthy(xav_lbl_operand_ok_p(al_nth(1, Ins))))) of
                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": malformed label inst");
                            false ->
                                Lbl = al_nth(1, Ins),
                                case (is_list(Lbl) andalso al_truthy(xav_str_starts_with_p(Lbl, "rt_"))) of
                                    true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden rt_* label definition in user/std IR: " ++ Lbl);
                                    false -> case (is_list(Lbl) andalso
                                        (al_truthy(xav_str_ends_with_p(Lbl, "$u")) orelse
                                            al_truthy(xav_str_ends_with_p(Lbl, "_body")) orelse
                                            al_truthy(xav_str_ends_with_p(Lbl, "_ret")) orelse
                                            al_truthy(xav_is_tg_sublabel_p(Lbl))) andalso
                                        (not ((Lbl =:= FnName) orelse
                                            (Lbl =:= (FnName ++ "$u")) orelse
                                            (Lbl =:= (FnName ++ "_body")) orelse
                                            (Lbl =:= (FnName ++ "_ret")) orelse
                                            al_truthy(xav_str_starts_with_p(Lbl, (FnName ++ "_tg")))))) of
                                        true -> (FnName ++ "@" ++ al_str(Idx) ++ ": foreign sublabel inside " ++ FnName ++ ": " ++ Lbl);
                                        false -> nil
                                    end
                                end
                        end;
                        AlCase_1 when AlCase_1 =:= 1; AlCase_1 =:= 22; AlCase_1 =:= 23; AlCase_1 =:= 24; AlCase_1 =:= 25; AlCase_1 =:= 26; AlCase_1 =:= 27; AlCase_1 =:= 28; AlCase_1 =:= 263; AlCase_1 =:= 29; AlCase_1 =:= 30; AlCase_1 =:= 37; AlCase_1 =:= 56; AlCase_1 =:= 69; AlCase_1 =:= 78; AlCase_1 =:= 79; AlCase_1 =:= 80; AlCase_1 =:= 82; AlCase_1 =:= 83; AlCase_1 =:= 84; AlCase_1 =:= 85; AlCase_1 =:= 86; AlCase_1 =:= 87; AlCase_1 =:= 88; AlCase_1 =:= 89; AlCase_1 =:= 90; AlCase_1 =:= 91; AlCase_1 =:= 92; AlCase_1 =:= 93; AlCase_1 =:= 94; AlCase_1 =:= 99; AlCase_1 =:= 100; AlCase_1 =:= 101; AlCase_1 =:= 102; AlCase_1 =:= 116; AlCase_1 =:= 117; AlCase_1 =:= 118; AlCase_1 =:= 119; AlCase_1 =:= 132; AlCase_1 =:= 133; AlCase_1 =:= 139 -> case ((Alen =:= 3) andalso
                            al_truthy(xav_reg_ok_p(xav_i1(Ins))) andalso
                            al_truthy(xav_reg_ok_p(xav_i2(Ins)))) of
                            true -> nil;
                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid reg-reg operand in op " ++ al_str(Op))
                        end;
                        AlCase_2 when AlCase_2 =:= 2; AlCase_2 =:= 14; AlCase_2 =:= 38; AlCase_2 =:= 81; AlCase_2 =:= 95; AlCase_2 =:= 97; AlCase_2 =:= 106; AlCase_2 =:= 111; AlCase_2 =:= 114; AlCase_2 =:= 121; AlCase_2 =:= 126; AlCase_2 =:= 127; AlCase_2 =:= 134; AlCase_2 =:= 135; AlCase_2 =:= 261 -> case ((Alen =:= 4) andalso
                            al_truthy(xav_reg_ok_p(xav_i1(Ins))) andalso
                            al_truthy(xav_reg_ok_p(xav_i2(Ins))) andalso
                            al_truthy(xav_i32_ok_p(xav_i3(Ins)))) of
                            true -> nil;
                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid reg-mem operand/disp in op " ++ al_str(Op))
                        end;
                        AlCase_3 when AlCase_3 =:= 3; AlCase_3 =:= 39; AlCase_3 =:= 72; AlCase_3 =:= 73; AlCase_3 =:= 74; AlCase_3 =:= 96; AlCase_3 =:= 98; AlCase_3 =:= 107; AlCase_3 =:= 115; AlCase_3 =:= 122; AlCase_3 =:= 128; AlCase_3 =:= 136 -> case ((Alen =:= 4) andalso
                            al_truthy(xav_reg_ok_p(xav_i1(Ins))) andalso
                            al_truthy(xav_i32_ok_p(xav_i2(Ins))) andalso
                            al_truthy(xav_reg_ok_p(xav_i3(Ins)))) of
                            true -> nil;
                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid mem-reg operand/disp in op " ++ al_str(Op))
                        end;
                        4 -> case ((Alen =:= 3) andalso
                            al_truthy(xav_reg_ok_p(xav_i1(Ins))) andalso
                            al_truthy(xav_i64_ok_p(xav_i2(Ins)))) of
                            true -> nil;
                            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid mov-ri operand/imm64")
                        end;
                        AlCase_4 when AlCase_4 =:= 5; AlCase_4 =:= 6 -> case (not ((Alen =:= 3) andalso
                            al_truthy(xav_valid_cc_p(xav_i1(Ins))) andalso
                            al_truthy(xav_lbl_operand_ok_p(xav_i2(Ins))))) of
                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid jcc condition/label in op " ++ al_str(Op));
                            false ->
                                Tgt = xav_i2(Ins),
                                K = xav_lbl_key(Tgt),
                                case (maps:is_key(K, LocalLbls) orelse al_truthy(xav_trap_label_p(Tgt))) of
                                    true -> nil;
                                    false -> (FnName ++ "@" ++ al_str(Idx) ++ ": jcc target neither local nor known trap: " ++ al_str(Tgt))
                                end
                        end;
                        AlCase_5 when AlCase_5 =:= 7; AlCase_5 =:= 8 -> case (not ((Alen =:= 2) andalso al_truthy(xav_lbl_operand_ok_p(xav_i1(Ins))))) of
                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid jmp label in op " ++ al_str(Op));
                            false ->
                                Tgt_1 = xav_i1(Ins),
                                K_1 = xav_lbl_key(Tgt_1),
                                case (maps:is_key(K_1, LocalLbls) orelse
                                    maps:is_key(K_1, FnEntries) orelse
                                    (is_list(Tgt_1) andalso al_truthy(string_eq_at(Tgt_1, 0, "rt_")))) of
                                    true -> nil;
                                    false -> (FnName ++ "@" ++ al_str(Idx) ++ ": jmp target neither local nor valid fn entry/rt_*: " ++ al_str(Tgt_1))
                                end
                        end;
                        9 -> case (not ((Alen =:= 2) andalso al_truthy(xav_lbl_operand_ok_p(xav_i1(Ins))))) of
                            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid call label");
                            false ->
                                Tgt_2 = xav_i1(Ins),
                                K_2 = xav_lbl_key(Tgt_2),
                                case (maps:is_key(K_2, FnEntries) orelse
                                    (is_list(Tgt_2) andalso al_truthy(string_eq_at(Tgt_2, 0, "rt_")))) of
                                    true -> nil;
                                    false -> (FnName ++ "@" ++ al_str(Idx) ++ ": call target not a valid fn entry or rt_* helper: " ++ al_str(Tgt_2))
                                end
                        end;
                        _ -> xav_check_inst_operands(Ins, FnName, Idx, Op, Alen)
                    end
            end
    end.

%% Analysis 1 operand checks for immediate ALU, rip-relative, push/pop, shift/rotate and SIB opcodes.
% local
% -spec xav_check_inst_operands(any(), string(), integer(), any(), integer()) -> any().
xav_check_inst_operands(Ins, FnName, Idx, Op, Alen) ->
    case Op of
        AlCase_1 when AlCase_1 =:= 10; AlCase_1 =:= 11; AlCase_1 =:= 12; AlCase_1 =:= 13; AlCase_1 =:= 31; AlCase_1 =:= 32; AlCase_1 =:= 33; AlCase_1 =:= 70; AlCase_1 =:= 266 -> case ((Alen =:= 3) andalso
            al_truthy(xav_reg_ok_p(xav_i1(Ins))) andalso
            al_truthy(xav_i32_ok_p(xav_i2(Ins)))) of
            true -> nil;
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid alu/gs imm32 operand in op " ++ al_str(Op))
        end;
        AlCase_2 when AlCase_2 =:= 15; AlCase_2 =:= 16 -> case ((Alen =:= 3) andalso
            al_truthy(xav_reg_ok_p(xav_i1(Ins))) andalso
            al_truthy(xav_lbl_operand_ok_p(xav_i2(Ins)))) of
            true -> nil;
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid rip-load operand in op " ++ al_str(Op))
        end;
        17 -> case ((Alen =:= 3) andalso
            al_truthy(xav_lbl_operand_ok_p(xav_i1(Ins))) andalso
            al_truthy(xav_reg_ok_p(xav_i2(Ins)))) of
            true -> nil;
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid mov-ripr operand")
        end;
        AlCase_3 when AlCase_3 =:= 18; AlCase_3 =:= 19; AlCase_3 =:= 57; AlCase_3 =:= 58; AlCase_3 =:= 59; AlCase_3 =:= 60; AlCase_3 =:= 61; AlCase_3 =:= 62; AlCase_3 =:= 63; AlCase_3 =:= 64; AlCase_3 =:= 65; AlCase_3 =:= 66; AlCase_3 =:= 67; AlCase_3 =:= 138; AlCase_3 =:= 207; AlCase_3 =:= 235; AlCase_3 =:= 236; AlCase_3 =:= 238 -> case ((Alen =:= 2) andalso al_truthy(xav_reg_ok_p(xav_i1(Ins)))) of
            true -> nil;
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid unary reg operand in op " ++ al_str(Op))
        end;
        20 -> case ((Alen =:= 2) andalso al_truthy(xav_i32_ok_p(xav_i1(Ins)))) of
            true -> nil;
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid push-i imm32")
        end;
        AlCase_4 when AlCase_4 =:= 21; AlCase_4 =:= 50; AlCase_4 =:= 51; AlCase_4 =:= 52; AlCase_4 =:= 53; AlCase_4 =:= 54; AlCase_4 =:= 55; AlCase_4 =:= 68; AlCase_4 =:= 75; AlCase_4 =:= 103; AlCase_4 =:= 104; AlCase_4 =:= 105; AlCase_4 =:= 227; AlCase_4 =:= 228; AlCase_4 =:= 229; AlCase_4 =:= 230; AlCase_4 =:= 231; AlCase_4 =:= 232; AlCase_4 =:= 233; AlCase_4 =:= 234; AlCase_4 =:= 237; AlCase_4 =:= 243; AlCase_4 =:= 244 -> case (Alen =:= 1) of
            true -> nil;
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": unexpected operands on 0-arg op " ++ al_str(Op))
        end;
        AlCase_5 when AlCase_5 =:= 34; AlCase_5 =:= 35; AlCase_5 =:= 36 -> case ((Alen =:= 3) andalso
            al_truthy(xav_reg_ok_p(xav_i1(Ins))) andalso
            is_number(xav_i2(Ins)) andalso
            (xav_i2(Ins) >= 0) andalso
            (xav_i2(Ins) =< 63)) of
            true -> nil;
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": shift immediate out of 0..63 in op " ++ al_str(Op))
        end;
        137 -> case ((Alen =:= 3) andalso
            al_truthy(xav_reg_ok_p(xav_i1(Ins))) andalso
            is_number(xav_i2(Ins)) andalso
            (xav_i2(Ins) >= 0) andalso
            (xav_i2(Ins) =< 31)) of
            true -> nil;
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": rotate immediate out of 0..31 in op 137")
        end;
        AlCase_6 when AlCase_6 =:= 40; AlCase_6 =:= 42; AlCase_6 =:= 44; AlCase_6 =:= 120 -> case (not ((Alen =:= 4) andalso
            al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
            al_truthy(xav_reg_ok_p(al_nth(2, Ins))) andalso
            al_truthy(xav_reg_ok_p(al_nth(3, Ins))))) of
            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid SIB load regs in op " ++ al_str(Op));
            false -> case (al_nth(3, Ins) =:= 4) of
                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden rsp (reg 4) as SIB index in op " ++ al_str(Op));
                false -> nil
            end
        end;
        AlCase_7 when AlCase_7 =:= 41; AlCase_7 =:= 43; AlCase_7 =:= 45 -> case (not ((Alen =:= 4) andalso
            al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
            al_truthy(xav_reg_ok_p(al_nth(2, Ins))) andalso
            al_truthy(xav_reg_ok_p(al_nth(3, Ins))))) of
            true -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid SIB store regs in op " ++ al_str(Op));
            false -> case (al_nth(2, Ins) =:= 4) of
                true -> (FnName ++ "@" ++ al_str(Idx) ++ ": forbidden rsp (reg 4) as SIB index in op " ++ al_str(Op));
                false -> nil
            end
        end;
        _ -> xav_check_inst_operands_b(Ins, FnName, Idx, Op, Alen)
    end.

%% Analysis 1 operand checks for mov-mi64, data pseudo-ops, gs:/cmov/imul-rri and VEX opcodes; others are unhandled.
% local
% -spec xav_check_inst_operands_b(any(), string(), integer(), any(), integer()) -> any().
xav_check_inst_operands_b(Ins, FnName, Idx, Op, Alen) ->
    case Op of
        142 -> case ((Alen =:= 4) andalso
            al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
            al_truthy(xav_i32_ok_p(al_nth(2, Ins))) andalso
            al_truthy(xav_i32_ok_p(al_nth(3, Ins)))) of
            true -> nil;
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid mov-mi64 operand")
        end;
        46 -> case ((Alen =:= 2) andalso is_number(al_nth(1, Ins))) of
            true -> nil;
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid quad-data")
        end;
        47 -> case ((Alen =:= 2) andalso al_truthy(xav_lbl_operand_ok_p(al_nth(1, Ins)))) of
            true -> nil;
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid quad-label")
        end;
        48 -> case ((Alen =:= 2) andalso
            (is_list(al_nth(1, Ins)) orelse (is_number(al_nth(1, Ins)) andalso (al_nth(1, Ins) >= 0)))) of
            true -> nil;
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid ascii pseudo")
        end;
        49 -> case ((Alen =:= 2) andalso is_number(al_nth(1, Ins)) andalso (al_nth(1, Ins) >= 0)) of
            true -> nil;
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid zero-bytes pseudo")
        end;
        71 -> case ((Alen =:= 3) andalso
            al_truthy(xav_i32_ok_p(al_nth(1, Ins))) andalso
            al_truthy(xav_reg_ok_p(al_nth(2, Ins)))) of
            true -> nil;
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid mov-gsr operand")
        end;
        76 -> case ((Alen =:= 4) andalso
            al_truthy(xav_valid_cc_p(al_nth(1, Ins))) andalso
            al_truthy(xav_reg_ok_p(al_nth(2, Ins))) andalso
            al_truthy(xav_reg_ok_p(al_nth(3, Ins)))) of
            true -> nil;
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid cmovcc operand")
        end;
        77 -> case ((Alen =:= 4) andalso
            al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
            al_truthy(xav_reg_ok_p(al_nth(2, Ins))) andalso
            al_truthy(xav_i32_ok_p(al_nth(3, Ins)))) of
            true -> nil;
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid imul-rri operand")
        end;
        AlCase_1 when AlCase_1 =:= 108; AlCase_1 =:= 109; AlCase_1 =:= 110; AlCase_1 =:= 113; AlCase_1 =:= 123; AlCase_1 =:= 124; AlCase_1 =:= 125; AlCase_1 =:= 129; AlCase_1 =:= 130; AlCase_1 =:= 131 -> case (((Alen =:= 4) orelse
                ((Alen =:= 5) andalso ((Op =:= 110) orelse (Op =:= 125)) andalso (al_nth(4, Ins) =:= 0))) andalso
            al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
            al_truthy(xav_reg_ok_p(al_nth(2, Ins))) andalso
            al_truthy(xav_reg_ok_p(al_nth(3, Ins)))) of
            true -> nil;
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid VEX yyy operand in op " ++ al_str(Op))
        end;
        112 -> case ((Alen =:= 4) andalso
            al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
            al_truthy(xav_reg_ok_p(al_nth(2, Ins))) andalso
            is_number(al_nth(3, Ins)) andalso
            (al_nth(3, Ins) >= 0) andalso
            (al_nth(3, Ins) =< 255)) of
            true -> nil;
            false -> (FnName ++ "@" ++ al_str(Idx) ++ ": invalid vextractf128 operand/imm8")
        end;
        _ -> (FnName ++ "@" ++ al_str(Idx) ++ ": unhandled opcode " ++ al_str(Op))
    end.

%% Recognize param-type-guard sublabel "<fn>_tg<digits>"
% -spec xav_is_tg_sublabel_p(string()) -> boolean().
xav_is_tg_sublabel_p(Lbl) ->
    Pos = string_find(Lbl, "_tg", 0),
    case (Pos < 0) of
        true -> nil;
        false ->
            After = al_wrap((Pos + 3)),
            N = al_len(Lbl),
            case (After < N) of true -> xav_all_digits_p(Lbl, After, N); false -> nil end
    end.

%% Index function instructions into map (idx -> ins), lbl-to-idx map, local-lbls list, block-starts set
%% Return true if an instruction terminates a basic block (branch, jump, ret, jmp-r, or trap call).
% -spec xav_is_term_inst_p(list()) -> boolean().
xav_is_term_inst_p(Ins) ->
    Op = al_car(Ins),
    case (Op =:= 5) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (Op =:= 6) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (Op =:= 7) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case (Op =:= 8) of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    case (Op =:= 21) of
                                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                        _ ->
                                            case (Op =:= 60) of
                                                AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                                _ ->
                                                    case (Op =:= 9) of
                                                        true ->
                                                            case al_pairp(al_cdr(Ins)) of true -> xav_trap_label_p(xav_i1(Ins)); false -> nil end;
                                                        false -> nil
                                                    end
                                            end
                                    end
                            end
                    end
            end
    end.

%% True when MIR instruction `ins` (opcode `op`) can consume unsigned upper bounds: a jump-table dispatch or table
%% address (`lea-rip` of an `xjtbl_*` label, whose loads are bounded), a staged-array call, or a multi-value count store.
% local
% -spec xav_inst_needs_ubnd_p(list(), integer()) -> boolean().
xav_inst_needs_ubnd_p(Ins, Op) ->
    case (Op =:= 60) of
        true -> true;
        false -> case (Op =:= 15) of
            true -> L = xav_i2(Ins),
            case is_list(L) of true -> xav_str_contains_p(L, "xjtbl_"); false -> nil end;
            false -> case (Op =:= 71) of
                true -> (xav_i1(Ins) =:= 216);
                false -> case (((Op =:= 5) orelse (Op =:= 6)) andalso
                    al_pairp(al_cdr(Ins)) andalso
                    al_pairp(al_cdr(al_cdr(Ins)))) of
                    true -> Tgt = xav_i2(Ins),
                    case is_list(Tgt) of
                        true ->
                            case (Tgt =:= "rt_call_clo") of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    case (Tgt =:= "rt_f16_widen_v") of
                                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                        _ ->
                                            xav_rt_variadic_name_p(Tgt)
                                    end
                            end;
                        false -> nil
                    end;
                    false -> case (((Op =:= 7) orelse (Op =:= 8) orelse (Op =:= 9)) andalso al_pairp(al_cdr(Ins))) of
                        true -> Tgt_1 = xav_i1(Ins),
                        case is_list(Tgt_1) of
                            true ->
                                case (Tgt_1 =:= "rt_call_clo") of
                                    AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                    _ ->
                                        case (Tgt_1 =:= "rt_f16_widen_v") of
                                            AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                            _ ->
                                                xav_rt_variadic_name_p(Tgt_1)
                                        end
                                end;
                            false -> nil
                        end;
                        false -> nil
                    end
                end
            end
        end
    end.

%% True when MIR instruction `ins` (opcode `op`) can read `cd.ptr60` or distinguish `'nfx` from `'nfx-nil`
%% (`cmp-ri`, whose `r != 7` edge clears a nil-only `nfx` (xav-nonnil-guard-edge), `and-rr`, non-tag `and-ri`, lock RMW,
%% GPR->XMM, XMM/YMM loads, `mov-ripr`, writable-TC `mov-gsr`, or `'tcb` base load `gs:[0]`).
% local
% -spec xav_inst_needs_ptr60_p(list(), integer()) -> boolean().
xav_inst_needs_ptr60_p(Ins, Op) ->
    case Op of
        AlCase_1 when AlCase_1 =:= 10; AlCase_1 =:= 17; AlCase_1 =:= 26; AlCase_1 =:= 72; AlCase_1 =:= 73; AlCase_1 =:= 74; AlCase_1 =:= 79; AlCase_1 =:= 81; AlCase_1 =:= 92; AlCase_1 =:= 95; AlCase_1 =:= 97; AlCase_1 =:= 106; AlCase_1 =:= 111; AlCase_1 =:= 114; AlCase_1 =:= 121; AlCase_1 =:= 126; AlCase_1 =:= 127; AlCase_1 =:= 134; AlCase_1 =:= 171; AlCase_1 =:= 259 -> true;
        31 -> case al_pairp(al_cdr(Ins)) of
            true ->
                case (not (xav_i1(Ins) =:= 4)) of
                    true ->
                        case al_pairp(al_cdr(al_cdr(Ins))) of
                            true ->
                                begin
                                    Imm = xav_i2(Ins),
                                    (not (is_number(Imm) andalso (Imm >= 0) andalso (Imm =< 7)))
                                end;
                            false -> nil
                        end;
                    false -> nil
                end;
            false -> nil
        end;
        70 -> (al_pairp(al_cdr(Ins)) andalso al_pairp(al_cdr(al_cdr(Ins))) andalso (xav_i2(Ins) =:= 0));
        71 -> case al_pairp(al_cdr(Ins)) of
            true ->
                begin
                    Off = xav_i1(Ins),
                    (is_number(Off) andalso
                        (((Off < 232) andalso (al_wrap((Off + 8)) > 216)) orelse
                            ((Off < 336) andalso (al_wrap((Off + 8)) > 328))))
                end;
            false -> nil
        end;
        _ -> nil
    end.

%% True when MIR instruction `ins` (opcode `op`) reads the closure CFI or fuel state of Section 9d (a static CFI sink):
%% an indirect call or jump, a sandbox fuel store, or a direct transfer to a closure-taking runtime routine
%% (xav-amir-cfi-rt-kind). A function with no such sink and no direct transfer into an r10-reading closure body is
%% verified with fail-closed constant CFI slots (xav-amir-verify-fn), so no CFI word is computed for it.
% local
% -spec xav_inst_needs_cfi_p(list(), integer()) -> boolean().
xav_inst_needs_cfi_p(Ins, Op) ->
    case Op of
        AlCase_1 when AlCase_1 =:= 59; AlCase_1 =:= 60 -> true;
        71 -> (al_pairp(al_cdr(Ins)) andalso (xav_i1(Ins) =:= 328));
        AlCase_2 when AlCase_2 =:= 5; AlCase_2 =:= 6 -> (al_pairp(al_cdr(Ins)) andalso
            al_pairp(al_cdr(al_cdr(Ins))) andalso
            (xav_amir_cfi_rt_kind(xav_i2(Ins)) > 0));
        AlCase_3 when AlCase_3 =:= 7; AlCase_3 =:= 8; AlCase_3 =:= 9 -> (al_pairp(al_cdr(Ins)) andalso (xav_amir_cfi_rt_kind(xav_i1(Ins)) > 0));
        _ -> nil
    end.

%% Single-pass CFG builder: builds flat block-range vector `(cons start end)`, block count, `l2b`, label list, packed
%% need bits (bit 0 = `need-ubnd`, bit 1 = `need-ptr60`, bit 2 = the static CFI sink flag `need-cfi`,
%% xav-inst-needs-cfi-p), the user function entries whose exact address a lea-rip takes (`erefs`) and the
%% `(idx . lbl)` static closure records it takes (`crefs`, xav-sclo-roots), without intermediate
%% `bstarts`/`l2i`/`i2b` sorting.
% -spec xav_index_fn_loop(list(), integer(), integer(), integer(), boolean(), list(), xai_str_int_map(), list(), integer(), list(), list()) -> list().
xav_index_fn_loop(Insts, Idx, CurStart, Nb, PrevTerm, Bacc, L2b, Llist, NfBits, Erefs, Crefs) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true ->
            HasTail = (CurStart < Idx),
            Bacc2 = case al_truthy(HasTail) of
                true -> al_cons(al_cons(CurStart, Idx), Bacc);
                false -> Bacc
            end,
            Nb2 = case al_truthy(HasTail) of
                true -> al_wrap((Nb + 1));
                false -> Nb
            end,
            [
                Idx,
                al_apply(vec, lists:reverse(Bacc2)),
                Nb2,
                L2b,
                lists:reverse(Llist),
                (not ((NfBits band 1) =:= 0)),
                (not ((NfBits band 2) =:= 0)),
                (not ((NfBits band 4) =:= 0)),
                Erefs,
                Crefs
            ];
        false ->
            Ins = al_car(Insts),
            Op = al_car(Ins),
            IsLbl = ((Op =:= 0) andalso al_pairp(al_cdr(Ins))),
            NewBlk = case (Idx > CurStart) of
                true ->
                    case IsLbl of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> PrevTerm end;
                false -> nil
            end,
            Bacc1 = case al_truthy(NewBlk) of
                true -> al_cons(al_cons(CurStart, Idx), Bacc);
                false -> Bacc
            end,
            Nb1 = case al_truthy(NewBlk) of
                true -> al_wrap((Nb + 1));
                false -> Nb
            end,
            Cs1 = case al_truthy(NewBlk) of
                true -> Idx;
                false -> CurStart
            end,
            L2b1 = case al_truthy(IsLbl) of
                true -> al_put(L2b, xav_lbl_key(xav_i1(Ins)), Nb1);
                false -> L2b
            end,
            Llist1 = case al_truthy(IsLbl) of
                true -> al_cons(xav_i1(Ins), Llist);
                false -> Llist
            end,
            TermP = xav_is_term_inst_p(Ins),
            Nf1 = case (((NfBits band 1) =:= 0) andalso al_truthy(xav_inst_needs_ubnd_p(Ins, Op))) of
                true -> (NfBits bor 1);
                false -> NfBits
            end,
            Nf2 = case (((Nf1 band 2) =:= 0) andalso al_truthy(xav_inst_needs_ptr60_p(Ins, Op))) of
                true -> (Nf1 bor 2);
                false -> Nf1
            end,
            Nf3 = case (((Nf2 band 4) =:= 0) andalso al_truthy(xav_inst_needs_cfi_p(Ins, Op))) of
                true -> (Nf2 bor 4);
                false -> Nf2
            end,
            Lrip = ((Op =:= 15) andalso
                al_pairp(al_cdr(Ins)) andalso
                al_pairp(al_cdr(al_cdr(Ins))) andalso
                is_list(xav_i2(Ins))),
            Er1 = case (al_truthy(Lrip) andalso
                (string_find(xav_i2(Ins), "xfn", 0) >= 0) andalso
                (al_truthy(xav_amir_user_ns_p(xav_i2(Ins), "xfn_")) orelse
                    al_truthy(xav_amir_user_ns_p(xav_i2(Ins), "xfn:")))) of
                true -> al_cons(xav_i2(Ins), Erefs);
                false -> Erefs
            end,
            Cr1 = case (al_truthy(Lrip) andalso
                (string_find(xav_i2(Ins), "xclo", 0) >= 0) andalso
                al_truthy(xav_sclo_lbl_p(xav_i2(Ins)))) of
                true -> al_cons(al_cons(Idx, xav_i2(Ins)), Crefs);
                false -> Crefs
            end,
            xav_index_fn_loop(
                al_cdr(Insts),
                al_wrap((Idx + 1)),
                Cs1,
                Nb1,
                TermP,
                Bacc1,
                L2b1,
                Llist1,
                Nf3,
                Er1,
                Cr1
            )
    end.

%% Build O(1) instruction vector, flat block vector, block count, `l2b` map, label list, `need-ubnd`, `need-ptr60`, the
%% static CFI sink flag, the lea-rip user entry references and the lea-rip static closure records (xav-index-fn-loop)
%% in one pass: (n imap bvec nb l2b llist need-ubnd need-ptr60 need-cfi erefs crefs).
% -spec xav_index_fn(list()) -> list().
xav_index_fn(Insts) ->
    Res = xav_index_fn_loop(Insts, 0, 0, 0, nil, nil, #{}, nil, 0, nil, nil),
    [
        al_nth(0, Res),
        al_apply(vec, Insts),
        al_nth(1, Res),
        al_nth(2, Res),
        al_nth(3, Res),
        al_nth(4, Res),
        al_nth(5, Res),
        al_nth(6, Res),
        al_nth(7, Res),
        al_nth(8, Res),
        al_nth(9, Res)
    ].

%% Check if jmp-r at last-idx is a case jump-table dispatch:
%% Pattern: (15 base "...Lctbl_<tid>") followed by (44 dst base idx) followed by (60 dst)
%% Returns jump-table label string or nil
% -spec xav_jtbl_label_at(xai_inst_vec(), integer(), integer(), integer()) -> any().
xav_jtbl_label_at(Imap, StartIdx, LastIdx, DstReg) ->
    case (al_wrap((LastIdx - StartIdx)) < 2) of
        true -> nil;
        false ->
            I1 = al_at(Imap, al_wrap((LastIdx - 1))),
            I2 = al_at(Imap, al_wrap((LastIdx - 2))),
            case ((al_car(I1) =:= 44) andalso
                (xav_i1(I1) =:= DstReg) andalso
                (al_car(I2) =:= 15) andalso
                (xav_i1(I2) =:= xav_i2(I1)) andalso
                is_list(xav_i2(I2)) andalso
                al_truthy(xav_str_contains_p(xav_i2(I2), ".Lctbl_"))) of
                true -> xav_i2(I2);
                false -> nil
            end
    end.

%% Given tlbl = "<pfx>.Lctbl_<tid>", collect all local block IDs matching "<pfx>.Lcta_<tid>_" or "<pfx>.Lctd_<tid>"
% -spec xav_collect_jtbl_succs_loop(list(), string(), string(), xai_str_int_map(), xai_int_list()) -> xai_int_list().
xav_collect_jtbl_succs_loop(Llist, ArmPfx, DefLbl, L2b, Acc) ->
    case (Llist =:= nil orelse Llist =:= []) of
        true -> Acc;
        false ->
            Lbl = al_car(Llist),
            case (is_list(Lbl) andalso (al_truthy(xav_str_starts_with_p(Lbl, ArmPfx)) orelse (Lbl =:= DefLbl))) of
                true ->
                    B = maps:get(xav_lbl_key(Lbl), L2b, nil),
                    xav_collect_jtbl_succs_loop(al_cdr(Llist), ArmPfx, DefLbl, L2b, al_cons(B, Acc));
                false -> xav_collect_jtbl_succs_loop(al_cdr(Llist), ArmPfx, DefLbl, L2b, Acc)
            end
    end.

%% Resolve a case jump-table label (.Lctbl_<tid>) to all matching local arm (.Lcta_) and default (.Lctd_) blocks.
% -spec xav_jtbl_succs(string(), list(), xai_str_int_map()) -> xai_int_list().
xav_jtbl_succs(Tlbl, Llist, L2b) ->
    Pos = string_find(Tlbl, ".Lctbl_", 0),
    Pfx = al_sub(Tlbl, 0, Pos),
    Tid = al_sub(Tlbl, al_wrap((Pos + 7)), al_len(Tlbl)),
    ArmPfx = (Pfx ++ ".Lcta_" ++ Tid ++ "_"),
    DefLbl = (Pfx ++ ".Lctd_" ++ Tid),
    xav_collect_jtbl_succs_loop(Llist, ArmPfx, DefLbl, L2b, nil).

%% Compute successors of block b: (values succs is-jtbl-p fall-err)
%% Rejects any reachable fallthrough off the end of a function (b == nb - 1)!
% -spec xav_block_succs(integer(), integer(), xai_blk_vec(), xai_inst_vec(), list(), xai_str_int_map(), string()) -> any().
xav_block_succs(B, Nb, Bmap, Imap, Llist, L2b, FnName) ->
    Br = al_at(Bmap, B),
    S = al_car(Br),
    E = al_cdr(Br),
    LastIdx = al_wrap((E - 1)),
    Ins = al_at(Imap, LastIdx),
    Op = al_car(Ins),
    HasFall = (al_wrap((B + 1)) < Nb),
    Fall = case al_truthy(HasFall) of
        true -> [al_wrap((B + 1))];
        false -> nil
    end,
    case ((Op =:= 7) orelse (Op =:= 8)) of
        true -> K = xav_lbl_key(xav_i1(Ins)),
        case maps:is_key(K, L2b) of
            true -> {values, [maps:get(K, L2b, nil)], nil, nil};
            false -> {values, nil, nil, nil}
        end;
        false -> case ((Op =:= 5) orelse (Op =:= 6)) of
            true -> case (not al_truthy(HasFall)) of
                true -> {values, nil, nil, (FnName ++ "@" ++ al_str(LastIdx) ++ ": conditional branch falls off end of function without ret/jmp/trap")};
                false ->
                    K_1 = xav_lbl_key(xav_i2(Ins)),
                    case maps:is_key(K_1, L2b) of
                        true -> {values, al_cons(maps:get(K_1, L2b, nil), Fall), nil, nil};
                        false -> {values, Fall, nil, nil}
                    end
            end;
            false -> case (Op =:= 21) of
                true -> {values, nil, nil, nil};
                false -> case (Op =:= 60) of
                    true -> Tlbl = xav_jtbl_label_at(Imap, S, LastIdx, xav_i1(Ins)),
                    case (Tlbl =:= nil orelse Tlbl =:= []) of
                        true -> {values, nil, nil, nil};
                        false ->
                            Js = xav_jtbl_succs(Tlbl, Llist, L2b),
                            case (Js =:= nil orelse Js =:= []) of
                                true -> {values, nil, nil, nil};
                                false -> {values, Js, true, nil}
                            end
                    end;
                    false -> case ((Op =:= 9) andalso al_truthy(xav_trap_label_p(xav_i1(Ins)))) of
                        true -> {values, nil, nil, nil};
                        false -> case (not al_truthy(HasFall)) of
                            true -> {values, nil, nil, (FnName ++ "@" ++ al_str(LastIdx) ++ ": control falls off end of function without ret/jmp/trap")};
                            false -> {values, Fall, nil, nil}
                        end
                    end
                end
            end
        end
    end.

%% Rows `(KEY PRED (add EDGE ...) (remove EDGE ...))`: KEY an AIR-L op or terminator, or `(fn KIND)` for a
%% function-level emission owned by no occurrence; PRED names the backend predicate under which the row applies.
% -spec xav_x64_lower_edges() -> list().
xav_x64_lower_edges() ->
    [
        ["l.sdiv", always, [add, [call, "rt_div_zero"]], [remove]],
        ["l.udiv", always, [add, [call, "rt_div_zero"]], [remove]],
        ["l.srem", always, [add, [call, "rt_div_zero"]], [remove]],
        ["l.urem", always, [add, [call, "rt_div_zero"]], [remove]],
        ["l.alloc", always, [add, [call, "rt_alloc"]], [remove]],
        ["l.alloc.fill", always, [add, [call, "rt_alloc"], [call, "rt_rem_slot"]], [remove]],
        ["l.store.wb", always, [add, [call, "rt_rem_slot"]], [remove]],
        ["h.clo.new", always, [add, [call, "rt_alloc_clo"], [call, "rt_rem_slot"]], [remove]],
        ["call.clo", always, [add, [call, "rt_call_clo"]], [remove]],
        ["h.mv.call", always, [add, [call, "rt_call_clo"]], [remove]],
        ["h.arena.enter", always, [add, [call, "rt_arena_enter"]], [remove]],
        ["h.arena.exit", 'one-value', [add, [call, "rt_arena_exit"]], [remove]],
        ["h.arena.exit", 'multi-value', [add, [call, "rt_arena_exit_mv"]], [remove]],
        ["h.catch.enter", always, [add, [call, "rt_err_catch_depth"]], [remove]],
        ["call.rt", 'rt-in-nursery-1x1', [add], [remove, [call, "rt_w1d_in_nursery"]]],
        [
            "call.rt",
            'rt-vec-writable-1x1',
            [add, [call, "rt_x64_wr_slow"]],
            [remove, [call, "rt_w1d_vec_writable"]]
        ],
        ["call.rt", 'rt-hash-seed-0x1', [add], [remove, [call, "rt_w1d_hash_seed"]]],
        [
            "br",
            'fused-writable-probe',
            [add, [call, "rt_x64_wr_slow"]],
            [remove, [call, "rt_w1d_in_nursery"], [call, "rt_w1d_vec_writable"]]
        ],
        ["tailcall.clo", unguarded, [add, [call, "rt_call_clo"]], [remove]],
        [
            "tailcall.clo",
            guarded,
            [add, [call, "rt_call_clo"], [tail, "rt_tail_guard"], [call, "rt_tail_guard_chk"]],
            [remove]
        ],
        ["tailcall", 'self-unguarded', [add], [remove, [tail, "F"]]],
        ["tailcall", guarded, [add, [addr, "F"], [tail, "rt_tail_guard"]], [remove, [tail, "F"]]],
        ["tailcall.u", 'self-unguarded', [add], [remove, [tail, "F"]]],
        ["tailcall.u", guarded, [add, [addr, "F"], [tail, "rt_tail_guard"]], [remove, [tail, "F"]]],
        ["tailcall.rt", 'self-unguarded', [add], [remove, [tail, "F"]]],
        ["tailcall.rt", guarded, [add, [addr, "F"], [tail, "rt_tail_guard"]], [remove, [tail, "F"]]],
        ["tailcall.rt", variadic, [add, [call, "F"], [call, "rt_tail_guard_chk"]], [remove, [tail, "F"]]],
        ["trap", type, [add, [call, "rt_err_type"]], [remove]],
        ["trap", pair, [add, [call, "rt_err_pair"]], [remove]],
        ["trap", int, [add, [call, "rt_err_not_num"]], [remove]],
        ["trap", i64, [add, [call, "rt_err_i64_val"]], [remove]],
        ["trap", bounds, [add, [call, "rt_prim_oob"]], [remove]],
        ["trap", arity, [add, [call, "rt_err_arity"]], [remove]],
        ["trap", overflow, [add, [call, "rt_err_i64raw_ovf"]], [remove]],
        ["trap", cap, [add, [call, "rt_sb_cap_err"]], [remove]],
        ["trap", stack, [add, [call, "rt_sb_stack_err"]], [remove]],
        ["trap", fuel, [add, [call, "rt_sandbox_fuel_err"]], [remove]],
        ["trap", oom, [add, [call, "rt_gc_oom"]], [remove]],
        ["trap", match_arity, [add, [call, "rt_err_match_arity"]], [remove]],
        ["trap", match_fail, [add, [call, "rt_err_match_fail"]], [remove]],
        ["trap", user, [add, [call, "rt_b_error"], [call, "rt_err_val"]], [remove]],
        ["unreachable", always, [add, [call, "rt_err_type"]], [remove]],
        ["h.catch-ret", 'values-0-1', [add, [tail, "rt_unwind_return"]], [remove]],
        [
            "h.catch-ret",
            'values-n',
            [add, [cjmp, "rt_unwind_return"], [call, "rt_arena_unwind_to"]],
            [remove]
        ],
        [[fn, prologue], 'stack-guard', [add, [cjmp, "rt_sb_stack_err"]], [remove]],
        [[fn, prologue], 'frame-above-i32', [add, [tail, "rt_sb_stack_err"]], [remove]],
        [[fn, prologue], 'sandbox-fuel', [add, [cjmp, "rt_sandbox_fuel_err"]], [remove]],
        [[fn, 'loop-header'], 'sandbox-fuel-frameless', [add, [cjmp, "rt_sandbox_fuel_err"]], [remove]],
        [[fn, 'loop-header'], 'sandbox-fuel-framed', [add, [call, "rt_sandbox_fuel_err"]], [remove]]
    ].

%% Runtime names the x86-64 selectors only compare and never emit as an edge: the syscall name table, the `nogc` /
%% `nhr` / `tco-rt-ok` whitelists, the noreturn-label predicate, the stack-guard matcher, name-prefix tests and the JIT-only init.
% -spec xav_x64_lower_edge_non_edges() -> list().
xav_x64_lower_edge_non_edges() ->
    [
        "rt_sigaction",
        "rt_",
        "rt_err_",
        "rt_arena_",
        "rt_fatal_str",
        "rt_prim_oob_val",
        "rt_map_get_str_range",
        "rt_ffi_memset",
        "rt_equal_bool",
        "rt_b_recv_stash_put",
        "rt_b_map_has_sym_raw",
        "rt_b_map_has_raw",
        "rt_b_map_has",
        "rt_b_map_get_sym_raw",
        "rt_b_map_get_raw",
        "rt_b_map_get_id_sub",
        "rt_b_map_get_str_sub",
        "rt_b_map_get",
        "rt_b_fx_sub",
        "rt_b_fx_mul",
        "rt_b_fx_mod",
        "rt_b_fx_div",
        "rt_b_fx_add",
        "rt_b_equal",
        "rt_b_str_eq",
        "rt_w1d_strbuf_writable",
        "rt_w2s_jit_init_freeze",
        "rt_sha1_blocks_shani",
        "rt_alloc_slow",
        "rt_b_cons",
        "rt_b_vec2"
    ].

%% RW data words the lowering reads RIP-relative (CPU feature flags): data references, never code-item edges.
% -spec xav_x64_lower_edge_data_syms() -> list().
xav_x64_lower_edge_data_syms() ->
    [
        "rt_has_fsgsbase",
        "rt_has_avx2_fma",
        "rt_has_f16c",
        "rt_has_sse41",
        "rt_has_avx512vl_dq",
        "rt_hash_seed"
    ].

%% True for a well-formed edge `(KIND CALLEE)` of the lowering edge table.
% local
% -spec xav_x64_edge_ok_p(any()) -> boolean().
xav_x64_edge_ok_p(E) ->
    ((is_list(E) andalso E =/= []) andalso
        (xav_list_len(E) =:= 2) andalso
        is_list(al_nth(1, E)) andalso
        ((al_car(E) =:= call) orelse
            (al_car(E) =:= tail) orelse
            (al_car(E) =:= cjmp) orelse
            (al_car(E) =:= addr))).

%% True when every element of `es` is a well-formed edge.
% local
% -spec xav_x64_edges_ok_p(any()) -> boolean().
xav_x64_edges_ok_p(Es) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> true;
        false -> case al_truthy(xav_x64_edge_ok_p(al_car(Es))) of
            true -> xav_x64_edges_ok_p(al_cdr(Es));
            false -> nil
        end
    end.

%% First malformed row of the lowering edge table as a diagnostic, or "" when every row is well formed.
% -spec xav_x64_lower_edges_err(list()) -> string().
xav_x64_lower_edges_err(Rows) ->
    case (Rows =:= nil orelse Rows =:= []) of
        true -> "";
        false ->
            R = al_car(Rows),
            case ((is_list(R) andalso R =/= []) andalso
                (xav_list_len(R) =:= 4) andalso
                (is_list(al_nth(0, R)) orelse al_pairp(al_nth(0, R))) andalso
                is_atom(al_nth(1, R)) andalso
                al_pairp(al_nth(2, R)) andalso
                (al_car(al_nth(2, R)) =:= add) andalso
                al_truthy(xav_x64_edges_ok_p(al_cdr(al_nth(2, R)))) andalso
                al_pairp(al_nth(3, R)) andalso
                (al_car(al_nth(3, R)) =:= remove) andalso
                al_truthy(xav_x64_edges_ok_p(al_cdr(al_nth(3, R)))) andalso
                (al_pairp(al_cdr(al_nth(2, R))) orelse al_pairp(al_cdr(al_nth(3, R))))) of
                true -> xav_x64_lower_edges_err(al_cdr(Rows));
                false -> ("malformed x86-64 lowering edge row: " ++ al_str(R))
            end
    end.

%% Callee names of every edge in `es` onto `acc`.
% local
xav_x64_edge_names(Es, Acc) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> Acc;
        false -> xav_x64_edge_names(al_cdr(Es), al_cons(al_nth(1, al_car(Es)), Acc))
    end.

%% Every runtime name the table accounts for (row add / remove callees, non-edges, data symbols), for the static scan.
% -spec xav_x64_lower_edge_names(list(), any()) -> list().
xav_x64_lower_edge_names(Rows, Acc) ->
    case (Rows =:= nil orelse Rows =:= []) of
        true -> append(Acc, xav_x64_lower_edge_non_edges(), xav_x64_lower_edge_data_syms());
        false ->
            xav_x64_lower_edge_names(
                al_cdr(Rows),
                xav_x64_edge_names(
                    al_cdr(al_nth(2, al_car(Rows))),
                    xav_x64_edge_names(al_cdr(al_nth(3, al_car(Rows))), Acc)
                )
            )
    end.

%% Update `om[128]` (incoming `expfix`) and `om[133]` (outgoing TCB extra-arg `pfix` bits `0..51`) on a store to `[x28 + lo..hi)`.
% -spec xav_a64_gc_om_tc_store(list(), integer(), integer(), integer(), integer(), xai_int_int_map()) -> xai_int_int_map().
xav_a64_gc_om_tc_store(Ins, Base, Lo, Hi, Pfix, Om) ->
    case (not ((Base =:= 28) andalso (Lo < 928) andalso (Hi > 512))) of
        true -> Om;
        false ->
            Op = al_car(Ins),
            Om0 = case maps:is_key(128, Om) of
                true -> maps:remove(128, Om);
                false -> Om
            end,
            Cur = al_map_get_or(Om0, 133, 0),
            case (((Op =:= 'str-x') orelse (Op =:= 'stur-x')) andalso
                (Lo >= 512) andalso
                (Lo < 928) andalso
                ((Lo band 7) =:= 0)) of
                true -> Ek = (al_wrap((Lo - 512)) bsr 3),
                Rs = xav_i1(Ins),
                Pf = case (Rs =:= 31) of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        case al_truthy(fixnump(Rs)) of
                            true ->
                                ((Rs >= 0) andalso (Rs < 31) andalso (not ((Pfix band xav_bit(Rs)) =:= 0)));
                            false -> nil
                        end
                end,
                Nv = case al_truthy(Pf) of
                    true -> (Cur bor xav_bit(Ek));
                    false -> (Cur band (xav_bit(Ek) bxor -1))
                end,
                case (Nv =:= 0) of
                    true -> maps:remove(133, Om0);
                    false -> al_put(Om0, 133, Nv)
                end;
                false -> case ((Op =:= 'stp-off') andalso
                    (Lo >= 512) andalso
                    (al_wrap((Lo + 8)) =< 920) andalso
                    ((Lo band 7) =:= 0)) of
                    true -> Ek_1 = (al_wrap((Lo - 512)) bsr 3),
                    R0 = xav_i1(Ins),
                    R1 = xav_i2(Ins),
                    P0 = case (R0 =:= 31) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case al_truthy(fixnump(R0)) of
                                true ->
                                    ((R0 >= 0) andalso (R0 < 31) andalso (not ((Pfix band xav_bit(R0)) =:= 0)));
                                false -> nil
                            end
                    end,
                    P1 = case (R1 =:= 31) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case al_truthy(fixnump(R1)) of
                                true ->
                                    ((R1 >= 0) andalso (R1 < 31) andalso (not ((Pfix band xav_bit(R1)) =:= 0)));
                                false -> nil
                            end
                    end,
                    V0 = case al_truthy(P0) of
                        true -> (Cur bor xav_bit(Ek_1));
                        false -> (Cur band (xav_bit(Ek_1) bxor -1))
                    end,
                    Nv_1 = case al_truthy(P1) of
                        true -> (V0 bor xav_bit(al_wrap((Ek_1 + 1))));
                        false -> (V0 band (xav_bit(al_wrap((Ek_1 + 1))) bxor -1))
                    end,
                    case (Nv_1 =:= 0) of
                        true -> maps:remove(133, Om0);
                        false -> al_put(Om0, 133, Nv_1)
                    end;
                    false -> maps:remove(133, Om0)
                end
            end
    end.

%% Mark every label in `ls` into string set `s`.
% local
% -spec xav_a64_gc_put_strs(list(), xai_str_set()) -> xai_str_set().
xav_a64_gc_put_strs(Ls, S) ->
    case (Ls =:= nil orelse Ls =:= []) of
        true -> S;
        false ->
            xav_a64_gc_put_strs(
                al_cdr(Ls),
                case is_list(al_car(Ls)) of
                    true -> al_put(S, al_car(Ls), true);
                    false -> S
                end
            )
    end.

%% Scan `imap[i..n)` of function `fnm` for address-taken targets (`ataken`), direct call/tail-call edges (`cs`), and non-self callers (`nsc`).
% local
% -spec xav_a64_gc_scan_dco_insts(list(), integer(), integer(), string(), xai_str_int_map(), xai_str_set(), xai_str_set(), list(), xai_str_set()) -> {xai_str_set(), list(), xai_str_set()}.
xav_a64_gc_scan_dco_insts(Imap, I, N, Fnm, L2b, Known, Ataken, Cs, Nsc) ->
    case (I >= N) of
        true -> {values, Ataken, Cs, Nsc};
        false ->
            Ins = al_at(Imap, I),
            Op = al_car(Ins),
            case ((Op =:= 'adr-lbl') orelse (Op =:= 'adr-lbl-add')) of
                true -> Lbl = xav_i2(Ins),
                At1 = case is_list(Lbl) of
                    true -> al_put(Ataken, Lbl, true);
                    false -> Ataken
                end,
                At2 = case al_truthy(xav_sclo_lbl_p(Lbl)) of
                    true -> xav_a64_gc_put_strs(xav_sclo_code_lbls(Lbl), At1);
                    false -> At1
                end,
                xav_a64_gc_scan_dco_insts(Imap, al_wrap((I + 1)), N, Fnm, L2b, Known, At2, Cs, Nsc);
                false -> case (Op =:= bl) of
                    true -> Tgt = xav_i1(Ins),
                    case (is_list(Tgt) andalso maps:is_key(Tgt, Known)) of
                        true ->
                            xav_a64_gc_scan_dco_insts(
                                Imap,
                                al_wrap((I + 1)),
                                N,
                                Fnm,
                                L2b,
                                Known,
                                Ataken,
                                al_cons(Tgt, Cs),
                                case (Tgt =:= Fnm) of
                                    true -> Nsc;
                                    false -> al_put(Nsc, Tgt, true)
                                end
                            );
                        false -> xav_a64_gc_scan_dco_insts(Imap, al_wrap((I + 1)), N, Fnm, L2b, Known, Ataken, Cs, Nsc)
                    end;
                    false -> case (Op =:= b) of
                        true -> Tgt_1 = xav_i1(Ins),
                        case (is_list(Tgt_1) andalso
                            (not maps:is_key(xav_lbl_key(Tgt_1), L2b)) andalso
                            maps:is_key(Tgt_1, Known)) of
                            true ->
                                xav_a64_gc_scan_dco_insts(
                                    Imap,
                                    al_wrap((I + 1)),
                                    N,
                                    Fnm,
                                    L2b,
                                    Known,
                                    Ataken,
                                    al_cons(Tgt_1, Cs),
                                    case (Tgt_1 =:= Fnm) of
                                        true -> Nsc;
                                        false -> al_put(Nsc, Tgt_1, true)
                                    end
                                );
                            false -> xav_a64_gc_scan_dco_insts(Imap, al_wrap((I + 1)), N, Fnm, L2b, Known, Ataken, Cs, Nsc)
                        end;
                        false -> case al_truthy(case Op of
                            AlCase_1 when AlCase_1 =:= bcond; AlCase_1 =:= cbz; AlCase_1 =:= cbnz; AlCase_1 =:= tbz; AlCase_1 =:= tbnz -> true;
                            _ -> nil
                        end) of
                            true -> Tgt_2 = case ((Op =:= tbz) orelse (Op =:= tbnz)) of
                                true -> xav_i3(Ins);
                                false -> xav_i2(Ins)
                            end,
                            ExtP = (is_list(Tgt_2) andalso
                                (not maps:is_key(xav_lbl_key(Tgt_2), L2b)) andalso
                                (not al_truthy(xav_a64_trap_lbl_p(Tgt_2)))),
                            case (al_truthy(ExtP) andalso maps:is_key(Tgt_2, Known)) of
                                true -> xav_a64_gc_scan_dco_insts(
                                    Imap,
                                    al_wrap((I + 1)),
                                    N,
                                    Fnm,
                                    L2b,
                                    Known,
                                    Ataken,
                                    al_cons(Tgt_2, Cs),
                                    case (Tgt_2 =:= Fnm) of
                                        true -> Nsc;
                                        false -> al_put(Nsc, Tgt_2, true)
                                    end
                                );
                                false -> case al_truthy(ExtP) of
                                    true -> xav_a64_gc_scan_dco_insts(
                                        Imap,
                                        al_wrap((I + 1)),
                                        N,
                                        Fnm,
                                        L2b,
                                        Known,
                                        al_put(Ataken, Tgt_2, true),
                                        Cs,
                                        Nsc
                                    );
                                    false -> xav_a64_gc_scan_dco_insts(Imap, al_wrap((I + 1)), N, Fnm, L2b, Known, Ataken, Cs, Nsc)
                                end
                            end;
                            false -> xav_a64_gc_scan_dco_insts(Imap, al_wrap((I + 1)), N, Fnm, L2b, Known, Ataken, Cs, Nsc)
                        end
                    end
                end
            end
    end.

%% Collect `(values air-exp air-wp)` over `fents`: `air-exp` has AIR `export`/`isr`/`acr-preempt` functions; `air-wp`
%% has zero-parameter `xa-cli-main`/`main` whole-program entrypoints.
% local
% -spec xav_a64_gc_air_entry_sets(list(), any(), xai_str_set(), xai_str_set()) -> {xai_str_set(), xai_str_set()}.
xav_a64_gc_air_entry_sets(Fents, Lmod, Aexp, Awp) ->
    case ((Fents =:= nil orelse Fents =:= []) orelse (not (is_list(Lmod) andalso Lmod =/= []))) of
        true -> {values, Aexp, Awp};
        false ->
            Fe = al_car(Fents),
            Mnm = case ((is_list(Fe) andalso Fe =/= []) andalso is_list(al_nth(0, Fe))) of
                true -> al_nth(0, Fe);
                false -> nil
            end,
            Ev = case ((is_list(Fe) andalso Fe =/= []) andalso (xav_list_len(Fe) >= 7)) of
                true -> al_nth(6, Fe);
                false -> nil
            end,
            Anm = case ((is_list(Ev) andalso Ev =/= []) andalso (al_car(Ev) =:= ev)) of
                true -> xav_t2_find_air_fn_tag(Ev);
                false -> nil
            end,
            Afn = case is_list(Anm) of
                true -> xav_t2_find_air_fn(Lmod, Anm);
                false -> case is_list(Mnm) of
                    true -> xav_t2_find_air_fn(Lmod, Mnm);
                    false -> nil
                end
            end,
            B0 = case ((is_list(Afn) andalso Afn =/= []) andalso (xav_list_len(Afn) >= 6)) of
                true -> al_cdr(al_cdr(al_cdr(al_cdr(al_cdr(Afn)))));
                false -> nil
            end,
            Fa = case ((is_list(B0) andalso B0 =/= []) andalso
                al_pairp(al_car(B0)) andalso
                (xav_air_id(al_car(al_car(B0))) =:= "attrs")) of
                true -> al_cdr(al_car(B0));
                false -> nil
            end,
            Exp = case (is_list(Fa) andalso Fa =/= []) of
                true ->
                    case xav_air_list_has_id_p(Fa, "export") of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case xav_air_list_has_id_p(Fa, "isr") of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    xav_air_list_has_id_p(Fa, "acr-preempt")
                            end
                    end;
                false -> nil
            end,
            Wp = case (is_list(Afn) andalso Afn =/= []) of
                true ->
                    case al_null(al_nth(2, Afn)) of
                        true ->
                            begin
                                Fn1 = xav_air_id(al_nth(1, Afn)),
                                ((Fn1 =:= "xa-cli-main") orelse (Fn1 =:= "main"))
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            xav_a64_gc_air_entry_sets(
                al_cdr(Fents),
                Lmod,
                case (is_list(Mnm) andalso al_truthy(Exp)) of
                    true -> al_put(Aexp, Mnm, true);
                    false -> Aexp
                end,
                case (is_list(Mnm) andalso al_truthy(Wp)) of
                    true -> al_put(Awp, Mnm, true);
                    false -> Awp
                end
            )
    end.

%% Forward BFS over direct call graph `edges` (`fn -> list of callees`) returning all functions reachable from `wl`.
% local
% -spec xav_a64_gc_dco_bfs(list(), map(), xai_str_set()) -> xai_str_set().
xav_a64_gc_dco_bfs(Wl, Edges, Vis) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> Vis;
        false -> case maps:is_key(al_car(Wl), Vis) of
            true -> xav_a64_gc_dco_bfs(al_cdr(Wl), Edges, Vis);
            false -> xav_a64_gc_dco_bfs(
                (al_map_get_or(Edges, al_car(Wl), nil) ++ al_cdr(Wl)),
                Edges,
                al_put(Vis, al_car(Wl), true)
            )
        end
    end.

%% Scan all MIR functions in `fents`, building `(values ataken edges nsc)`.
% local
% -spec xav_a64_gc_dco_scan_all(list(), map(), xai_str_set(), xai_str_set(), map(), xai_str_set()) -> {xai_str_set(), map(), xai_str_set()}.
xav_a64_gc_dco_scan_all(Fents, Cfgm, Known, Ataken, Edges, Nsc) ->
    case (Fents =:= nil orelse Fents =:= []) of
        true -> {values, Ataken, Edges, Nsc};
        false ->
            Fe = al_car(Fents),
            Fnm = case ((is_list(Fe) andalso Fe =/= []) andalso is_list(al_nth(0, Fe))) of
                true -> al_nth(0, Fe);
                false -> ""
            end,
            case (Fnm =:= "") of
                true -> xav_a64_gc_dco_scan_all(al_cdr(Fents), Cfgm, Known, Ataken, Edges, Nsc);
                false ->
                    C = al_map_get_or(Cfgm, Fnm, nil),
                    Imap = case (is_list(C) andalso C =/= []) of
                        true -> al_nth(0, C);
                        false -> al_apply(vec, al_nth(4, Fe))
                    end,
                    L2b = case (is_list(C) andalso C =/= []) of
                        true -> al_nth(3, C);
                        false -> al_nth(1, xav_a64_index_loop(al_nth(4, Fe), 0, 0, 0, nil, nil, #{}, #{}))
                    end,
                    {values, At1, Cs1, Nsc1} = xav_a64_gc_scan_dco_insts(Imap, 0, al_len(Imap), Fnm, L2b, Known, Ataken, nil, Nsc),
                    xav_a64_gc_dco_scan_all(
                        al_cdr(Fents),
                        Cfgm,
                        Known,
                        At1,
                        case (is_list(Cs1) andalso Cs1 =/= []) of
                            true -> al_put(Edges, Fnm, Cs1);
                            false -> Edges
                        end,
                        Nsc1
                    )
            end
    end.

%% Collect every callee target appearing in `edges` (`fn -> list of targets`) into `acc`.
% local
% -spec xav_a64_gc_all_called(list(), map(), xai_str_set()) -> xai_str_set().
xav_a64_gc_all_called(Ks, Edges, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false -> xav_a64_gc_all_called(al_cdr(Ks), Edges, xav_a64_gc_put_strs(maps:get(al_car(Ks), Edges, nil), Acc))
    end.

%% Forward BFS over direct call graph `edges` (`fn -> list of callees`) skipping nodes in `blocked`.
% local
% -spec xav_a64_gc_dco_bfs_skip(list(), map(), xai_str_set(), xai_str_set()) -> xai_str_set().
xav_a64_gc_dco_bfs_skip(Wl, Edges, Blocked, Vis) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> Vis;
        false -> case (maps:is_key(al_car(Wl), Vis) orelse maps:is_key(al_car(Wl), Blocked)) of
            true -> xav_a64_gc_dco_bfs_skip(al_cdr(Wl), Edges, Blocked, Vis);
            false -> xav_a64_gc_dco_bfs_skip(
                (al_map_get_or(Edges, al_car(Wl), nil) ++ al_cdr(Wl)),
                Edges,
                Blocked,
                al_put(Vis, al_car(Wl), true)
            )
        end
    end.

%% Collect MIR names in `fents` having zero declared AIR `(fix)` formal parameters (safe `ap = 0` cycle breakers).
% local
% -spec xav_a64_gc_zero_pfix_set(list(), any(), xai_str_set()) -> xai_str_set().
xav_a64_gc_zero_pfix_set(Fents, Lmod, Acc) ->
    case (Fents =:= nil orelse Fents =:= []) of
        true -> Acc;
        false ->
            Fe = al_car(Fents),
            Fnm = case ((is_list(Fe) andalso Fe =/= []) andalso is_list(al_nth(0, Fe))) of
                true -> al_nth(0, Fe);
                false -> ""
            end,
            case (Fnm =:= "") of
                true -> xav_a64_gc_zero_pfix_set(al_cdr(Fents), Lmod, Acc);
                false ->
                    {values, Gm, Em} = xav_a64_gc_entry_pfix(Fe, Lmod),
                    xav_a64_gc_zero_pfix_set(
                        al_cdr(Fents),
                        Lmod,
                        case ((Gm =:= 0) andalso (Em =:= 0)) of
                            true -> al_put(Acc, Fnm, true);
                            false -> Acc
                        end
                    )
            end
    end.

%% Compute `(values roots edges dead0)` over `mir-fns`: `roots` contains every function that may be entered externally
%% (`hard-r`), zero-`(fix)` unreached cycle breakers, and every node remaining on an unrooted cycle (preventing any
%% self-bootstrapping cycle); `dead0` contains non-exported, non-address-taken helpers with zero external callers.
% local
% -spec xav_a64_gc_dco_roots(list(), any(), map(), xai_str_set()) -> {xai_str_set(), map(), xai_str_set()}.
xav_a64_gc_dco_roots(MirFns, Lmod, Cfgm, Known) ->
    {values, Ataken, Edges, Nsc} = xav_a64_gc_dco_scan_all(MirFns, Cfgm, Known, #{}, #{}, #{}),
    {values, Aexp, Awp} = xav_a64_gc_air_entry_sets(MirFns, Lmod, #{}, #{}),
    HardR = xav_list_fold(
        fun(M, K) -> case (al_truthy(xav_env_ext_entry_p(K)) orelse
                (K =:= "main") orelse
                (K =:= "xfn_main") orelse
                (K =:= "_start") orelse
                maps:is_key(K, Ataken) orelse
                maps:is_key(K, Aexp) orelse
                maps:is_key(K, Awp)) of
                true -> al_put(M, K, true);
                false -> M
            end end,
        #{},
        maps:keys(Known)
    ),
    Dead0 = xav_list_fold(
        fun(M_1, K_1) -> case ((not maps:is_key(K_1, HardR)) andalso (not maps:is_key(K_1, Nsc))) of
                true -> al_put(M_1, K_1, true);
                false -> M_1
            end end,
        #{},
        maps:keys(Known)
    ),
    R0 = xav_list_fold(
        fun(M_2, K_2) -> case ((not maps:is_key(K_2, Nsc)) andalso (not maps:is_key(K_2, Dead0))) of
                true -> al_put(M_2, K_2, true);
                false -> M_2
            end end,
        HardR,
        maps:keys(Known)
    ),
    Reach = xav_a64_gc_dco_bfs((maps:keys(R0) ++ maps:keys(Dead0)), Edges, #{}),
    Zpf = xav_a64_gc_zero_pfix_set(MirFns, Lmod, #{}),
    R1 = xav_list_fold(
        fun(M_3, K_3) -> case ((not maps:is_key(K_3, Reach)) andalso
                (not maps:is_key(K_3, Dead0)) andalso
                maps:is_key(K_3, Zpf)) of
                true -> al_put(M_3, K_3, true);
                false -> M_3
            end end,
        R0,
        maps:keys(Known)
    ),
    Reach1 = xav_a64_gc_dco_bfs((maps:keys(R1) ++ maps:keys(Dead0)), Edges, #{}),
    CycR = xav_list_fold(
        fun(M_4, K_4) -> case (maps:is_key(K_4, Reach1) orelse maps:is_key(K_4, Dead0) orelse maps:is_key(K_4, R1)) of
                true -> M_4;
                false -> case maps:is_key(K_4, xav_a64_gc_dco_bfs_skip(al_map_get_or(Edges, K_4, nil), Edges, R1, #{})) of
                    true -> al_put(M_4, K_4, true);
                    false -> M_4
                end
            end end,
        R1,
        maps:keys(Known)
    ),
    Reach2 = xav_a64_gc_dco_bfs((maps:keys(CycR) ++ maps:keys(Dead0)), Edges, #{}),
    Roots = xav_list_fold(
        fun(M_5, K_5) -> case (maps:is_key(K_5, Reach2) orelse maps:is_key(K_5, Dead0)) of
                true -> M_5;
                false -> al_put(M_5, K_5, true)
            end end,
        CycR,
        maps:keys(Known)
    ),
    {values, Roots, Edges, Dead0}.

%% Step block instructions `[i, lim)` starting from converged block in-state `st`, recording direct call sites `cs` and
%% verified closure-init `(L . (k . pfix-p))` observations `co` for `(bl "rt_rem_slot")` indices in `init-m`.
% local
% -spec xav_a64_gc_io_step_blk(list(), integer(), integer(), list(), integer(), xai_str_set(), xai_str_set(), xai_str_int_map(), xai_str_set(), map(), string(), list(), list()) -> {boolean(), list(), boolean(), list(), list()}.
xav_a64_gc_io_step_blk(Imap, I, Lim, St, MetaNgc, Sn, Ln, Lf, Known, InitM, Fnm, Cs, Co) ->
    case (I >= Lim) of
        true -> {values, true, St, nil, Cs, Co};
        false ->
            Ins = al_at(Imap, I),
            Op = al_car(Ins),
            NextBrk = ((al_wrap((I + 1)) < Lim) andalso (al_car(al_at(Imap, al_wrap((I + 1)))) =:= brk)),
            case (Op =:= brk) of
                true -> {values, true, St, true, Cs, Co};
                false -> case ((Op =:= bl) andalso
                    is_list(xav_i1(Ins)) andalso
                    al_truthy(xav_a64_trap_lbl_p(xav_i1(Ins))) andalso
                    al_truthy(NextBrk)) of
                    true -> {values, true, St, true, Cs, Co};
                    false -> Cs1 = case ((Op =:= bl) andalso is_list(xav_i1(Ins)) andalso maps:is_key(xav_i1(Ins), Known)) of
                        true -> al_cons([xav_i1(Ins) | al_cons((al_at(St, 14) band 255), al_map_get_or(al_at(St, 15), 133, 0))], Cs);
                        false -> Cs
                    end,
                    Co1 = case ((Op =:= bl) andalso maps:is_key(I, InitM)) of
                        true ->
                            Lk = maps:get(I, InitM, nil),
                            al_cons([al_car(Lk) | al_cons(al_cdr(Lk), xav_a64_gc_reg_pfix_p(1, al_at(St, 14)))], Co);
                        false -> Co
                    end,
                    {values, Ok, Nst, _Msg} = xav_a64_gc_step_inst(Ins, St, MetaNgc, Sn, Ln, Lf, Fnm, I),
                    case (not al_truthy(Ok)) of
                        true -> {values, nil, Nst, nil, Cs1, Co1};
                        false -> case ((Op =:= bl) andalso
                            is_list(xav_i1(Ins)) andalso
                            (not ((al_map_get_or(Lf, xav_i1(Ins), 0) band 2048) =:= 0))) of
                            true -> {values, true, Nst, true, Cs1, Co1};
                            false -> xav_a64_gc_io_step_blk(
                                Imap,
                                al_wrap((I + 1)),
                                Lim,
                                Nst,
                                MetaNgc,
                                Sn,
                                Ln,
                                Lf,
                                Known,
                                InitM,
                                Fnm,
                                Cs1,
                                Co1
                            )
                        end
                    end
                end
            end
    end.

%% True when `tgt` is a non-returning trap or unwind runtime label (`rt_unwind_return` never returns to the caller).
% local
% -spec xav_a64_gc_noret_lbl_p(any(), xai_str_set()) -> boolean().
xav_a64_gc_noret_lbl_p(Tgt, Noret) ->
    case is_list(Tgt) of
        true ->
            case xav_a64_trap_lbl_p(Tgt) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    ((Tgt =:= "rt_unwind_return") orelse maps:is_key(Tgt, Noret))
            end;
        false -> nil
    end.

%% True when block `bi` in `bmap`/`imap` has no normal return or non-`noret` external tail-exit (pure MIR check).
% local
% -spec xav_a64_gc_blk_noret_p(list(), integer(), integer(), integer(), integer(), xai_str_int_map(), list(), xai_str_set()) -> boolean().
xav_a64_gc_blk_noret_p(Imap, S, E, Bi, Nb, L2b, Jtbls, Noret) ->
    LastI = al_wrap((E - 1)),
    Ins = case (LastI >= S) of
        true -> al_at(Imap, LastI);
        false -> nil
    end,
    Top = case (is_list(Ins) andalso Ins =/= []) of
        true -> al_car(Ins);
        false -> nil
    end,
    case Top of
        ret -> nil;
        brk -> true;
        br -> {values, IsJt, Tlbl, _Jr} = xav_a64_match_jtbl_br(Imap, S, LastI, xav_i1(Ins)),
        case al_truthy(IsJt) of
            true ->
                (is_list(Tlbl) andalso al_pairp(xav_a64_gc_find_jtbl(Jtbls, Tlbl)));
            false -> nil
        end;
        b -> Tgt = xav_i1(Ins),
        case (al_map_get_or(L2b, xav_lbl_key(Tgt), -1) >= 0) of
            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
            _ ->
                xav_a64_gc_noret_lbl_p(Tgt, Noret)
        end;
        AlCase_1 when AlCase_1 =:= bcond; AlCase_1 =:= cbz; AlCase_1 =:= cbnz; AlCase_1 =:= tbz; AlCase_1 =:= tbnz -> Tgt_1 = case ((Top =:= tbz) orelse (Top =:= tbnz)) of
            true -> xav_i3(Ins);
            false -> xav_i2(Ins)
        end,
        case (al_map_get_or(L2b, xav_lbl_key(Tgt_1), -1) >= 0) of
            AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
            _ ->
                xav_a64_gc_noret_lbl_p(Tgt_1, Noret)
        end;
        _ -> (al_wrap((Bi + 1)) < Nb)
    end.

%% True when every block `[bi, nb)` of one MIR function satisfies `xav-a64-gc-blk-noret-p`.
% local
% -spec xav_a64_gc_fn_noret_p(list(), list(), integer(), integer(), xai_str_int_map(), list(), xai_str_set()) -> boolean().
xav_a64_gc_fn_noret_p(Bmap, Imap, Bi, Nb, L2b, Jtbls, Noret) ->
    case (Bi >= Nb) of
        true -> true;
        false -> case al_truthy(xav_a64_gc_blk_noret_p(
            Imap,
            al_car(al_at(Bmap, Bi)),
            al_cdr(al_at(Bmap, Bi)),
            Bi,
            Nb,
            L2b,
            Jtbls,
            Noret
        )) of
            true -> xav_a64_gc_fn_noret_p(Bmap, Imap, al_wrap((Bi + 1)), Nb, L2b, Jtbls, Noret);
            false -> nil
        end
    end.

%% Compute MIR-proven non-returning function set `noret` over `mir-fns` (bounded 4-pass LFP: zero `ret`s, only traps/unwinds).
% local
% -spec xav_a64_gc_noret_set(list(), map(), xai_str_set(), integer()) -> xai_str_set().
xav_a64_gc_noret_set(MirFns, Cfgm, Noret, Rem) ->
    case (Rem =< 0) of
        true -> Noret;
        false ->
            N1 = xav_list_fold(
                fun(M, Fe) -> Fnm = case ((is_list(Fe) andalso Fe =/= []) andalso is_list(al_nth(0, Fe))) of
                        true -> al_nth(0, Fe);
                        false -> ""
                    end,
                    case ((Fnm =:= "") orelse maps:is_key(Fnm, M)) of
                        true -> M;
                        false ->
                            C = al_map_get_or(Cfgm, Fnm, nil),
                            Imap = case (is_list(C) andalso C =/= []) of
                                true -> al_nth(0, C);
                                false -> al_apply(vec, al_nth(4, Fe))
                            end,
                            Ix = case (is_list(C) andalso C =/= []) of
                                true -> nil;
                                false -> xav_a64_index_loop(al_nth(4, Fe), 0, 0, 0, nil, nil, #{}, #{})
                            end,
                            Bmap = case (is_list(C) andalso C =/= []) of
                                true -> al_nth(1, C);
                                false -> al_apply(vec, al_nth(0, Ix))
                            end,
                            L2b = case (is_list(C) andalso C =/= []) of
                                true -> al_nth(3, C);
                                false -> al_nth(1, Ix)
                            end,
                            Jtbls = case (xav_list_len(Fe) >= 6) of
                                true -> al_nth(5, Fe);
                                false -> nil
                            end,
                            case al_truthy(xav_a64_gc_fn_noret_p(Bmap, Imap, 0, al_len(Bmap), L2b, Jtbls, M)) of
                                true -> al_put(M, Fnm, true);
                                false -> M
                            end
                    end end,
                Noret,
                MirFns
            ),
            case (al_len(N1) =:= al_len(Noret)) of
                true -> N1;
                false -> xav_a64_gc_noret_set(MirFns, Cfgm, N1, al_wrap((Rem - 1)))
            end
    end.

%% Refine `st` on the taken edge of a conditional tail-call (`cbz`/`cbnz`/`bcond`) before reading outgoing `pfix` args.
% local
% -spec xav_a64_gc_cond_taken_st(list(), atom(), list()) -> list().
xav_a64_gc_cond_taken_st(St, Top, Ins) ->
    Cfxm = al_at(St, 12),
    Cinv = al_at(St, 13),
    Cc = case (Top =:= bcond) of
        true -> xav_i1(Ins);
        false -> ""
    end,
    EqP = ((Cc =:= "eq") orelse (Cc =:= "e")),
    NeP = (Cc =:= "ne"),
    CcEv = case ((Top =:= bcond) andalso (Cinv =< -4) andalso (Cinv >= -19) andalso (not (Cfxm =:= 0))) of
        true -> xav_a64_nzcv_cc_eval(Cc, al_wrap((-4 - Cinv)));
        false -> -1
    end,
    case ((Top =:= bcond) andalso al_truthy(EqP) andalso (Cinv =:= -1) andalso (not (Cfxm =:= 0))) of
        true -> xav_a64_gc_refine_fx(St, Cfxm);
        false -> case ((Top =:= bcond) andalso al_truthy(NeP) andalso (Cinv =:= -3) andalso (not (Cfxm =:= 0))) of
            true -> xav_a64_gc_refine_fx(St, Cfxm);
            false -> case (CcEv =:= 0) of
                true -> xav_a64_gc_refine_fx(St, Cfxm);
                false -> case (Top =:= cbz) of
                    true -> xav_a64_gc_refine_cbz(St, xav_i1(Ins), Cfxm, Cinv);
                    false -> case ((Top =:= cbnz) andalso
                        al_truthy(fixnump(xav_i1(Ins))) andalso
                        (xav_i1(Ins) >= 0) andalso
                        (xav_i1(Ins) < 31) andalso
                        maps:is_key(al_wrap((750 + xav_i1(Ins))), al_at(St, 15))) of
                        true -> xav_a64_gc_refine_fx(St, maps:get(al_wrap((750 + xav_i1(Ins))), al_at(St, 15), nil));
                        false -> St
                    end
                end
            end
        end
    end.

%% Scan all converged reachable blocks `bis` in `in-m` to compute `(values ok ret-mask call-sites clo-obs)` for one function.
% local
% -spec xav_a64_gc_collect_fn_io(list(), map(), list(), list(), xai_str_int_map(), list(), integer(), xai_str_set(), xai_str_set(), xai_str_int_map(), xai_str_int_map(), xai_str_set(), xai_str_set(), map(), string(), integer(), list(), list()) -> {boolean(), integer(), list(), list()}.
xav_a64_gc_collect_fn_io(Bis, InM, Bmap, Imap, L2b, Jtbls, MetaNgc, Sn, Ln, Lf, Rp, Known, Noret, InitM, Fnm, Rm, Cs, Co) ->
    case (Bis =:= nil orelse Bis =:= []) of
        true -> {values, true, Rm, Cs, Co};
        false ->
            Bi = al_car(Bis),
            St = maps:get(Bi, InM, nil),
            Br = al_at(Bmap, Bi),
            S = al_car(Br),
            E = al_cdr(Br),
            LastI = al_wrap((E - 1)),
            LastIns = case (LastI >= S) of
                true -> al_at(Imap, LastI);
                false -> nil
            end,
            Top = case (is_list(LastIns) andalso LastIns =/= []) of
                true -> al_car(LastIns);
                false -> nil
            end,
            IsTerm = case Top of
                AlCase_1 when AlCase_1 =:= b; AlCase_1 =:= bcond; AlCase_1 =:= cbz; AlCase_1 =:= cbnz; AlCase_1 =:= tbz; AlCase_1 =:= tbnz; AlCase_1 =:= ret; AlCase_1 =:= br; AlCase_1 =:= brk -> true;
                _ -> nil
            end,
            BodyEnd = case al_truthy(IsTerm) of
                true -> LastI;
                false -> E
            end,
            {values, Ok, St1, Dead, Cs1, Co1} = xav_a64_gc_io_step_blk(Imap, S, BodyEnd, St, MetaNgc, Sn, Ln, Lf, Known, InitM, Fnm, Cs, Co),
            case (not al_truthy(Ok)) of
                true -> {values, nil, 0, Cs1, Co1};
                false -> case al_truthy(Dead) of
                    true -> xav_a64_gc_collect_fn_io(
                        al_cdr(Bis),
                        InM,
                        Bmap,
                        Imap,
                        L2b,
                        Jtbls,
                        MetaNgc,
                        Sn,
                        Ln,
                        Lf,
                        Rp,
                        Known,
                        Noret,
                        InitM,
                        Fnm,
                        Rm,
                        Cs1,
                        Co1
                    );
                    false -> case (not al_truthy(IsTerm)) of
                        true -> Rm1 = case (al_wrap((Bi + 1)) < al_len(Bmap)) of
                            true -> Rm;
                            false -> 0
                        end,
                        xav_a64_gc_collect_fn_io(
                            al_cdr(Bis),
                            InM,
                            Bmap,
                            Imap,
                            L2b,
                            Jtbls,
                            MetaNgc,
                            Sn,
                            Ln,
                            Lf,
                            Rp,
                            Known,
                            Noret,
                            InitM,
                            Fnm,
                            Rm1,
                            Cs1,
                            Co1
                        );
                        false -> case (Top =:= ret) of
                            true -> G = (al_at(St1, 14) band 255),
                            X0Nil = (al_map_get_or(al_at(St1, 9), 0, -1) =:= 7),
                            Nf = case ((not ((G band 1) =:= 0)) orelse
                                al_truthy(X0Nil) orelse
                                (al_map_get_or(al_at(St1, 15), 600, 0) =:= 5)) of
                                true -> 512;
                                false -> 0
                            end,
                            Pr = case ((al_map_get_or(al_at(St1, 15), 136, 0) =:= 1) orelse
                                (al_map_get_or(al_at(St1, 15), 137, 0) =:= 1) orelse
                                al_truthy(X0Nil)) of
                                true -> 1024;
                                false -> 0
                            end,
                            Mvc = case (al_map_get_or(al_at(St1, 15), 151, 0) =:= 1) of
                                true -> al_map_get_or(al_at(St1, 15), 150, 0);
                                false -> 0
                            end,
                            Mvd = case (Mvc >= 2) of
                                true -> al_wrap(((G band al_wrap((xav_bit(Mvc) - 2))) bsl 11));
                                false -> 0
                            end,
                            xav_a64_gc_collect_fn_io(
                                al_cdr(Bis),
                                InM,
                                Bmap,
                                Imap,
                                L2b,
                                Jtbls,
                                MetaNgc,
                                Sn,
                                Ln,
                                Lf,
                                Rp,
                                Known,
                                Noret,
                                InitM,
                                Fnm,
                                (Rm band (G bor (Nf bor (Pr bor Mvd)))),
                                Cs1,
                                Co1
                            );
                            false -> case (Top =:= brk) of
                                true -> xav_a64_gc_collect_fn_io(
                                    al_cdr(Bis),
                                    InM,
                                    Bmap,
                                    Imap,
                                    L2b,
                                    Jtbls,
                                    MetaNgc,
                                    Sn,
                                    Ln,
                                    Lf,
                                    Rp,
                                    Known,
                                    Noret,
                                    InitM,
                                    Fnm,
                                    Rm,
                                    Cs1,
                                    Co1
                                );
                                false -> case (Top =:= br) of
                                    true -> {values, IsJt, Tlbl, _Jr} = xav_a64_match_jtbl_br(Imap, S, LastI, xav_i1(LastIns)),
                                    Tgts = case (al_truthy(IsJt) andalso is_list(Tlbl)) of
                                        true -> xav_a64_gc_find_jtbl(Jtbls, Tlbl);
                                        false -> nil
                                    end,
                                    Rm1_1 = case (al_truthy(IsJt) andalso (is_list(Tgts) andalso Tgts =/= [])) of
                                        true -> Rm;
                                        false -> 0
                                    end,
                                    xav_a64_gc_collect_fn_io(
                                        al_cdr(Bis),
                                        InM,
                                        Bmap,
                                        Imap,
                                        L2b,
                                        Jtbls,
                                        MetaNgc,
                                        Sn,
                                        Ln,
                                        Lf,
                                        Rp,
                                        Known,
                                        Noret,
                                        InitM,
                                        Fnm,
                                        Rm1_1,
                                        Cs1,
                                        Co1
                                    );
                                    false -> case (Top =:= b) of
                                        true -> Tgt = xav_i1(LastIns),
                                        Ti = al_map_get_or(L2b, xav_lbl_key(Tgt), -1),
                                        PrS = case (al_map_get_or(al_at(St1, 15), 136, 0) =:= 1) of
                                            true -> 1024;
                                            false -> 0
                                        end,
                                        case (Ti >= 0) of
                                            true -> xav_a64_gc_collect_fn_io(
                                                al_cdr(Bis),
                                                InM,
                                                Bmap,
                                                Imap,
                                                L2b,
                                                Jtbls,
                                                MetaNgc,
                                                Sn,
                                                Ln,
                                                Lf,
                                                Rp,
                                                Known,
                                                Noret,
                                                InitM,
                                                Fnm,
                                                Rm,
                                                Cs1,
                                                Co1
                                            );
                                            false -> case al_truthy(xav_a64_gc_noret_lbl_p(Tgt, Noret)) of
                                                true -> Cs2 = case (is_list(Tgt) andalso maps:is_key(Tgt, Known)) of
                                                    true -> al_cons([Tgt | al_cons((al_at(St1, 14) band 255), al_map_get_or(al_at(St1, 15), 133, 0))], Cs1);
                                                    false -> Cs1
                                                end,
                                                xav_a64_gc_collect_fn_io(
                                                    al_cdr(Bis),
                                                    InM,
                                                    Bmap,
                                                    Imap,
                                                    L2b,
                                                    Jtbls,
                                                    MetaNgc,
                                                    Sn,
                                                    Ln,
                                                    Lf,
                                                    Rp,
                                                    Known,
                                                    Noret,
                                                    InitM,
                                                    Fnm,
                                                    Rm,
                                                    Cs2,
                                                    Co1
                                                );
                                                false -> case (is_list(Tgt) andalso al_truthy(xav_a64_gc_rt_fix_ret_p(Tgt))) of
                                                    true -> xav_a64_gc_collect_fn_io(
                                                        al_cdr(Bis),
                                                        InM,
                                                        Bmap,
                                                        Imap,
                                                        L2b,
                                                        Jtbls,
                                                        MetaNgc,
                                                        Sn,
                                                        Ln,
                                                        Lf,
                                                        Rp,
                                                        Known,
                                                        Noret,
                                                        InitM,
                                                        Fnm,
                                                        (Rm band (513 bor PrS)),
                                                        Cs1,
                                                        Co1
                                                    );
                                                    false -> case ((Tgt =:= "rt_tail_guard") andalso
                                                        maps:is_key(11, al_at(St1, 9)) andalso
                                                        (maps:get(11, al_at(St1, 9), nil) =:= 1)) of
                                                        true -> xav_a64_gc_collect_fn_io(
                                                            al_cdr(Bis),
                                                            InM,
                                                            Bmap,
                                                            Imap,
                                                            L2b,
                                                            Jtbls,
                                                            MetaNgc,
                                                            Sn,
                                                            Ln,
                                                            Lf,
                                                            Rp,
                                                            Known,
                                                            Noret,
                                                            InitM,
                                                            Fnm,
                                                            (Rm band (513 bor PrS)),
                                                            Cs1,
                                                            Co1
                                                        );
                                                        false -> case (is_list(Tgt) andalso maps:is_key(Tgt, Known)) of
                                                            true -> Cs2_1 = al_cons([Tgt | al_cons((al_at(St1, 14) band 255), al_map_get_or(al_at(St1, 15), 133, 0))], Cs1),
                                                            Trp = al_map_get_or(Rp, Tgt, 0),
                                                            PrT = case ((PrS > 0) orelse
                                                                ((not ((Trp band 1024) =:= 0)) andalso
                                                                    (not ((al_map_get_or(al_at(St1, 15), 135, 0) band 1) =:= 0)))) of
                                                                true -> 1024;
                                                                false -> 0
                                                            end,
                                                            xav_a64_gc_collect_fn_io(
                                                                al_cdr(Bis),
                                                                InM,
                                                                Bmap,
                                                                Imap,
                                                                L2b,
                                                                Jtbls,
                                                                MetaNgc,
                                                                Sn,
                                                                Ln,
                                                                Lf,
                                                                Rp,
                                                                Known,
                                                                Noret,
                                                                InitM,
                                                                Fnm,
                                                                (Rm band ((Trp band 520959) bor PrT)),
                                                                Cs2_1,
                                                                Co1
                                                            );
                                                            false -> xav_a64_gc_collect_fn_io(
                                                                al_cdr(Bis),
                                                                InM,
                                                                Bmap,
                                                                Imap,
                                                                L2b,
                                                                Jtbls,
                                                                MetaNgc,
                                                                Sn,
                                                                Ln,
                                                                Lf,
                                                                Rp,
                                                                Known,
                                                                Noret,
                                                                InitM,
                                                                Fnm,
                                                                0,
                                                                Cs1,
                                                                Co1
                                                            )
                                                        end
                                                    end
                                                end
                                            end
                                        end;
                                        false -> Tgt_1 = case ((Top =:= tbz) orelse (Top =:= tbnz)) of
                                            true -> xav_i3(LastIns);
                                            false -> xav_i2(LastIns)
                                        end,
                                        Ti_1 = al_map_get_or(L2b, xav_lbl_key(Tgt_1), -1),
                                        StT = case (Ti_1 >= 0) of
                                            true -> St1;
                                            false -> xav_a64_gc_cond_taken_st(St1, Top, LastIns)
                                        end,
                                        PrS_1 = case (al_map_get_or(al_at(StT, 15), 136, 0) =:= 1) of
                                            true -> 1024;
                                            false -> 0
                                        end,
                                        case ((Ti_1 >= 0) orelse al_truthy(xav_a64_gc_noret_lbl_p(Tgt_1, Noret))) of
                                            true -> Cs2_2 = case ((Ti_1 < 0) andalso is_list(Tgt_1) andalso maps:is_key(Tgt_1, Known)) of
                                                true -> al_cons([Tgt_1 | al_cons((al_at(StT, 14) band 255), al_map_get_or(al_at(StT, 15), 133, 0))], Cs1);
                                                false -> Cs1
                                            end,
                                            xav_a64_gc_collect_fn_io(
                                                al_cdr(Bis),
                                                InM,
                                                Bmap,
                                                Imap,
                                                L2b,
                                                Jtbls,
                                                MetaNgc,
                                                Sn,
                                                Ln,
                                                Lf,
                                                Rp,
                                                Known,
                                                Noret,
                                                InitM,
                                                Fnm,
                                                Rm,
                                                Cs2_2,
                                                Co1
                                            );
                                            false -> case (is_list(Tgt_1) andalso al_truthy(xav_a64_gc_rt_fix_ret_p(Tgt_1))) of
                                                true -> xav_a64_gc_collect_fn_io(
                                                    al_cdr(Bis),
                                                    InM,
                                                    Bmap,
                                                    Imap,
                                                    L2b,
                                                    Jtbls,
                                                    MetaNgc,
                                                    Sn,
                                                    Ln,
                                                    Lf,
                                                    Rp,
                                                    Known,
                                                    Noret,
                                                    InitM,
                                                    Fnm,
                                                    (Rm band (513 bor PrS_1)),
                                                    Cs1,
                                                    Co1
                                                );
                                                false -> case (is_list(Tgt_1) andalso maps:is_key(Tgt_1, Known)) of
                                                    true -> Cs2_3 = al_cons([Tgt_1 | al_cons((al_at(StT, 14) band 255), al_map_get_or(al_at(StT, 15), 133, 0))], Cs1),
                                                    Trp_1 = al_map_get_or(Rp, Tgt_1, 0),
                                                    PrT_1 = case ((PrS_1 > 0) orelse
                                                        ((not ((Trp_1 band 1024) =:= 0)) andalso
                                                            (not ((al_map_get_or(al_at(StT, 15), 135, 0) band 1) =:= 0)))) of
                                                        true -> 1024;
                                                        false -> 0
                                                    end,
                                                    xav_a64_gc_collect_fn_io(
                                                        al_cdr(Bis),
                                                        InM,
                                                        Bmap,
                                                        Imap,
                                                        L2b,
                                                        Jtbls,
                                                        MetaNgc,
                                                        Sn,
                                                        Ln,
                                                        Lf,
                                                        Rp,
                                                        Known,
                                                        Noret,
                                                        InitM,
                                                        Fnm,
                                                        (Rm band ((Trp_1 band 520959) bor PrT_1)),
                                                        Cs2_3,
                                                        Co1
                                                    );
                                                    false -> xav_a64_gc_collect_fn_io(
                                                        al_cdr(Bis),
                                                        InM,
                                                        Bmap,
                                                        Imap,
                                                        L2b,
                                                        Jtbls,
                                                        MetaNgc,
                                                        Sn,
                                                        Ln,
                                                        Lf,
                                                        Rp,
                                                        Known,
                                                        Noret,
                                                        InitM,
                                                        Fnm,
                                                        0,
                                                        Cs1,
                                                        Co1
                                                    )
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

%% Run MIR `pfix` worklist on one function `fe` under current `(ap, rp, cf, lf)`, returning `(values ok ret-mask eg ee cs co)`.
% local
% -spec xav_a64_gc_mir_scan_fn(list(), any(), xai_str_set(), xai_str_set(), xai_str_set(), xai_str_set(), xai_str_int_map(), xai_str_int_map(), map(), xai_str_int_map(), map()) -> {boolean(), integer(), integer(), integer(), list(), list()}.
xav_a64_gc_mir_scan_fn(Fe, Cfg, Known, Noret, Sn, Ln, Lf, Rp, Ap, Cf, InitM) ->
    Fnm = al_nth(0, Fe),
    MetaNgc = al_nth(1, Fe),
    Insts = al_nth(4, Fe),
    Jtbls = case (xav_list_len(Fe) >= 6) of
        true -> al_nth(5, Fe);
        false -> nil
    end,
    Imap = case (is_list(Cfg) andalso Cfg =/= []) of
        true -> al_nth(0, Cfg);
        false -> al_apply(vec, Insts)
    end,
    Ix = case (is_list(Cfg) andalso Cfg =/= []) of
        true -> nil;
        false -> xav_a64_index_loop(Insts, 0, 0, 0, nil, nil, #{}, #{})
    end,
    Bmap = case (is_list(Cfg) andalso Cfg =/= []) of
        true -> al_nth(1, Cfg);
        false -> al_apply(vec, al_nth(0, Ix))
    end,
    L2b = case (is_list(Cfg) andalso Cfg =/= []) of
        true -> al_nth(3, Cfg);
        false -> al_nth(1, Ix)
    end,
    Nb = al_len(Bmap),
    ApE = al_map_get_or(Ap, Fnm, nil),
    Epg = case (is_list(ApE) andalso ApE =/= []) of
        true -> al_car(ApE);
        false -> 0
    end,
    Epe = case (is_list(ApE) andalso ApE =/= []) of
        true -> al_cdr(ApE);
        false -> 0
    end,
    Clom = al_map_get_or(Cf, Fnm, 0),
    {values, Ok, _Msg, InM} = xav_a64_gc_wl(
        [0],
        al_put(#{}, 0, xav_a64_gc_entry_st(Epg, Epe, Clom)),
        Bmap,
        Imap,
        L2b,
        Jtbls,
        MetaNgc,
        Sn,
        Ln,
        Lf,
        Fnm,
        0,
        al_wrap((256 + al_wrap((Nb * 32))))
    ),
    case (not al_truthy(Ok)) of
        true -> {values, nil, 0, 0, 0, nil, nil};
        false ->
            St0 = maps:get(0, InM, nil),
            Eg = (al_at(St0, 14) band 255),
            Ee = al_map_get_or(al_at(St0, 15), 128, 0),
            {values, Ok2, Rm, Cs, Co} = xav_a64_gc_collect_fn_io(
                maps:keys(InM),
                InM,
                Bmap,
                Imap,
                L2b,
                Jtbls,
                MetaNgc,
                Sn,
                Ln,
                Lf,
                Rp,
                Known,
                Noret,
                InitM,
                Fnm,
                521983,
                nil,
                nil
            ),
            {values, Ok2, case al_truthy(Ok2) of
    true -> Rm;
    false -> 0
end, Eg, Ee, Cs, Co}
    end.

%% Merge call-site `(tgt . (cg . ce))` list `cs` into `(values next-ap seen-call)` (narrowing `ap` via `fxand`).
% local
% -spec xav_a64_gc_apply_cs(list(), map(), xai_str_set()) -> {map(), xai_str_set()}.
xav_a64_gc_apply_cs(Cs, Nap, Seen) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> {values, Nap, Seen};
        false ->
            E = al_car(Cs),
            Tgt = al_car(E),
            Cg = al_car(al_cdr(E)),
            Ce = al_cdr(al_cdr(E)),
            case maps:is_key(Tgt, Nap) of
                true ->
                    Cur = maps:get(Tgt, Nap, nil),
                    Ng = (al_car(Cur) band Cg),
                    Ne = (al_cdr(Cur) band Ce),
                    Nap1 = case ((Ng =:= 0) andalso (Ne =:= 0)) of
                        true -> maps:remove(Tgt, Nap);
                        false -> al_put(Nap, Tgt, al_cons(Ng, Ne))
                    end,
                    xav_a64_gc_apply_cs(al_cdr(Cs), Nap1, al_put(Seen, Tgt, true));
                false -> xav_a64_gc_apply_cs(al_cdr(Cs), Nap, Seen)
            end
    end.

%% Drop every callee in `tgts` from `nap` (used fail-closed when a caller fails MIR verification).
% local
% -spec xav_a64_gc_drop_ap_tgts(list(), map()) -> map().
xav_a64_gc_drop_ap_tgts(Tgts, Nap) ->
    case (Tgts =:= nil orelse Tgts =:= []) of
        true -> Nap;
        false ->
            xav_a64_gc_drop_ap_tgts(
                al_cdr(Tgts),
                case maps:is_key(al_car(Tgts), Nap) of
                    true -> maps:remove(al_car(Tgts), Nap);
                    false -> Nap
                end
            )
    end.

%% True when any callee in `tgts` currently has an entry in `ap`.
% local
% -spec xav_a64_gc_calls_ap_p(list(), map()) -> boolean().
xav_a64_gc_calls_ap_p(Tgts, Ap) ->
    case (Tgts =:= nil orelse Tgts =:= []) of
        true -> nil;
        false -> case maps:is_key(al_car(Tgts), Ap) of
            true -> true;
            false -> xav_a64_gc_calls_ap_p(al_cdr(Tgts), Ap)
        end
    end.

%% Merge fixvec flags (`fvx`, bit 8) with MIR-verified return-summary map `rp` (bits 0..7, 9, 10, 12..18) into combined `lf` map.
% local
% -spec xav_a64_gc_combine_lf(xai_str_int_map(), xai_str_int_map()) -> xai_str_int_map().
xav_a64_gc_combine_lf(Rp, Fvx) ->
    al_map_fold(fun(M, K, V) -> al_put(M, K, (al_map_get_or(M, K, 0) bor (V band 521983))) end, Fvx, Rp).

%% Merge closure-init `(L . (k . pfix-p))` observations `co` into `(values next-cf cseen)`.
% local
% -spec xav_a64_gc_apply_co(list(), xai_str_int_map(), xai_str_int_map()) -> {xai_str_int_map(), xai_str_int_map()}.
xav_a64_gc_apply_co(Co, Ncf, Cseen) ->
    case (Co =:= nil orelse Co =:= []) of
        true -> {values, Ncf, Cseen};
        false ->
            E = al_car(Co),
            Tgt = al_car(E),
            K = al_car(al_cdr(E)),
            Pf = al_cdr(al_cdr(E)),
            Bit = xav_bit(K),
            case (not maps:is_key(Tgt, Ncf)) of
                true -> xav_a64_gc_apply_co(al_cdr(Co), Ncf, Cseen);
                false -> case al_truthy(Pf) of
                    true -> xav_a64_gc_apply_co(al_cdr(Co), Ncf, al_put(Cseen, Tgt, (al_map_get_or(Cseen, Tgt, 0) bor Bit)));
                    false -> Nv = (maps:get(Tgt, Ncf, nil) band (Bit bxor -1)),
                    xav_a64_gc_apply_co(
                        al_cdr(Co),
                        case (Nv =:= 0) of
                            true -> maps:remove(Tgt, Ncf);
                            false -> al_put(Ncf, Tgt, Nv)
                        end,
                        Cseen
                    )
                end
            end
    end.

%% Drop every closure in `ls` from `ncf` (fail-closed when an allocating function fails MIR verification).
% local
% -spec xav_a64_gc_drop_cf(list(), xai_str_int_map()) -> xai_str_int_map().
xav_a64_gc_drop_cf(Ls, Ncf) ->
    case (Ls =:= nil orelse Ls =:= []) of
        true -> Ncf;
        false ->
            xav_a64_gc_drop_cf(
                al_cdr(Ls),
                case maps:is_key(al_car(Ls), Ncf) of
                    true -> maps:remove(al_car(Ls), Ncf);
                    false -> Ncf
                end
            )
    end.

%% True when any name in `ls` currently has an entry in `xai-str-int-map` `m`.
% local
% -spec xav_a64_gc_any_in_im_p(list(), xai_str_int_map()) -> boolean().
xav_a64_gc_any_in_im_p(Ls, M) ->
    case (Ls =:= nil orelse Ls =:= []) of
        true -> nil;
        false -> case maps:is_key(al_car(Ls), M) of
            true -> true;
            false -> xav_a64_gc_any_in_im_p(al_cdr(Ls), M)
        end
    end.

%% Scan backward up to `rem` straight-line instructions before `(bl "rt_alloc_clo")` at `i` for `(adr-lbl 0 L)` and `(movz 2 n 0)`.
% local
% -spec xav_a64_gc_clo_pre(list(), integer(), integer(), string() | nil, integer(), boolean(), boolean()) -> {string() | nil, integer(), integer()}.
xav_a64_gc_clo_pre(Imap, I, Rem, Flbl, Nc, W0, W2) ->
    case ((I < 0) orelse (Rem =< 0) orelse (is_list(Flbl) andalso (Nc > 0))) of
        true -> {values, Flbl, Nc, -1};
        false ->
            Ins = al_at(Imap, I),
            Op = al_car(Ins),
            case al_truthy(case Op of
                AlCase_1 when AlCase_1 =:= lbl; AlCase_1 =:= b; AlCase_1 =:= bcond; AlCase_1 =:= cbz; AlCase_1 =:= cbnz; AlCase_1 =:= tbz; AlCase_1 =:= tbnz; AlCase_1 =:= bl; AlCase_1 =:= blr; AlCase_1 =:= br; AlCase_1 =:= ret; AlCase_1 =:= brk -> true;
                _ -> nil
            end) of
                true -> {values, Flbl, Nc, -1};
                false ->
                    Wm = xav_a64_gpr_write_mask(Ins),
                    GotL = ((not al_truthy(W0)) andalso
                        (Flbl =:= nil orelse Flbl =:= []) andalso
                        (Op =:= 'adr-lbl') andalso
                        (xav_i1(Ins) =:= 0) andalso
                        is_list(xav_i2(Ins))),
                    GotN = case (not al_truthy(W2)) of
                        true ->
                            case (Nc =< 0) of
                                true ->
                                    case (Op =:= movz) of
                                        true ->
                                            case (xav_i1(Ins) =:= 2) of
                                                true ->
                                                    case (xav_i3(Ins) =:= 0) of
                                                        true ->
                                                            case al_truthy(fixnump(xav_i2(Ins))) of
                                                                true ->
                                                                    ((xav_i2(Ins) >= 1) andalso (xav_i2(Ins) =< 52));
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
                    case al_truthy(GotL) of
                        true ->
                            case (Nc > 0) of
                                true -> {values, xav_i2(Ins), Nc, I};
                                false ->
                                    {values, Fl2, Nc2, _I2} = xav_a64_gc_clo_pre(
                                        Imap,
                                        al_wrap((I - 1)),
                                        al_wrap((Rem - 1)),
                                        xav_i2(Ins),
                                        Nc,
                                        true,
                                        case W2 of
                                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                            _ ->
                                                (not ((Wm band 4) =:= 0))
                                        end
                                    ),
                                    {values, Fl2, Nc2, I}
                            end;
                        false ->
                            xav_a64_gc_clo_pre(
                                Imap,
                                al_wrap((I - 1)),
                                al_wrap((Rem - 1)),
                                Flbl,
                                case al_truthy(GotN) of
                                    true -> xav_i2(Ins);
                                    false -> Nc
                                end,
                                case W0 of
                                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                    _ ->
                                        (not ((Wm band 1) =:= 0))
                                end,
                                case W2 of
                                    AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                    _ ->
                                        (not ((Wm band 4) =:= 0))
                                end
                            )
                    end
            end
    end.

%% Match `ncaps` straight-line `(bl "rt_rem_slot")` capture-init blocks for closure `flbl` starting at `p`, recording `cidx -> (flbl . k)`.
% local
% -spec xav_a64_gc_clo_match_slots(list(), integer(), integer(), integer(), integer(), string(), integer(), map()) -> {boolean(), map(), integer()}.
xav_a64_gc_clo_match_slots(Imap, N, P, K, Ncaps, Flbl, Coff, Im) ->
    case (K >= Ncaps) of
        true -> {values, true, Im, P};
        false -> case (P >= N) of
            true -> {values, nil, Im, P};
            false -> Want = al_wrap((36 + al_wrap((8 * K)))),
            I0 = al_at(Imap, P),
            P1 = case ((al_car(I0) =:= 'ldur-x') andalso
                (xav_i1(I0) =:= 0) andalso
                (xav_i2(I0) =:= 29) andalso
                (xav_i3(I0) =:= Coff)) of
                true -> al_wrap((P + 1));
                false -> case ((al_wrap((P + 1)) < N) andalso
                    (al_car(I0) =:= 'sub-i') andalso
                    al_truthy(member(xav_i1(I0), [0, 17])) andalso
                    (xav_i2(I0) =:= 29) andalso
                    (xav_i3(I0) =:= al_wrap((0 - Coff))) andalso
                    (al_at(Imap, al_wrap((P + 1))) =:= ['ldr-x', 0, xav_i1(I0), 0])) of
                    true -> al_wrap((P + 2));
                    false -> case (K =:= 0) of
                        true -> P;
                        false -> -1
                    end
                end
            end,
            P2 = case ((P1 < 0) orelse (P1 >= N)) of
                true -> -1;
                false -> case (al_at(Imap, P1) =:= ['add-i', 0, 0, Want]) of
                    true -> al_wrap((P1 + 1));
                    false -> case ((al_wrap((P1 + 1)) < N) andalso
                        (al_at(Imap, P1) =:= [movz, 17, Want, 0]) andalso
                        (al_at(Imap, al_wrap((P1 + 1))) =:= ['add-r', 0, 0, 17])) of
                        true -> al_wrap((P1 + 2));
                        false -> -1
                    end
                end
            end,
            P3 = case ((P2 < 0) orelse (P2 >= N)) of
                true -> -1;
                false -> case al_truthy(begin
                    Ins2 = al_at(Imap, P2),
                    case al_truthy(member(al_car(Ins2), ['ldur-x', 'ldr-x', 'mov-rr', movz, movn])) of
                        true ->
                            (xav_i1(Ins2) =:= 1);
                        false -> nil
                    end
                end) of
                    true -> al_wrap((P2 + 1));
                    false -> case ((al_wrap((P2 + 1)) < N) andalso
                        (al_car(al_at(Imap, P2)) =:= 'sub-i') andalso
                        al_truthy(member(xav_i1(al_at(Imap, P2)), [1, 17])) andalso
                        (xav_i2(al_at(Imap, P2)) =:= 29) andalso
                        (al_at(Imap, al_wrap((P2 + 1))) =:= ['ldr-x', 1, xav_i1(al_at(Imap, P2)), 0])) of
                        true -> al_wrap((P2 + 2));
                        false -> -1
                    end
                end
            end,
            case ((P3 >= 0) andalso (P3 < N) andalso (al_at(Imap, P3) =:= [bl, "rt_rem_slot"])) of
                true ->
                    xav_a64_gc_clo_match_slots(
                        Imap,
                        N,
                        al_wrap((P3 + 1)),
                        al_wrap((K + 1)),
                        Ncaps,
                        Flbl,
                        Coff,
                        al_put(Im, P3, al_cons(Flbl, K))
                    );
                false -> {values, nil, Im, P}
            end
        end
    end.

%% Match spill of fresh closure `x0` to `[x29 + coff]` right after `(bl "rt_alloc_clo")` at `i` and its `ncaps` init slots.
% local
% -spec xav_a64_gc_clo_match_after(list(), integer(), integer(), string(), integer(), map()) -> {boolean(), map(), integer()}.
xav_a64_gc_clo_match_after(Imap, N, I, Flbl, Ncaps, Im) ->
    P = al_wrap((I + 1)),
    case (P >= N) of
        true -> {values, nil, Im, P};
        false -> case al_truthy(begin
            Ins = al_at(Imap, P),
            case ((al_car(Ins) =:= 'stur-x') orelse (al_car(Ins) =:= 'str-x')) of
                true ->
                    case (xav_i1(Ins) =:= 0) of
                        true ->
                            case (xav_i2(Ins) =:= 29) of
                                true ->
                                    case al_truthy(fixnump(xav_i3(Ins))) of true -> (xav_i3(Ins) < 0); false -> nil end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
        end) of
            true -> xav_a64_gc_clo_match_slots(Imap, N, al_wrap((P + 1)), 0, Ncaps, Flbl, xav_i3(al_at(Imap, P)), Im);
            false -> case ((al_wrap((P + 1)) < N) andalso
                (al_car(al_at(Imap, P)) =:= 'sub-i') andalso
                (xav_i1(al_at(Imap, P)) =:= 17) andalso
                (xav_i2(al_at(Imap, P)) =:= 29) andalso
                al_truthy(fixnump(xav_i3(al_at(Imap, P)))) andalso
                (xav_i3(al_at(Imap, P)) > 0) andalso
                (al_at(Imap, al_wrap((P + 1))) =:= ['str-x', 0, 17, 0])) of
                true -> xav_a64_gc_clo_match_slots(
                    Imap,
                    N,
                    al_wrap((P + 2)),
                    0,
                    Ncaps,
                    Flbl,
                    al_wrap((0 - xav_i3(al_at(Imap, P)))),
                    Im
                );
                false -> {values, nil, Im, P}
            end
        end
    end.

%% True when non-init `(bl "rt_rem_slot")` at `i` writes to a non-tag-4 slot (preceded within 4 straight-line insts by `add-i 0 _ off` with `(off & 7) != 4`).
% local
% -spec xav_a64_gc_rem_nonclo_p(list(), integer(), integer()) -> boolean().
xav_a64_gc_rem_nonclo_p(Imap, I, Rem) ->
    case ((I < 0) orelse (Rem =< 0)) of
        true -> nil;
        false ->
            Ins = al_at(Imap, I),
            Op = al_car(Ins),
            case al_truthy(case Op of
                AlCase_1 when AlCase_1 =:= lbl; AlCase_1 =:= b; AlCase_1 =:= bcond; AlCase_1 =:= cbz; AlCase_1 =:= cbnz; AlCase_1 =:= tbz; AlCase_1 =:= tbnz; AlCase_1 =:= bl; AlCase_1 =:= blr; AlCase_1 =:= br; AlCase_1 =:= ret; AlCase_1 =:= brk -> true;
                _ -> nil
            end) of
                true -> nil;
                false -> case ((Op =:= 'add-i') andalso (xav_i1(Ins) =:= 0) andalso al_truthy(fixnump(xav_i3(Ins)))) of
                    true -> (not ((xav_i3(Ins) band 7) =:= 4));
                    false -> case (not ((xav_a64_gpr_write_mask(Ins) band 1) =:= 0)) of
                        true -> nil;
                        false -> xav_a64_gc_rem_nonclo_p(Imap, al_wrap((I - 1)), al_wrap((Rem - 1)))
                    end
                end
            end
    end.

%% Scan `imap[i..n)` of one MIR function for closure allocations, verified `rt_rem_slot` inits, and any potential closure mutation.
% local
% -spec xav_a64_gc_clo_scan_insts(list(), integer(), integer(), xai_str_set(), xai_str_int_map(), boolean(), xai_str_int_map(), xai_str_set(), map(), map(), list()) -> {boolean(), xai_str_int_map(), xai_str_set(), map(), list()}.
xav_a64_gc_clo_scan_insts(Imap, I, N, Known, L2b, OkMut, Cands, Bad, Im, Aok, Cl) ->
    case ((not al_truthy(OkMut)) orelse (I >= N)) of
        true -> {values, OkMut, Cands, Bad, Im, Cl};
        false ->
            Ins = al_at(Imap, I),
            Op = al_car(Ins),
            case ((Op =:= bl) andalso (xav_i1(Ins) =:= "rt_alloc_clo")) of
                true -> {values, Flbl, Nc, Lidx} = xav_a64_gc_clo_pre(Imap, al_wrap((I - 1)), 5, nil, 0, nil, nil),
                case (is_list(Flbl) andalso maps:is_key(Flbl, Known) andalso (Nc > 0) andalso (Lidx >= 0)) of
                    true ->
                        {values, Mok, Im1, Pnext} = xav_a64_gc_clo_match_after(Imap, N, I, Flbl, Nc, Im),
                        Prev = al_map_get_or(Cands, Flbl, -1),
                        Good = case al_truthy(Mok) of true -> ((Prev < 0) orelse (Prev =:= Nc)); false -> nil end,
                        xav_a64_gc_clo_scan_insts(
                            Imap,
                            case al_truthy(Good) of
                                true -> Pnext;
                                false -> al_wrap((I + 1))
                            end,
                            N,
                            Known,
                            L2b,
                            OkMut,
                            case al_truthy(Good) of
                                true -> al_put(Cands, Flbl, Nc);
                                false -> Cands
                            end,
                            case al_truthy(Good) of
                                true -> Bad;
                                false -> al_put(Bad, Flbl, true)
                            end,
                            case al_truthy(Good) of
                                true -> Im1;
                                false -> Im
                            end,
                            case al_truthy(Good) of
                                true -> al_put(Aok, Lidx, true);
                                false -> Aok
                            end,
                            case al_truthy(Good) of
                                true -> al_cons(Flbl, Cl);
                                false -> Cl
                            end
                        );
                    false ->
                        xav_a64_gc_clo_scan_insts(
                            Imap,
                            al_wrap((I + 1)),
                            N,
                            Known,
                            L2b,
                            OkMut,
                            Cands,
                            case is_list(Flbl) of
                                true -> al_put(Bad, Flbl, true);
                                false -> Bad
                            end,
                            Im,
                            Aok,
                            Cl
                        )
                end;
                false -> case ((Op =:= bl) andalso (xav_i1(Ins) =:= "rt_rem_slot") andalso (not maps:is_key(I, Im))) of
                    true -> xav_a64_gc_clo_scan_insts(
                        Imap,
                        al_wrap((I + 1)),
                        N,
                        Known,
                        L2b,
                        xav_a64_gc_rem_nonclo_p(Imap, al_wrap((I - 1)), 4),
                        Cands,
                        Bad,
                        Im,
                        Aok,
                        Cl
                    );
                    false -> case ((Op =:= bl) orelse (Op =:= b)) of
                        true -> Tgt = xav_i1(Ins),
                        xav_a64_gc_clo_scan_insts(
                            Imap,
                            al_wrap((I + 1)),
                            N,
                            Known,
                            L2b,
                            OkMut,
                            Cands,
                            case (is_list(Tgt) andalso
                                maps:is_key(Tgt, Known) andalso
                                ((Op =:= bl) orelse (not maps:is_key(xav_lbl_key(Tgt), L2b)))) of
                                true -> al_put(Bad, Tgt, true);
                                false -> Bad
                            end,
                            Im,
                            Aok,
                            Cl
                        );
                        false -> case al_truthy(case Op of
                            AlCase_1 when AlCase_1 =:= bcond; AlCase_1 =:= cbz; AlCase_1 =:= cbnz; AlCase_1 =:= tbz; AlCase_1 =:= tbnz -> true;
                            _ -> nil
                        end) of
                            true -> Tgt_1 = case ((Op =:= tbz) orelse (Op =:= tbnz)) of
                                true -> xav_i3(Ins);
                                false -> xav_i2(Ins)
                            end,
                            xav_a64_gc_clo_scan_insts(
                                Imap,
                                al_wrap((I + 1)),
                                N,
                                Known,
                                L2b,
                                OkMut,
                                Cands,
                                case (is_list(Tgt_1) andalso
                                    maps:is_key(Tgt_1, Known) andalso
                                    (not maps:is_key(xav_lbl_key(Tgt_1), L2b))) of
                                    true -> al_put(Bad, Tgt_1, true);
                                    false -> Bad
                                end,
                                Im,
                                Aok,
                                Cl
                            );
                            false -> case ((Op =:= 'adr-lbl') orelse (Op =:= 'adr-lbl-add')) of
                                true -> Lbl = xav_i2(Ins),
                                Bad1 = case al_truthy(xav_sclo_lbl_p(Lbl)) of
                                    true -> xav_a64_gc_put_strs(xav_sclo_code_lbls(Lbl), Bad);
                                    false -> Bad
                                end,
                                Bad2 = case (is_list(Lbl) andalso
                                    maps:is_key(Lbl, Known) andalso
                                    (not maps:is_key(I, Aok)) andalso
                                    (not ((Op =:= 'adr-lbl') andalso
                                        (xav_i1(Ins) =:= 0) andalso
                                        al_truthy(xav_a64_gc_clo_adr_ahead_p(Imap, al_wrap((I + 1)), N, 5))))) of
                                    true -> al_put(Bad1, Lbl, true);
                                    false -> Bad1
                                end,
                                xav_a64_gc_clo_scan_insts(Imap, al_wrap((I + 1)), N, Known, L2b, OkMut, Cands, Bad2, Im, Aok, Cl);
                                false -> {values, IsSt, Base, Lo, Hi} = xav_a64_store_span(Ins),
                                StBad = case al_truthy(IsSt) of
                                    true ->
                                        case al_truthy(member(Op, ['stur-x', 'str-x', 'stp-off'])) of
                                            true ->
                                                ((not (Base =:= 28)) andalso
                                                    (not (Base =:= 29)) andalso
                                                    (not (Base =:= 31)) andalso
                                                    (Lo >= 36) andalso
                                                    (((Lo band 7) =:= 4) orelse
                                                        ((al_wrap((Hi - Lo)) > 8) andalso ((al_wrap((Lo + 8)) band 7) =:= 4))));
                                            false -> nil
                                        end;
                                    false -> nil
                                end,
                                xav_a64_gc_clo_scan_insts(
                                    Imap,
                                    al_wrap((I + 1)),
                                    N,
                                    Known,
                                    L2b,
                                    case al_truthy(OkMut) of true -> (not al_truthy(StBad)); false -> nil end,
                                    Cands,
                                    Bad,
                                    Im,
                                    Aok,
                                    Cl
                                )
                            end
                        end
                    end
                end
            end
    end.

%% True when `(bl "rt_alloc_clo")` follows `(adr-lbl 0 L)` within `rem` straight-line instructions without overwriting `x0`.
% local
% -spec xav_a64_gc_clo_adr_ahead_p(list(), integer(), integer(), integer()) -> boolean().
xav_a64_gc_clo_adr_ahead_p(Imap, I, N, Rem) ->
    case ((I >= N) orelse (Rem =< 0)) of
        true -> nil;
        false ->
            Ins = al_at(Imap, I),
            Op = al_car(Ins),
            case ((Op =:= bl) andalso (xav_i1(Ins) =:= "rt_alloc_clo")) of
                true -> true;
                false -> case al_truthy(case Op of
                    AlCase_1 when AlCase_1 =:= lbl; AlCase_1 =:= b; AlCase_1 =:= bcond; AlCase_1 =:= cbz; AlCase_1 =:= cbnz; AlCase_1 =:= tbz; AlCase_1 =:= tbnz; AlCase_1 =:= bl; AlCase_1 =:= blr; AlCase_1 =:= br; AlCase_1 =:= ret; AlCase_1 =:= brk -> true;
                    _ -> nil
                end) of
                    true -> nil;
                    false -> case (not ((xav_a64_gpr_write_mask(Ins) band 1) =:= 0)) of
                        true -> nil;
                        false -> xav_a64_gc_clo_adr_ahead_p(Imap, al_wrap((I + 1)), N, al_wrap((Rem - 1)))
                    end
                end
            end
    end.

%% Scan all MIR functions for eligible immutable closures, returning `(values cf0 init-all clo-by)`.
% local
% -spec xav_a64_gc_clo_scan_all(list(), map(), xai_str_set(), boolean(), xai_str_int_map(), xai_str_set(), map(), map()) -> {boolean(), xai_str_int_map(), xai_str_set(), map(), map()}.
xav_a64_gc_clo_scan_all(Fents, Cfgm, Known, OkMut, Cands, Bad, InitAll, CloBy) ->
    case ((not al_truthy(OkMut)) orelse (Fents =:= nil orelse Fents =:= [])) of
        true -> {values, OkMut, Cands, Bad, InitAll, CloBy};
        false ->
            Fe = al_car(Fents),
            Fnm = case ((is_list(Fe) andalso Fe =/= []) andalso is_list(al_nth(0, Fe))) of
                true -> al_nth(0, Fe);
                false -> ""
            end,
            case (Fnm =:= "") of
                true -> xav_a64_gc_clo_scan_all(al_cdr(Fents), Cfgm, Known, OkMut, Cands, Bad, InitAll, CloBy);
                false ->
                    C = al_map_get_or(Cfgm, Fnm, nil),
                    Imap = case (is_list(C) andalso C =/= []) of
                        true -> al_nth(0, C);
                        false -> al_apply(vec, al_nth(4, Fe))
                    end,
                    L2b = case (is_list(C) andalso C =/= []) of
                        true -> al_nth(3, C);
                        false -> al_nth(1, xav_a64_index_loop(al_nth(4, Fe), 0, 0, 0, nil, nil, #{}, #{}))
                    end,
                    {values, Om1, C1, B1, Im1, Cl1} = xav_a64_gc_clo_scan_insts(Imap, 0, al_len(Imap), Known, L2b, OkMut, Cands, Bad, #{}, #{}, nil),
                    xav_a64_gc_clo_scan_all(
                        al_cdr(Fents),
                        Cfgm,
                        Known,
                        Om1,
                        C1,
                        B1,
                        case (al_len(Im1) > 0) of
                            true -> al_put(InitAll, Fnm, Im1);
                            false -> InitAll
                        end,
                        case (is_list(Cl1) andalso Cl1 =/= []) of
                            true -> al_put(CloBy, Fnm, Cl1);
                            false -> CloBy
                        end
                    )
            end
    end.

%% Build `(values cf0 init-all clo-by)` over `mir-fns` (fail-closed empty maps if any potential closure mutation exists).
% local
% -spec xav_a64_gc_clo_scan_mod(list(), any(), map(), xai_str_set()) -> {xai_str_int_map(), map(), map()}.
xav_a64_gc_clo_scan_mod(MirFns, Lmod, Cfgm, Known) ->
    {values, Aexp, Awp} = xav_a64_gc_air_entry_sets(MirFns, Lmod, #{}, #{}),
    {values, OkMut, Cands, Bad, InitAll, CloBy} = xav_a64_gc_clo_scan_all(MirFns, Cfgm, Known, true, #{}, #{}, #{}, #{}),
    case ((not al_truthy(OkMut)) orelse (al_len(Cands) =:= 0)) of
        true -> {values, #{}, #{}, #{}};
        false ->
            Cf0 = al_map_fold(fun(M, K, Nc) -> case (maps:is_key(K, Bad) orelse
        al_truthy(xav_env_ext_entry_p(K)) orelse
        (K =:= "main") orelse
        (K =:= "xfn_main") orelse
        (K =:= "_start") orelse
        maps:is_key(K, Aexp) orelse
        maps:is_key(K, Awp)) of
        true -> M;
        false -> al_put(M, K, al_wrap((xav_bit(Nc) - 1)))
    end end, #{}, Cands),
            {values, Cf0, InitAll, CloBy}
    end.

%% One MIR-GFP pass over `fents`, narrowing `ap` (formal params), `rp` (return bits), and `cf` (closure capture slots).
% local
% -spec xav_a64_gc_mir_gfp_pass(list(), map(), map(), xai_str_set(), xai_str_set(), xai_str_set(), xai_str_set(), xai_str_int_map(), map(), map(), map(), xai_str_int_map(), xai_str_int_map(), map(), xai_str_int_map(), xai_str_int_map(), xai_str_set(), xai_str_int_map()) -> {map(), xai_str_int_map(), xai_str_int_map(), xai_str_set(), xai_str_int_map()}.
xav_a64_gc_mir_gfp_pass(Fents, Cfgm, Edges, Known, Noret, Sn, Ln, Lf, InitAll, CloBy, Ap, Rp, Cf, Nap, Nrp, Ncf, Seen, Cseen) ->
    case (Fents =:= nil orelse Fents =:= []) of
        true -> {values, Nap, Nrp, Ncf, Seen, Cseen};
        false ->
            Fe = al_car(Fents),
            Fnm = case ((is_list(Fe) andalso Fe =/= []) andalso is_list(al_nth(0, Fe))) of
                true -> al_nth(0, Fe);
                false -> ""
            end,
            OldRp = al_map_get_or(Rp, Fnm, 0),
            Tgts = al_map_get_or(Edges, Fnm, nil),
            ClTgts = al_map_get_or(CloBy, Fnm, nil),
            Need = case (OldRp > 0) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case maps:is_key(Fnm, Ap) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case maps:is_key(Fnm, Cf) of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    case xav_a64_gc_calls_ap_p(Tgts, Ap) of
                                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                        _ ->
                                            xav_a64_gc_any_in_im_p(ClTgts, Cf)
                                    end
                            end
                    end
            end,
            case ((Fnm =:= "") orelse (not al_truthy(Need))) of
                true ->
                    xav_a64_gc_mir_gfp_pass(
                        al_cdr(Fents),
                        Cfgm,
                        Edges,
                        Known,
                        Noret,
                        Sn,
                        Ln,
                        Lf,
                        InitAll,
                        CloBy,
                        Ap,
                        Rp,
                        Cf,
                        Nap,
                        Nrp,
                        Ncf,
                        Seen,
                        Cseen
                    );
                false ->
                    {values, Ok, Rm, Eg, Ee, Cs, Co} = xav_a64_gc_mir_scan_fn(
                        Fe,
                        al_map_get_or(Cfgm, Fnm, nil),
                        Known,
                        Noret,
                        Sn,
                        Ln,
                        Lf,
                        Rp,
                        Ap,
                        Cf,
                        al_map_get_or(InitAll, Fnm, #{})
                    ),
                    case (not al_truthy(Ok)) of
                        true ->
                            xav_a64_gc_mir_gfp_pass(
                                al_cdr(Fents),
                                Cfgm,
                                Edges,
                                Known,
                                Noret,
                                Sn,
                                Ln,
                                Lf,
                                InitAll,
                                CloBy,
                                Ap,
                                Rp,
                                Cf,
                                xav_a64_gc_drop_ap_tgts(
                                    Tgts,
                                    case maps:is_key(Fnm, Nap) of
                                        true -> maps:remove(Fnm, Nap);
                                        false -> Nap
                                    end
                                ),
                                Nrp,
                                xav_a64_gc_drop_cf(
                                    ClTgts,
                                    case maps:is_key(Fnm, Ncf) of
                                        true -> maps:remove(Fnm, Ncf);
                                        false -> Ncf
                                    end
                                ),
                                Seen,
                                Cseen
                            );
                        false ->
                            Nm = (OldRp band Rm),
                            Nrp1 = case (Nm > 0) of
                                true -> al_put(Nrp, Fnm, Nm);
                                false -> Nrp
                            end,
                            Nap0 = case maps:is_key(Fnm, Nap) of
                                true ->
                                    Cur = maps:get(Fnm, Nap, nil),
                                    Ng = (al_car(Cur) band Eg),
                                    Ne = (al_cdr(Cur) band Ee),
                                    case ((Ng =:= 0) andalso (Ne =:= 0)) of
                                        true -> maps:remove(Fnm, Nap);
                                        false -> al_put(Nap, Fnm, al_cons(Ng, Ne))
                                    end;
                                false -> Nap
                            end,
                            {values, Nap1, Seen1} = xav_a64_gc_apply_cs(Cs, Nap0, Seen),
                            {values, Ncf1, Cseen1} = xav_a64_gc_apply_co(Co, Ncf, Cseen),
                            xav_a64_gc_mir_gfp_pass(
                                al_cdr(Fents),
                                Cfgm,
                                Edges,
                                Known,
                                Noret,
                                Sn,
                                Ln,
                                Lf,
                                InitAll,
                                CloBy,
                                Ap,
                                Rp,
                                Cf,
                                Nap1,
                                Nrp1,
                                Ncf1,
                                Seen1,
                                Cseen1
                            )
                    end
            end
    end.

%% True when two `(gpr . ex)` `ap` maps are identical (zero `map-keys` sort).
% local
% -spec xav_a64_gc_ap_eq_p(map(), map()) -> boolean().
xav_a64_gc_ap_eq_p(A, B) ->
    case (al_len(A) =:= al_len(B)) of
        true ->
            al_map_fold(fun(Ok, K, Va) -> case al_truthy(Ok) of
        true ->
            case maps:is_key(K, B) of
                true ->
                    begin
                        Vb = maps:get(K, B, nil),
                        ((al_car(Va) =:= al_car(Vb)) andalso (al_cdr(Va) =:= al_cdr(Vb)))
                    end;
                false -> nil
            end;
        false -> nil
    end end, true, A);
        false -> nil
    end.

%% True when two `xai-str-int-map` return-mask maps are identical (zero `map-keys` sort).
% local
% -spec xav_a64_gc_rp_eq_p(xai_str_int_map(), xai_str_int_map()) -> boolean().
xav_a64_gc_rp_eq_p(A, B) ->
    case (al_len(A) =:= al_len(B)) of
        true ->
            al_map_fold(fun(Ok, K, Va) -> case al_truthy(Ok) of
        true ->
            (maps:is_key(K, B) andalso (Va =:= maps:get(K, B, nil)));
        false -> nil
    end end, true, A);
        false -> nil
    end.

%% Push `k` onto worklist `wl` when not already queued in `inq`.
% local
% -spec xav_a64_gc_wl_push1(string(), list(), xai_str_set()) -> {list(), xai_str_set()}.
xav_a64_gc_wl_push1(K, Wl, Inq) ->
    case ((K =:= "") orelse maps:is_key(K, Inq)) of
        true -> {values, Wl, Inq};
        false -> {values, al_cons(K, Wl), al_put(Inq, K, true)}
    end.

%% Push every name in `xs` onto worklist `wl` when not already queued in `inq`.
% local
% -spec xav_a64_gc_wl_push(list(), list(), xai_str_set()) -> {list(), xai_str_set()}.
xav_a64_gc_wl_push(Xs, Wl, Inq) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> {values, Wl, Inq};
        false ->
            {values, W1, Q1} = xav_a64_gc_wl_push1(al_car(Xs), Wl, Inq),
            xav_a64_gc_wl_push(al_cdr(Xs), W1, Q1)
    end.

%% Narrow `ap` by call-site list `cs`, enqueuing every callee whose `(gpr . ex)` mask shrank.
% local
% -spec xav_a64_gc_apply_cs_wl(list(), map(), list(), xai_str_set()) -> {map(), list(), xai_str_set()}.
xav_a64_gc_apply_cs_wl(Cs, Ap, Wl, Inq) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> {values, Ap, Wl, Inq};
        false ->
            E = al_car(Cs),
            Tgt = al_car(E),
            Cg = al_car(al_cdr(E)),
            Ce = al_cdr(al_cdr(E)),
            case (not maps:is_key(Tgt, Ap)) of
                true -> xav_a64_gc_apply_cs_wl(al_cdr(Cs), Ap, Wl, Inq);
                false ->
                    Cur = maps:get(Tgt, Ap, nil),
                    Ng = (al_car(Cur) band Cg),
                    Ne = (al_cdr(Cur) band Ce),
                    case ((Ng =:= al_car(Cur)) andalso (Ne =:= al_cdr(Cur))) of
                        true -> xav_a64_gc_apply_cs_wl(al_cdr(Cs), Ap, Wl, Inq);
                        false ->
                            Ap1 = case ((Ng =:= 0) andalso (Ne =:= 0)) of
                                true -> maps:remove(Tgt, Ap);
                                false -> al_put(Ap, Tgt, al_cons(Ng, Ne))
                            end,
                            {values, W1, Q1} = xav_a64_gc_wl_push1(Tgt, Wl, Inq),
                            xav_a64_gc_apply_cs_wl(al_cdr(Cs), Ap1, W1, Q1)
                    end
            end
    end.

%% Narrow `cf` by closure-init `(L . (k . pfix-p))` list `co`, enqueuing every closure whose capture mask shrank.
% local
% -spec xav_a64_gc_apply_co_wl(list(), xai_str_int_map(), list(), xai_str_set()) -> {xai_str_int_map(), list(), xai_str_set()}.
xav_a64_gc_apply_co_wl(Co, Cf, Wl, Inq) ->
    case (Co =:= nil orelse Co =:= []) of
        true -> {values, Cf, Wl, Inq};
        false ->
            E = al_car(Co),
            Tgt = al_car(E),
            K = al_car(al_cdr(E)),
            Pf = al_cdr(al_cdr(E)),
            case (al_truthy(Pf) orelse (not maps:is_key(Tgt, Cf))) of
                true -> xav_a64_gc_apply_co_wl(al_cdr(Co), Cf, Wl, Inq);
                false ->
                    Cur = maps:get(Tgt, Cf, nil),
                    Nv = (Cur band (xav_bit(K) bxor -1)),
                    case (Nv =:= Cur) of
                        true -> xav_a64_gc_apply_co_wl(al_cdr(Co), Cf, Wl, Inq);
                        false ->
                            Cf1 = case (Nv =:= 0) of
                                true -> maps:remove(Tgt, Cf);
                                false -> al_put(Cf, Tgt, Nv)
                            end,
                            {values, W1, Q1} = xav_a64_gc_wl_push1(Tgt, Wl, Inq),
                            xav_a64_gc_apply_co_wl(al_cdr(Co), Cf1, W1, Q1)
                    end
            end
    end.

%% Fail-closed drop of `tgts` from `ap`, enqueuing every target that was actually removed.
% local
% -spec xav_a64_gc_drop_ap_wl(list(), map(), list(), xai_str_set()) -> {map(), list(), xai_str_set()}.
xav_a64_gc_drop_ap_wl(Tgts, Ap, Wl, Inq) ->
    case (Tgts =:= nil orelse Tgts =:= []) of
        true -> {values, Ap, Wl, Inq};
        false ->
            T1 = al_car(Tgts),
            case (not maps:is_key(T1, Ap)) of
                true -> xav_a64_gc_drop_ap_wl(al_cdr(Tgts), Ap, Wl, Inq);
                false ->
                    {values, W1, Q1} = xav_a64_gc_wl_push1(T1, Wl, Inq),
                    xav_a64_gc_drop_ap_wl(al_cdr(Tgts), maps:remove(T1, Ap), W1, Q1)
            end
    end.

%% Fail-closed drop of `tgts` from `cf`, enqueuing every closure that was actually removed.
% local
% -spec xav_a64_gc_drop_cf_wl(list(), xai_str_int_map(), list(), xai_str_set()) -> {xai_str_int_map(), list(), xai_str_set()}.
xav_a64_gc_drop_cf_wl(Tgts, Cf, Wl, Inq) ->
    case (Tgts =:= nil orelse Tgts =:= []) of
        true -> {values, Cf, Wl, Inq};
        false ->
            T1 = al_car(Tgts),
            case (not maps:is_key(T1, Cf)) of
                true -> xav_a64_gc_drop_cf_wl(al_cdr(Tgts), Cf, Wl, Inq);
                false ->
                    {values, W1, Q1} = xav_a64_gc_wl_push1(T1, Wl, Inq),
                    xav_a64_gc_drop_cf_wl(al_cdr(Tgts), maps:remove(T1, Cf), W1, Q1)
            end
    end.

%% Seed worklist `(wl . inq)` with functions affected by round-0 shrinkage in `(ap, rp, cf)` via `rev` caller edges.
% local
% -spec xav_a64_gc_diff_wl(map(), map(), xai_str_int_map(), xai_str_int_map(), xai_str_int_map(), xai_str_int_map(), map()) -> {list(), xai_str_set()}.
xav_a64_gc_diff_wl(Ap, Nap, Rp, Nrp, Cf, Ncf, Rev) ->
    P1 = al_map_fold(fun(St, K, Va) -> Vb = al_map_get_or(Nap, K, nil),
    case ((is_list(Vb) andalso Vb =/= []) andalso
        (al_car(Va) =:= al_car(Vb)) andalso
        (al_cdr(Va) =:= al_cdr(Vb))) of
        true -> St;
        false -> case maps:is_key(K, al_cdr(St)) of
            true -> St;
            false -> al_cons(al_cons(K, al_car(St)), al_put(al_cdr(St), K, true))
        end
    end end, al_cons(nil, #{}), Ap),
    P2 = al_map_fold(fun(St_1, K_1, Va_1) -> case (maps:is_key(K_1, Ncf) andalso (Va_1 =:= maps:get(K_1, Ncf, nil))) of
        true -> St_1;
        false -> case maps:is_key(K_1, al_cdr(St_1)) of
            true -> St_1;
            false -> al_cons(al_cons(K_1, al_car(St_1)), al_put(al_cdr(St_1), K_1, true))
        end
    end end, P1, Cf),
    P3 = al_map_fold(fun(St_2, K_2, Va_2) -> case (maps:is_key(K_2, Nrp) andalso (Va_2 =:= maps:get(K_2, Nrp, nil))) of
        true -> St_2;
        false ->
            xav_list_fold(
                fun(S, C) -> case maps:is_key(C, al_cdr(S)) of
                        true -> S;
                        false -> al_cons(al_cons(C, al_car(S)), al_put(al_cdr(S), C, true))
                    end end,
                St_2,
                al_map_get_or(Rev, K_2, nil)
            )
    end end, P2, Rp),
    {values, al_car(P3), al_cdr(P3)}.

%% Worklist-driven MIR-verified GFP loop over `(ap, rp, cf)` using reverse call edges `rev` and incremental `lf` updates.
% local
% -spec xav_a64_gc_mir_gfp_wl(list(), xai_str_set(), map(), map(), map(), map(), xai_str_set(), xai_str_set(), xai_str_set(), xai_str_set(), xai_str_int_map(), xai_str_int_map(), map(), map(), map(), xai_str_int_map(), xai_str_int_map(), integer()) -> {map(), xai_str_int_map(), xai_str_int_map()}.
xav_a64_gc_mir_gfp_wl(Wl, Inq, Fmap, Cfgm, Edges, Rev, Known, Noret, Sn, Ln, Fvx, Lf, InitAll, CloBy, Ap, Rp, Cf, Rem) ->
    case ((Wl =:= nil orelse Wl =:= []) orelse
        ((al_len(Ap) =:= 0) andalso (al_len(Rp) =:= 0) andalso (al_len(Cf) =:= 0))) of
        true -> {values, Ap, Rp, Cf};
        false -> case (Rem =< 0) of
            true -> {values, #{}, #{}, #{}};
            false -> Fnm = al_car(Wl),
            Wl0 = al_cdr(Wl),
            Inq0 = maps:remove(Fnm, Inq),
            Fe = al_map_get_or(Fmap, Fnm, nil),
            OldRp = al_map_get_or(Rp, Fnm, 0),
            Tgts = al_map_get_or(Edges, Fnm, nil),
            ClTgts = al_map_get_or(CloBy, Fnm, nil),
            Need = case (is_list(Fe) andalso Fe =/= []) of
                true ->
                    case (OldRp > 0) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case maps:is_key(Fnm, Ap) of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    case maps:is_key(Fnm, Cf) of
                                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                        _ ->
                                            case xav_a64_gc_calls_ap_p(Tgts, Ap) of
                                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                                _ ->
                                                    xav_a64_gc_any_in_im_p(ClTgts, Cf)
                                            end
                                    end
                            end
                    end;
                false -> nil
            end,
            case (not al_truthy(Need)) of
                true ->
                    xav_a64_gc_mir_gfp_wl(
                        Wl0,
                        Inq0,
                        Fmap,
                        Cfgm,
                        Edges,
                        Rev,
                        Known,
                        Noret,
                        Sn,
                        Ln,
                        Fvx,
                        Lf,
                        InitAll,
                        CloBy,
                        Ap,
                        Rp,
                        Cf,
                        Rem
                    );
                false ->
                    {values, Ok, Rm, Eg, Ee, Cs, Co} = xav_a64_gc_mir_scan_fn(
                        Fe,
                        al_map_get_or(Cfgm, Fnm, nil),
                        Known,
                        Noret,
                        Sn,
                        Ln,
                        Lf,
                        Rp,
                        Ap,
                        Cf,
                        al_map_get_or(InitAll, Fnm, #{})
                    ),
                    case (not al_truthy(Ok)) of
                        true ->
                            Rp1 = case (OldRp > 0) of
                                true -> maps:remove(Fnm, Rp);
                                false -> Rp
                            end,
                            Lf1 = case (OldRp > 0) of
                                true ->
                                    Fv = al_map_get_or(Fvx, Fnm, 0),
                                    case (Fv =:= 0) of
                                        true -> maps:remove(Fnm, Lf);
                                        false -> al_put(Lf, Fnm, Fv)
                                    end;
                                false -> Lf
                            end,
                            {values, Ap1, W1, Q1} = xav_a64_gc_drop_ap_wl(al_cons(Fnm, Tgts), Ap, Wl0, Inq0),
                            {values, Cf1, W2, Q2} = xav_a64_gc_drop_cf_wl(al_cons(Fnm, ClTgts), Cf, W1, Q1),
                            {values, W3, Q3} = case (OldRp > 0) of
                                true -> xav_a64_gc_wl_push(al_map_get_or(Rev, Fnm, nil), W2, Q2);
                                false -> {values, W2, Q2}
                            end,
                            xav_a64_gc_mir_gfp_wl(
                                W3,
                                Q3,
                                Fmap,
                                Cfgm,
                                Edges,
                                Rev,
                                Known,
                                Noret,
                                Sn,
                                Ln,
                                Fvx,
                                Lf1,
                                InitAll,
                                CloBy,
                                Ap1,
                                Rp1,
                                Cf1,
                                al_wrap((Rem - 1))
                            );
                        false ->
                            Nm = (OldRp band Rm),
                            RpChg = (not (Nm =:= OldRp)),
                            Rp1_1 = case (not al_truthy(RpChg)) of
                                true -> Rp;
                                false -> case (Nm > 0) of
                                    true -> al_put(Rp, Fnm, Nm);
                                    false -> maps:remove(Fnm, Rp)
                                end
                            end,
                            Lf1_1 = case (not al_truthy(RpChg)) of
                                true -> Lf;
                                false ->
                                    Nlv = (al_map_get_or(Fvx, Fnm, 0) bor (Nm band 521983)),
                                    case (Nlv =:= 0) of
                                        true -> maps:remove(Fnm, Lf);
                                        false -> al_put(Lf, Fnm, Nlv)
                                    end
                            end,
                            ApE = al_map_get_or(Ap, Fnm, nil),
                            ApChg = ((is_list(ApE) andalso ApE =/= []) andalso
                                ((not ((al_car(ApE) band Eg) =:= al_car(ApE))) orelse
                                    (not ((al_cdr(ApE) band Ee) =:= al_cdr(ApE))))),
                            Ap0 = case (not al_truthy(ApChg)) of
                                true -> Ap;
                                false ->
                                    Ng = (al_car(ApE) band Eg),
                                    Ne = (al_cdr(ApE) band Ee),
                                    case ((Ng =:= 0) andalso (Ne =:= 0)) of
                                        true -> maps:remove(Fnm, Ap);
                                        false -> al_put(Ap, Fnm, al_cons(Ng, Ne))
                                    end
                            end,
                            {values, W1_1, Q1_1} = case al_truthy(RpChg) of
                                true -> xav_a64_gc_wl_push(al_map_get_or(Rev, Fnm, nil), Wl0, Inq0);
                                false -> {values, Wl0, Inq0}
                            end,
                            {values, W2_1, Q2_1} = case al_truthy(ApChg) of
                                true -> xav_a64_gc_wl_push1(Fnm, W1_1, Q1_1);
                                false -> {values, W1_1, Q1_1}
                            end,
                            {values, Ap1_1, W3_1, Q3_1} = xav_a64_gc_apply_cs_wl(Cs, Ap0, W2_1, Q2_1),
                            {values, Cf1_1, W4, Q4} = xav_a64_gc_apply_co_wl(Co, Cf, W3_1, Q3_1),
                            xav_a64_gc_mir_gfp_wl(
                                W4,
                                Q4,
                                Fmap,
                                Cfgm,
                                Edges,
                                Rev,
                                Known,
                                Noret,
                                Sn,
                                Ln,
                                Fvx,
                                Lf1_1,
                                InitAll,
                                CloBy,
                                Ap1_1,
                                Rp1_1,
                                Cf1_1,
                                al_wrap((Rem - 1))
                            )
                    end
            end
        end
    end.

%% Run round 0 over `mir-fns` (pruning `seen`/`dead0`/`cseen`), then iterate the worklist GFP over `(ap, rp, cf)`.
% local
% -spec xav_a64_gc_mir_gfp_loop(list(), map(), map(), map(), xai_str_set(), xai_str_set(), xai_str_set(), xai_str_set(), xai_str_int_map(), xai_str_set(), map(), map(), map(), xai_str_int_map(), xai_str_int_map(), integer()) -> {map(), xai_str_int_map(), xai_str_int_map()}.
xav_a64_gc_mir_gfp_loop(MirFns, Cfgm, Edges, Rev, Known, Noret, Sn, Ln, Fvx, Dead0, InitAll, CloBy, Ap, Rp, Cf, Rem) ->
    case ((al_len(Ap) =:= 0) andalso (al_len(Rp) =:= 0) andalso (al_len(Cf) =:= 0)) of
        true -> {values, Ap, Rp, Cf};
        false -> case (Rem =< 0) of
            true -> {values, #{}, #{}, #{}};
            false -> Lf0 = xav_a64_gc_combine_lf(Rp, Fvx),
            {values, Nap0, Nrp0, Ncf0, Seen, Cseen} = xav_a64_gc_mir_gfp_pass(
                MirFns,
                Cfgm,
                Edges,
                Known,
                Noret,
                Sn,
                Ln,
                Lf0,
                InitAll,
                CloBy,
                Ap,
                Rp,
                Cf,
                Ap,
                #{},
                Cf,
                #{},
                #{}
            ),
            Nap = al_map_fold(fun(M, K, V) -> case (maps:is_key(K, Seen) orelse maps:is_key(K, Dead0)) of
        true -> al_put(M, K, V);
        false -> M
    end end, #{}, Nap0),
            Nrp = al_map_fold(fun(M_1, K_1, V_1) -> case maps:is_key(K_1, Dead0) of
        true -> M_1;
        false -> al_put(M_1, K_1, V_1)
    end end, #{}, Nrp0),
            Ncf = al_map_fold(fun(M_2, K_2, V_2) -> Nv = (V_2 band al_map_get_or(Cseen, K_2, 0)),
    case (Nv =:= 0) of
        true -> M_2;
        false -> al_put(M_2, K_2, Nv)
    end end, #{}, Ncf0),
            Same = case al_truthy(xav_a64_gc_ap_eq_p(Ap, Nap)) of
                true ->
                    case al_truthy(xav_a64_gc_rp_eq_p(Rp, Nrp)) of
                        true ->
                            xav_a64_gc_rp_eq_p(Cf, Ncf);
                        false -> nil
                    end;
                false -> nil
            end,
            case al_truthy(Same) of
                true -> {values, Nap, Nrp, Ncf};
                false ->
                    Fmap = xav_list_fold(
                        fun(M_3, Fe) -> case ((is_list(Fe) andalso Fe =/= []) andalso is_list(al_nth(0, Fe))) of
                                true -> al_put(M_3, al_nth(0, Fe), Fe);
                                false -> M_3
                            end end,
                        #{},
                        MirFns
                    ),
                    Lf1 = xav_a64_gc_combine_lf(Nrp, Fvx),
                    {values, Wl, Inq} = xav_a64_gc_diff_wl(Ap, Nap, Rp, Nrp, Cf, Ncf, Rev),
                    xav_a64_gc_mir_gfp_wl(
                        Wl,
                        Inq,
                        Fmap,
                        Cfgm,
                        Edges,
                        Rev,
                        Known,
                        Noret,
                        Sn,
                        Ln,
                        Fvx,
                        Lf1,
                        InitAll,
                        CloBy,
                        Nap,
                        Nrp,
                        Ncf,
                        al_wrap((Rem * al_wrap((al_len(Fmap) + 1))))
                    )
            end
        end
    end.

%% Build reverse call graph `callee -> list of callers` from `edges` (`caller -> list of callees`) via `map-fold`.
% local
% -spec xav_a64_gc_rev_edges(map()) -> map().
xav_a64_gc_rev_edges(Edges) ->
    al_map_fold(fun(Acc, C, Ts) -> xav_list_fold(fun(M, T1) -> al_put(M, T1, al_cons(C, al_map_get_or(M, T1, nil))) end, Acc, Ts) end, #{}, Edges).

%% Seed initial optimistic `ap` map (`fn -> (gpr . ex)`) for direct-call-only functions: `dead0` gets only declared AIR
%% `(fix)` params; called non-root functions feeding `(fix)`-param callees also get full optimistic `(255 . 52-bit)`
%% masks narrowed purely by caller MIR call sites and entry back-edges.
% local
% -spec xav_a64_gc_seed_ap(list(), any(), xai_str_set(), xai_str_set(), map(), map()) -> map().
xav_a64_gc_seed_ap(Fents, Lmod, Roots, Dead0, Rev, Acc) ->
    A0 = xav_list_fold(
        fun(M, Fe) -> Fnm = case ((is_list(Fe) andalso Fe =/= []) andalso is_list(al_nth(0, Fe))) of
                true -> al_nth(0, Fe);
                false -> ""
            end,
            case ((Fnm =:= "") orelse maps:is_key(Fnm, Roots)) of
                true -> M;
                false ->
                    {values, Gm, Em} = xav_a64_gc_entry_pfix(Fe, Lmod),
                    case ((Gm > 0) orelse (Em > 0)) of
                        true -> al_put(M, Fnm, al_cons(Gm, Em));
                        false -> M
                    end
            end end,
        Acc,
        Fents
    ),
    Need = xav_a64_gc_dco_bfs(al_map_fold(fun(Ks, K, _V) -> al_cons(K, Ks) end, nil, A0), Rev, #{}),
    al_map_fold(fun(M_1, K_1, _V_1) -> case (maps:is_key(K_1, Roots) orelse maps:is_key(K_1, Dead0)) of
        true -> M_1;
        false -> al_put(M_1, K_1, al_cons(255, 4503599627370495))
    end end, A0, Need).

%% Compute MIR-verified inter-procedural `(values apfix rpfix clofix)` over `mir-fns`: formal `(fix)` parameters are
%% proven at every caller's MIR call site (and entry back-edges), fixnum return bits are proven at every `ret` and
%% tail-call of the callee's own MIR, and closure capture slots are proven at every `rt_alloc_clo` init site.
% -spec xav_a64_gc_mir_fix_mod(list(), any(), map(), xai_str_set()) -> {map(), xai_str_int_map(), xai_str_int_map()}.
xav_a64_gc_mir_fix_mod(MirFns, Lmod, Cfgm, Sn) ->
    case ((MirFns =:= nil orelse MirFns =:= []) orelse (not (is_list(Lmod) andalso Lmod =/= []))) of
        true -> {values, #{}, #{}, #{}};
        false ->
            Known = xav_a64_gc_known_set(MirFns, #{}),
            Noret = xav_a64_gc_noret_set(MirFns, Cfgm, #{}, 4),
            Ln = xav_a64_gc_local_nogc(MirFns, Cfgm, Sn),
            Fvx0 = xav_a64_gc_add_fixvecs(MirFns, Lmod, #{}),
            Fvx = al_map_fold(fun(M, K, _V) -> al_put(M, K, (al_map_get_or(M, K, 0) bor 2048)) end, Fvx0, Noret),
            Rp0 = xav_a64_gc_seed_fixret(MirFns, Lmod),
            {values, Roots, Edges, Dead0} = xav_a64_gc_dco_roots(MirFns, Lmod, Cfgm, Known),
            {values, Cf0, InitAll, CloBy} = xav_a64_gc_clo_scan_mod(MirFns, Lmod, Cfgm, Known),
            Rev = xav_a64_gc_rev_edges(Edges),
            Ap0 = xav_a64_gc_seed_ap(MirFns, Lmod, Roots, Dead0, Rev, #{}),
            Budget = al_wrap((al_wrap((al_len(Ap0) * 16)) + al_wrap((al_wrap((al_len(Rp0) * 8)) + al_wrap((al_wrap((al_len(Cf0) * 16)) + 8)))))),
            {values, Ap1, Rp1, Cf1} = xav_a64_gc_mir_gfp_loop(
                MirFns,
                Cfgm,
                Edges,
                Rev,
                Known,
                Noret,
                Sn,
                Ln,
                Fvx,
                Dead0,
                InitAll,
                CloBy,
                Ap0,
                Rp0,
                Cf0,
                Budget
            ),
            Rp2 = al_map_fold(fun(M_1, K_1, _V_1) -> al_put(M_1, K_1, (al_map_get_or(M_1, K_1, 0) bor 2048)) end, Rp1, Noret),
            {values, Ap1, Rp2, Cf1}
    end.

%% Fixnum-proven register bitmask for `cmp-i`/`cmn-i` against a tag-0 immediate or `cmp-r` against a proven fixnum GPR, or 0.
% -spec xav_a64_gc_cmp_fxm(atom(), list(), integer()) -> integer().
xav_a64_gc_cmp_fxm(Op, Ins, Pf) ->
    A = xav_i1(Ins),
    B = xav_i2(Ins),
    case (not (al_truthy(fixnump(A)) andalso al_truthy(fixnump(B)))) of
        true -> 0;
        false -> case (((Op =:= 'cmp-i') orelse (Op =:= 'cmn-i')) andalso
            (A >= 0) andalso
            (A < 26) andalso
            ((B band 7) =:= 0)) of
            true -> xav_bit(A);
            false -> case (Op =:= 'cmp-r') of
                true -> Pa = xav_a64_gc_reg_pfix_p(A, Pf),
                Pb = xav_a64_gc_reg_pfix_p(B, Pf),
                case (al_truthy(Pa) andalso (not al_truthy(Pb)) andalso (B >= 0) andalso (B < 26)) of
                    true -> xav_bit(B);
                    false -> case (al_truthy(Pb) andalso (not al_truthy(Pa)) andalso (A >= 0) andalso (A < 26)) of
                        true -> xav_bit(A);
                        false -> 0
                    end
                end;
                false -> 0
            end
        end
    end.

%% Propagate conditional tag-proof entries (`om[700..780]`) across `(csel rd r1 r2 cc)` when both arms are `pfix` under `om0[k]`.
% -spec xav_a64_gc_csel_om(xai_int_int_map(), xai_int_int_map(), integer(), integer(), integer(), integer()) -> xai_int_int_map().
xav_a64_gc_csel_om(Om0, Om1, Rd, R1, R2, Pfix) ->
    case ((al_len(Om0) =:= 0) orelse (Rd < 0) orelse (Rd >= 31)) of
        true -> Om1;
        false ->
            al_map_fold(fun(Acc, K, M) -> case (((K >= 700) andalso (K < 731)) orelse ((K >= 750) andalso (K < 781))) of
        true ->
            Rtag = case (K >= 750) of
                true -> al_wrap((K - 750));
                false -> al_wrap((K - 700))
            end,
            Ok1 = ((R1 =:= 31) orelse
                ((R1 >= 0) andalso (R1 < 31) andalso (not (((Pfix bor M) band xav_bit(R1)) =:= 0)))),
            Ok2 = ((R2 =:= 31) orelse
                ((R2 >= 0) andalso (R2 < 31) andalso (not (((Pfix bor M) band xav_bit(R2)) =:= 0)))),
            case ((not (Rtag =:= Rd)) andalso al_truthy(Ok1) andalso al_truthy(Ok2)) of
                true -> al_put(Acc, K, (al_map_get_or(Acc, K, 0) bor xav_bit(Rd)));
                false -> Acc
            end;
        false -> Acc
    end end, Om1, Om0)
    end.

%% Mark result GPR lanes `r..7` whose bit is set in `mask` as `'tag0` after a MIR-verified fixnum-returning call.
% -spec xav_a64_csp_mark_tag0_lanes(list(), integer(), integer()) -> list().
xav_a64_csp_mark_tag0_lanes(St, R, Mask) ->
    case (R >= 8) of
        true -> St;
        false -> case (not ((Mask band xav_bit(R)) =:= 0)) of
            true -> xav_a64_csp_mark_tag0_lanes(al_put(St, R, tag0), al_wrap((R + 1)), Mask);
            false -> xav_a64_csp_mark_tag0_lanes(St, al_wrap((R + 1)), Mask)
        end
    end.

%% Step `(csel rd r1 r2 cc)` in A-CSP: returns `'tag0` when both arms are `tag0` (or guarded by active NZCV `tmap[200]`),
%% returns `'fxk` (GC-safe non-heap, NOT `'tag0`) for canonical MV-receive cascade `tmap[201]/tmap[203]` with `7`/`15`
%% fallback, else records both operand tokens (depth 1).
% -spec xav_a64_csp_step_csel(list(), list(), integer(), list()) -> list().
xav_a64_csp_step_csel(St, Ins, D, Cx) ->
    R1 = xav_i2(Ins),
    R2 = xav_i3(Ins),
    Cc = xav_i4(Ins),
    A = xav_a64_csp_gtok(St, R1, nil),
    B = xav_a64_csp_gtok(St, R2, nil),
    Tm = al_at(St, 67),
    Fxm = al_map_get_or(Tm, 200, 0),
    MvBase = case (Cc =:= "gt") of
        true ->
            case al_truthy(fixnump(D)) of
                true ->
                    case (D >= 1) of
                        true ->
                            case (D =< 7) of
                                true ->
                                    case (R1 =:= D) of
                                        true ->
                                            case (al_map_get_or(Tm, 203, -1) =:= D) of
                                                true ->
                                                    case (not ((al_map_get_or(Tm, 201, 0) band xav_bit(D)) =:= 0)) of
                                                        true ->
                                                            xav_a64_csp_tag0_p(A, al_at(Cx, 6));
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
    MvT0 = case al_truthy(MvBase) of true -> xav_a64_csp_tag0_p(B, al_at(Cx, 6)); false -> nil end,
    MvFxk = case al_truthy(MvBase) of
        true ->
            ((is_list(B) andalso B =/= []) andalso
                (al_car(B) =:= k) andalso
                ((al_cdr(B) =:= 7) orelse (al_cdr(B) =:= 15)));
        false -> nil
    end,
    AT0 = case xav_a64_csp_tag0_p(A, al_at(Cx, 6)) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case ((Cc =:= "eq") orelse (Cc =:= "e")) of
                true ->
                    case al_truthy(fixnump(R1)) of
                        true ->
                            ((R1 >= 0) andalso (R1 < 31) andalso (not ((Fxm band xav_bit(R1)) =:= 0)));
                        false -> nil
                    end;
                false -> nil
            end
    end,
    BT0 = case xav_a64_csp_tag0_p(B, al_at(Cx, 6)) of
        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
        _ ->
            case (Cc =:= "ne") of
                true ->
                    case al_truthy(fixnump(R2)) of
                        true ->
                            ((R2 >= 0) andalso (R2 < 31) andalso (not ((Fxm band xav_bit(R2)) =:= 0)));
                        false -> nil
                    end;
                false -> nil
            end
    end,
    Tok = case (al_truthy(MvT0) orelse (al_truthy(AT0) andalso al_truthy(BT0))) of
        true -> tag0;
        false -> case al_truthy(MvFxk) of
            true -> fxk;
            false -> xav_a64_csp_csel_tok(A, B, al_at(Cx, 6))
        end
    end,
    xav_a64_csp_gset(St, D, Tok).

%% Initial entry `tmap`: assigns each GPR `r` (`0..30`) its own entry copy-ID `300+r -> r` (pure MIR, zero SSA names).
% -spec xav_a64_csp_tmap_entry(integer(), map()) -> map().
xav_a64_csp_tmap_entry(R, M) ->
    case (R >= 31) of
        true -> M;
        false -> xav_a64_csp_tmap_entry(al_wrap((R + 1)), al_put(M, al_wrap((300 + R)), R))
    end.

%% Exact equivalence-class intersection of two pure-MIR `tmap` maps: `100..200` GPR masks intersect bitwise; copy-ID
%% keys (`< 0`, `0..30`, `300..330`) present in both maps stay linked iff `(ta[k1], tb[k1]) == (ta[k2], tb[k2])`,
%% using deterministic canonical ID `200000000 + min_k + 1000000` when `v1 != v2` and that ID is not already kept
%% unchanged by any copy-ID key (preventing cross-join copy-ID collision).
% -spec xav_a64_csp_tmap_join(map(), map()) -> map().
xav_a64_csp_tmap_join(Ta, Tb) ->
    case (Ta =:= Tb) of
        true -> Ta;
        false -> case ((al_len(Ta) =:= 0) orelse (al_len(Tb) =:= 0)) of
            true -> #{};
            false -> Kept = al_map_fold(fun(Km, K, V1) -> case (((K < 100) orelse (K >= 300)) andalso maps:is_key(K, Tb) andalso (V1 =:= maps:get(K, Tb, nil))) of
        true -> al_put(Km, V1, true);
        false -> Km
    end end, #{}, Ta),
            Grp = al_map_fold(fun(G, K_1, V1_1) -> case (((K_1 < 100) orelse (K_1 >= 300)) andalso maps:is_key(K_1, Tb)) of
        true ->
            Pk = al_cons(V1_1, maps:get(K_1, Tb, nil)),
            Cur = al_map_get_or(G, Pk, nil),
            case (is_list(Cur) andalso Cur =/= []) of
                true ->
                    al_put(G, Pk, al_cons(case (K_1 < al_car(Cur)) of
    true -> K_1;
    false -> al_car(Cur)
end, al_wrap((al_cdr(Cur) + 1))));
                false -> al_put(G, Pk, al_cons(K_1, 1))
            end;
        false -> G
    end end, #{}, Ta),
            al_map_fold(fun(M, K_2, V1_2) -> case (not maps:is_key(K_2, Tb)) of
        true -> M;
        false ->
            V2 = maps:get(K_2, Tb, nil),
            case ((K_2 >= 100) andalso (K_2 =< 200)) of
                true -> Nv = (V1_2 band V2),
                case (Nv =:= 0) of
                    true -> M;
                    false -> al_put(M, K_2, Nv)
                end;
                false -> case ((K_2 < 100) orelse (K_2 >= 300)) of
                    true -> Info = al_map_get_or(Grp, al_cons(V1_2, V2), nil),
                    case (V1_2 =:= V2) of
                        true -> al_put(M, K_2, V1_2);
                        false -> case ((is_list(Info) andalso Info =/= []) andalso (al_cdr(Info) >= 2)) of
                            true -> Cid = al_wrap((200000000 + al_wrap((al_car(Info) + 1000000)))),
                            case maps:is_key(Cid, Kept) of
                                true -> M;
                                false -> al_put(M, K_2, Cid)
                            end;
                            false -> M
                        end
                    end;
                    false -> case (V1_2 =:= V2) of
                        true -> al_put(M, K_2, V1_2);
                        false -> M
                    end
                end
            end
    end end, #{}, Ta)
        end
    end.

%% True when token `tok` must never be upgraded to a tag-000 fixnum (`frame`, `tc`, `dp`, `clob`, `stale`, `undef`).
% local
% -spec xav_a64_csp_no_tag0_tok_p(any()) -> boolean().
xav_a64_csp_no_tag0_tok_p(Tok) ->
    case xav_a64_csp_frame_tok_p(Tok) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xav_a64_csp_tc_tok_p(Tok) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case xav_a64_csp_dp_tok_p(Tok) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            ((Tok =:= clob) orelse (Tok =:= stale) orelse (Tok =:= undef))
                    end
            end
    end.

%% Drop every copy-ID entry (`<0`, `0..30`, `300..330`) in `tm` currently equal to `vid` (prevents loop-redef aliasing).
% local
% -spec xav_a64_csp_tmap_kill_vid(map(), integer()) -> map().
xav_a64_csp_tmap_kill_vid(Tm, Vid) ->
    case (al_len(Tm) =:= 0) of
        true -> Tm;
        false ->
            al_map_fold(fun(M, K, V) -> case (((K < 100) orelse (K >= 300)) andalso (V =:= Vid)) of
        true -> M;
        false -> al_put(M, K, V)
    end end, #{}, Tm)
    end.

%% Bitmask of GPRs `0..30` (`!= skip-r`, non-pointer/frame/stale) in `tm` whose MIR copy-ID (`300+r`) equals `vid`.
% local
% -spec xav_a64_csp_tmap_vid_gmask(list(), map(), integer(), integer()) -> integer().
xav_a64_csp_tmap_vid_gmask(St, Tm, Vid, SkipR) ->
    al_map_fold(fun(Acc, K, V) -> case ((K >= 300) andalso (K < 331) andalso (V =:= Vid)) of
        true ->
            R = al_wrap((K - 300)),
            case ((R =:= SkipR) orelse al_truthy(xav_a64_csp_no_tag0_tok_p(al_at(St, R)))) of
                true -> Acc;
                false -> (Acc bor xav_bit(R))
            end;
        false -> Acc
    end end, 0, Tm).

%% Fail-closed NZCV flag-clobber check: returns `nil` ONLY on explicitly verified non-flag-writing AArch64 opcodes;
%% every flag-setting op (`adds-*`, `subs-*`, `adcs`, `cmn-*`, `cmp-*`, `tst-*`, `ccmp-*`, `fcmp-*`), call, label,
%% and unknown op returns `t` (invalidating `tmap[200]` and `tmap[203]`).
% -spec xav_a64_csp_clob_flags_p(any()) -> boolean().
xav_a64_csp_clob_flags_p(Op) ->
    case Op of
        AlCase_1 when AlCase_1 =:= movz; AlCase_1 =:= movk; AlCase_1 =:= movn; AlCase_1 =:= 'mov-rr'; AlCase_1 =:= 'mvn-r'; AlCase_1 =:= 'neg-r'; AlCase_1 =:= clz; AlCase_1 =:= rbit; AlCase_1 =:= rev; AlCase_1 =:= rev32; AlCase_1 =:= 'add-r'; AlCase_1 =:= 'sub-r'; AlCase_1 =:= 'add-ext'; AlCase_1 =:= 'sub-ext'; AlCase_1 =:= 'and-r'; AlCase_1 =:= 'bic-r'; AlCase_1 =:= 'orr-r'; AlCase_1 =:= 'eor-r'; AlCase_1 =:= 'orn-r'; AlCase_1 =:= mul; AlCase_1 =:= smulh; AlCase_1 =:= umulh; AlCase_1 =:= sdiv; AlCase_1 =:= udiv; AlCase_1 =:= udiv32; AlCase_1 =:= lslv; AlCase_1 =:= lsrv; AlCase_1 =:= asrv; AlCase_1 =:= rorv; AlCase_1 =:= rorv32; AlCase_1 =:= crc32cb; AlCase_1 =:= crc32ch; AlCase_1 =:= crc32cw; AlCase_1 =:= crc32cx; AlCase_1 =:= 'add-r-lsl'; AlCase_1 =:= 'add-r-lsr'; AlCase_1 =:= 'add-r-asr'; AlCase_1 =:= 'sub-r-lsl'; AlCase_1 =:= 'sub-r-lsr'; AlCase_1 =:= 'sub-r-asr'; AlCase_1 =:= 'and-r-lsl'; AlCase_1 =:= 'and-r-lsr'; AlCase_1 =:= 'and-r-asr'; AlCase_1 =:= 'orr-r-lsl'; AlCase_1 =:= 'orr-r-lsr'; AlCase_1 =:= 'orr-r-asr'; AlCase_1 =:= 'eor-r-lsl'; AlCase_1 =:= 'eor-r-lsr'; AlCase_1 =:= 'eor-r-asr'; AlCase_1 =:= msub; AlCase_1 =:= madd; AlCase_1 =:= 'add-i'; AlCase_1 =:= 'add-i12'; AlCase_1 =:= 'sub-i'; AlCase_1 =:= 'sub-i12'; AlCase_1 =:= 'ror-i32'; AlCase_1 =:= 'ror-i64'; AlCase_1 =:= 'and-bm'; AlCase_1 =:= 'orr-bm'; AlCase_1 =:= 'eor-bm'; AlCase_1 =:= 'and-bm0'; AlCase_1 =:= 'orr-bm0'; AlCase_1 =:= 'eor-bm0'; AlCase_1 =:= ubfm; AlCase_1 =:= sbfm; AlCase_1 =:= csel; AlCase_1 =:= csinc; AlCase_1 =:= csinv; AlCase_1 =:= csneg; AlCase_1 =:= 'fcsel-d'; AlCase_1 =:= cset; AlCase_1 =:= 'ldur-x'; AlCase_1 =:= 'stur-x'; AlCase_1 =:= 'ldur-w'; AlCase_1 =:= 'stur-w'; AlCase_1 =:= 'ldursw-x'; AlCase_1 =:= 'ldur-h'; AlCase_1 =:= 'stur-h'; AlCase_1 =:= 'ldursh-x'; AlCase_1 =:= 'ldur-b'; AlCase_1 =:= 'stur-b'; AlCase_1 =:= 'ldursb-x'; AlCase_1 =:= 'ldur-d'; AlCase_1 =:= 'stur-d'; AlCase_1 =:= 'ldur-s'; AlCase_1 =:= 'stur-s'; AlCase_1 =:= 'ldur-q'; AlCase_1 =:= 'stur-q'; AlCase_1 =:= 'ldr-x'; AlCase_1 =:= 'str-x'; AlCase_1 =:= 'ldr-w'; AlCase_1 =:= 'str-w'; AlCase_1 =:= 'ldrsw-x'; AlCase_1 =:= 'ldr-h'; AlCase_1 =:= 'str-h'; AlCase_1 =:= 'ldrsh-x'; AlCase_1 =:= 'ldr-b'; AlCase_1 =:= 'str-b'; AlCase_1 =:= 'ldrsb-x'; AlCase_1 =:= 'ldr-d'; AlCase_1 =:= 'str-d'; AlCase_1 =:= 'ldr-s'; AlCase_1 =:= 'str-s'; AlCase_1 =:= 'ldr-q'; AlCase_1 =:= 'str-q'; AlCase_1 =:= 'ldr-rx'; AlCase_1 =:= 'str-rx'; AlCase_1 =:= 'ldr-rw'; AlCase_1 =:= 'str-rw'; AlCase_1 =:= 'ldrsw-rx'; AlCase_1 =:= 'ldr-rh'; AlCase_1 =:= 'str-rh'; AlCase_1 =:= 'ldrsh-rx'; AlCase_1 =:= 'ldr-rb'; AlCase_1 =:= 'str-rb'; AlCase_1 =:= 'ldrsb-rx'; AlCase_1 =:= 'ldr-rd'; AlCase_1 =:= 'str-rd'; AlCase_1 =:= 'ldr-rs'; AlCase_1 =:= 'str-rs'; AlCase_1 =:= 'ldr-rq'; AlCase_1 =:= 'str-rq'; AlCase_1 =:= 'stp-pre'; AlCase_1 =:= 'stp-off'; AlCase_1 =:= 'stp-d-off'; AlCase_1 =:= 'stp-q-off'; AlCase_1 =:= 'ldp-post'; AlCase_1 =:= 'ldp-off'; AlCase_1 =:= 'ldp-d-off'; AlCase_1 =:= 'ldp-q-off'; AlCase_1 =:= 'ldar-x'; AlCase_1 =:= 'stlr-x'; AlCase_1 =:= 'ldar-w'; AlCase_1 =:= 'stlr-w'; AlCase_1 =:= 'ldar-h'; AlCase_1 =:= 'stlr-h'; AlCase_1 =:= 'ldar-b'; AlCase_1 =:= 'stlr-b'; AlCase_1 =:= 'ldaxr-x'; AlCase_1 =:= 'ldaxr-w'; AlCase_1 =:= 'ldaxr-h'; AlCase_1 =:= 'ldaxr-b'; AlCase_1 =:= 'stlxr-x'; AlCase_1 =:= 'stlxr-w'; AlCase_1 =:= 'stlxr-h'; AlCase_1 =:= 'stlxr-b'; AlCase_1 =:= 'casal-x'; AlCase_1 =:= 'casal-w'; AlCase_1 =:= 'casal-h'; AlCase_1 =:= 'casal-b'; AlCase_1 =:= 'ldaddal-x'; AlCase_1 =:= 'ldaddal-w'; AlCase_1 =:= 'ldaddal-h'; AlCase_1 =:= 'ldaddal-b'; AlCase_1 =:= 'swpal-x'; AlCase_1 =:= 'swpal-w'; AlCase_1 =:= 'swpal-h'; AlCase_1 =:= 'swpal-b'; AlCase_1 =:= 'ldsetal-x'; AlCase_1 =:= 'ldsetal-w'; AlCase_1 =:= 'ldclral-x'; AlCase_1 =:= 'ldclral-w'; AlCase_1 =:= 'adr-lbl'; AlCase_1 =:= 'adr-lbl-add'; AlCase_1 =:= 'adr-ldr-x'; AlCase_1 =:= 'adr-str-x'; AlCase_1 =:= b; AlCase_1 =:= bcond; AlCase_1 =:= cbz; AlCase_1 =:= cbnz; AlCase_1 =:= tbz; AlCase_1 =:= tbnz; AlCase_1 =:= ret; AlCase_1 =:= nop; AlCase_1 =:= align32; AlCase_1 =:= 'dmb-ish'; AlCase_1 =:= 'dmb-ishld'; AlCase_1 =:= 'dmb-oshld'; AlCase_1 =:= 'dmb-osh'; AlCase_1 =:= 'dsb-ish'; AlCase_1 =:= 'dsb-ishst'; AlCase_1 =:= 'dsb-sy'; AlCase_1 =:= isb; AlCase_1 =:= yield; AlCase_1 =:= clrex; AlCase_1 =:= 'fadd-d'; AlCase_1 =:= 'fsub-d'; AlCase_1 =:= 'fmul-d'; AlCase_1 =:= 'fdiv-d'; AlCase_1 =:= 'fsqrt-d'; AlCase_1 =:= 'frintm-d'; AlCase_1 =:= 'frintp-d'; AlCase_1 =:= 'frintz-d'; AlCase_1 =:= 'fmadd-d'; AlCase_1 =:= 'fmsub-d'; AlCase_1 =:= 'fmov-dd'; AlCase_1 =:= 'fmov-dx'; AlCase_1 =:= 'fmov-xd'; AlCase_1 =:= 'fmov-di'; AlCase_1 =:= 'scvtf-dx'; AlCase_1 =:= 'fcvtzs-xd'; AlCase_1 =:= 'fadd-s'; AlCase_1 =:= 'fsub-s'; AlCase_1 =:= 'fmul-s'; AlCase_1 =:= 'fdiv-s'; AlCase_1 =:= 'fsqrt-s'; AlCase_1 =:= 'fmadd-s'; AlCase_1 =:= 'fmsub-s'; AlCase_1 =:= 'fmov-ss'; AlCase_1 =:= 'fmov-sx'; AlCase_1 =:= 'fmov-xs'; AlCase_1 =:= 'fcvt-ds'; AlCase_1 =:= 'fcvt-sd'; AlCase_1 =:= 'fcvt-sh'; AlCase_1 =:= 'fcvt-hs'; AlCase_1 =:= 'cnt-8b'; AlCase_1 =:= 'addv-8b'; AlCase_1 =:= 'v-sha1c'; AlCase_1 =:= 'v-sha1p'; AlCase_1 =:= 'v-sha1m'; AlCase_1 =:= 'v-sha1su0'; AlCase_1 =:= 'v-sha256h'; AlCase_1 =:= 'v-sha256h2'; AlCase_1 =:= 'v-sha256su1'; AlCase_1 =:= 'v-smull-h8'; AlCase_1 =:= 'v-smull2-h8'; AlCase_1 =:= 'v-smull-s4'; AlCase_1 =:= 'v-smull2-s4'; AlCase_1 =:= 'v-addp-s4'; AlCase_1 =:= 'v-sdot-s4'; AlCase_1 =:= 'v-zip1-d'; AlCase_1 =:= 'v-add'; AlCase_1 =:= 'v-sub'; AlCase_1 =:= 'v-mul'; AlCase_1 =:= 'v-mla'; AlCase_1 =:= 'v-smin'; AlCase_1 =:= 'v-smax'; AlCase_1 =:= 'v-cmeq'; AlCase_1 =:= 'v-cmgt'; AlCase_1 =:= 'v-fadd'; AlCase_1 =:= 'v-fsub'; AlCase_1 =:= 'v-fmul'; AlCase_1 =:= 'v-fdiv'; AlCase_1 =:= 'v-fmla'; AlCase_1 =:= 'v-fmls'; AlCase_1 =:= 'v-fcmeq'; AlCase_1 =:= 'v-fcmgt'; AlCase_1 =:= 'v-orr'; AlCase_1 =:= 'v-and'; AlCase_1 =:= 'v-bsl'; AlCase_1 =:= 'v-eor'; AlCase_1 =:= 'v-mov'; AlCase_1 =:= 'v-fcvtl'; AlCase_1 =:= 'v-fcvtl2'; AlCase_1 =:= 'v-fcvtl-h'; AlCase_1 =:= 'v-fcvtl2-h'; AlCase_1 =:= 'v-fcvtn-h'; AlCase_1 =:= 'v-fcvtn2-h'; AlCase_1 =:= 'v-sxtl'; AlCase_1 =:= 'v-addp-d'; AlCase_1 =:= 'v-faddp-d'; AlCase_1 =:= 'v-rev32'; AlCase_1 =:= 'v-sha1h'; AlCase_1 =:= 'v-sha1su1'; AlCase_1 =:= 'v-sha256su0'; AlCase_1 =:= 'v-saddlp-s4'; AlCase_1 =:= 'v-addv'; AlCase_1 =:= 'v-sminv'; AlCase_1 =:= 'v-smaxv'; AlCase_1 =:= 'v-dup-gpr'; AlCase_1 =:= 'v-fsqrt'; AlCase_1 =:= 'v-ushr'; AlCase_1 =:= 'v-usra'; AlCase_1 =:= 'v-dup-elt'; AlCase_1 =:= 'v-dup-s'; AlCase_1 =:= 'v-dup-d'; AlCase_1 =:= 'v-umov-b'; AlCase_1 =:= 'v-umov-h'; AlCase_1 =:= 'v-umov-s'; AlCase_1 =:= 'v-umov-d'; AlCase_1 =:= 'v-smov-b'; AlCase_1 =:= 'v-smov-h'; AlCase_1 =:= 'v-smov-s'; AlCase_1 =:= 'v-movi0' -> nil;
        _ -> true
    end.

%% Propagate `tmap[100..130]` tag-0 GPR masks across `(csel rd r1 r2 cc)` when both `r1` and `r2` are `tag0` or in `tm0[k]`.
% local
% -spec xav_a64_csp_tmap_csel(list(), map(), map(), integer(), integer(), integer(), map()) -> map().
xav_a64_csp_tmap_csel(St, Tm0, Tm1, Rd, R1, R2, Gcs) ->
    T1 = xav_a64_csp_tag0_p(xav_a64_csp_gtok(St, R1, nil), Gcs),
    T2 = xav_a64_csp_tag0_p(xav_a64_csp_gtok(St, R2, nil), Gcs),
    al_map_fold(fun(M, K, V) -> case ((K >= 100) andalso (K < 131) andalso (not (al_wrap((K - 100)) =:= Rd))) of
        true ->
            Ok1 = case T1 of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    ((R1 >= 0) andalso (R1 < 31) andalso (not ((V band xav_bit(R1)) =:= 0)))
            end,
            Ok2 = case T2 of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    ((R2 >= 0) andalso (R2 < 31) andalso (not ((V band xav_bit(R2)) =:= 0)))
            end,
            case (al_truthy(Ok1) andalso al_truthy(Ok2)) of
                true -> al_put(M, K, (al_map_get_or(M, K, 0) bor xav_bit(Rd)));
                false -> M
            end;
        false -> M
    end end, Tm1, Tm0).

%% Drop all frame-slot copy-IDs (`k < 0`) in `tm` overlapping `[lo, hi)` (or all `< 0` when `all-p` is true).
% local
% -spec xav_a64_csp_tmap_kill_stk(map(), boolean(), integer(), integer()) -> map().
xav_a64_csp_tmap_kill_stk(Tm, AllP, Lo, Hi) ->
    case (al_len(Tm) =:= 0) of
        true -> Tm;
        false ->
            al_map_fold(fun(M, K, V) -> case ((K < 0) andalso (al_truthy(AllP) orelse ((K < Hi) andalso (al_wrap((K + 8)) > Lo)))) of
        true -> M;
        false -> al_put(M, K, V)
    end end, #{}, Tm)
    end.

%% Link register `rs` (`0..30`) and frame slot `off < 0` with a shared MIR copy-ID in `tm` (seeding fresh `fv` if absent).
% local
% -spec xav_a64_csp_tmap_link_store(map(), integer(), integer(), integer(), integer()) -> map().
xav_a64_csp_tmap_link_store(Tm, Rs, Off, J, SlotK) ->
    case ((Rs < 0) orelse (Rs >= 31) orelse (Off >= 0)) of
        true -> Tm;
        false ->
            Rk = al_wrap((300 + Rs)),
            case maps:is_key(Rk, Tm) of
                true -> al_put(Tm, Off, maps:get(Rk, Tm, nil));
                false ->
                    Fv = al_wrap((100 + al_wrap((al_wrap((J * 64)) + SlotK)))),
                    al_put(al_put(xav_a64_csp_tmap_kill_vid(Tm, Fv), Rk, Fv), Off, Fv)
            end
    end.

%% Update frame-slot MIR copy-IDs (`< 0`) in `tm1` for memory store `ins` at `j` using pre-instruction `st`.
% local
% -spec xav_a64_csp_tmap_store(list(), map(), list(), integer()) -> map().
xav_a64_csp_tmap_store(St, Tm1, Ins, J) ->
    case (xav_a64_dyn_store_base(Ins) >= 0) of
        true -> xav_a64_csp_tmap_kill_stk(Tm1, true, 0, 0);
        false ->
            {values, IsSt, Base, Lo, Hi} = xav_a64_store_span(Ins),
            case (not al_truthy(IsSt)) of
                true -> Tm1;
                false -> case ((Base =:= 28) andalso (al_at(St, 28) =:= [tc | 0])) of
                    true -> Tm1;
                    false -> case ((Base =:= 29) andalso (al_at(St, 29) =:= [f | 0])) of
                        true -> Tm2 = xav_a64_csp_tmap_kill_stk(Tm1, nil, Lo, Hi),
                        Op = al_car(Ins),
                        case (((Op =:= 'stur-x') orelse (Op =:= 'str-x')) andalso
                            (Lo < 0) andalso
                            ((Lo band 7) =:= 0) andalso
                            al_truthy(fixnump(xav_i1(Ins)))) of
                            true -> xav_a64_csp_tmap_link_store(Tm2, xav_i1(Ins), Lo, J, xav_i1(Ins));
                            false -> case ((Op =:= 'stp-off') andalso (Lo < 0) andalso ((Lo band 7) =:= 0)) of
                                true -> R0 = xav_i1(Ins),
                                R1 = xav_i2(Ins),
                                Tm3 = case al_truthy(fixnump(R0)) of
                                    true -> xav_a64_csp_tmap_link_store(Tm2, R0, Lo, J, R0);
                                    false -> Tm2
                                end,
                                case al_truthy(fixnump(R1)) of
                                    true -> xav_a64_csp_tmap_link_store(Tm3, R1, al_wrap((Lo + 8)), J, al_wrap((32 + R1)));
                                    false -> Tm3
                                end;
                                false -> Tm2
                            end
                        end;
                        false -> xav_a64_csp_tmap_kill_stk(Tm1, true, 0, 0)
                    end
                end
            end
    end.

%% Assign fresh MIR copy-ID `100 + j*64 + r` to GPR `r`, first invalidating any existing entry with that same ID.
% local
% -spec xav_a64_csp_tmap_set_fresh(map(), integer(), integer()) -> map().
xav_a64_csp_tmap_set_fresh(Tm, J, R) ->
    case ((R < 0) orelse (R >= 31)) of
        true -> Tm;
        false ->
            Fv = al_wrap((100 + al_wrap((al_wrap((J * 64)) + R)))),
            al_put(xav_a64_csp_tmap_kill_vid(Tm, Fv), al_wrap((300 + R)), Fv)
    end.

%% Assign fresh MIR copy-IDs for every GPR `r` in `[r, 31)` whose bit is set in `wm`.
% local
% -spec xav_a64_csp_tmap_fresh_wm(map(), integer(), integer(), integer()) -> map().
xav_a64_csp_tmap_fresh_wm(Tm, Wm, J, R) ->
    case ((R >= 31) orelse (Wm =:= 0)) of
        true -> Tm;
        false -> case (not ((Wm band xav_bit(R)) =:= 0)) of
            true -> xav_a64_csp_tmap_fresh_wm(xav_a64_csp_tmap_set_fresh(Tm, J, R), Wm, J, al_wrap((R + 1)));
            false -> xav_a64_csp_tmap_fresh_wm(Tm, Wm, J, al_wrap((R + 1)))
        end
    end.

%% Propagate `tm0` GPR tag-proof mask bits from `rs` to `rd` across `(mov-rr rd rs)` for keys `100..200`.
% local
% -spec xav_a64_csp_tmap_mov_masks(map(), integer(), integer()) -> map().
xav_a64_csp_tmap_mov_masks(Tm, Rd, Rs) ->
    Bs = xav_bit(Rs),
    Bd = xav_bit(Rd),
    al_map_fold(fun(M, K, V) -> case ((K >= 100) andalso
        (K =< 200) andalso
        (not (K =:= al_wrap((100 + Rd)))) andalso
        (not ((V band Bs) =:= 0))) of
        true -> al_put(M, K, (V bor Bd));
        false -> M
    end end, Tm, Tm).

%% Update MV-receive cascade keys `201..204` in `tm` across instruction `ins` (pure MIR, matched to A64-MIR-GC `mv-keep`).
% local
% -spec xav_a64_csp_tmap_mv(list(), map(), map(), list()) -> map().
xav_a64_csp_tmap_mv(St, Tm0, Tm, Ins) ->
    case (not maps:is_key(201, Tm0)) of
        true -> Tm;
        false ->
            Op = al_car(Ins),
            case ((Op =:= 'ldp-off') andalso
                (xav_i3(Ins) =:= 28) andalso
                (xav_i4(Ins) =:= 27) andalso
                (al_at(St, 28) =:= [tc | 0]) andalso
                al_truthy(fixnump(xav_i1(Ins))) andalso
                al_truthy(fixnump(xav_i2(Ins)))) of
                true -> al_put(al_put(Tm, 204, xav_i1(Ins)), 202, xav_i2(Ins));
                false -> case (((Op =:= 'ldr-x') orelse (Op =:= 'ldur-x')) andalso
                    (xav_i2(Ins) =:= 28) andalso
                    (al_at(St, 28) =:= [tc | 0]) andalso
                    al_truthy(fixnump(xav_i1(Ins)))) of
                    true -> case (xav_i3(Ins) =:= 224) of
                        true -> al_put(Tm, 202, xav_i1(Ins));
                        false -> case (xav_i3(Ins) =:= 216) of
                            true -> al_put(Tm, 204, xav_i1(Ins));
                            false -> Tm
                        end
                    end;
                    false -> case ((Op =:= 'cmp-r') andalso
                        al_truthy(fixnump(xav_i1(Ins))) andalso
                        (xav_i2(Ins) =:= 29) andalso
                        (al_at(St, 29) =:= [f | 0]) andalso
                        (al_map_get_or(Tm0, 202, -1) =:= xav_i1(Ins))) of
                        true -> al_put(Tm, 203, 0);
                        false -> case ((Op =:= 'ccmp-i') andalso
                            al_truthy(fixnump(xav_i1(Ins))) andalso
                            al_truthy(fixnump(xav_i2(Ins))) andalso
                            (xav_i3(Ins) =:= 4) andalso
                            is_list(xav_i4(Ins)) andalso
                            maps:is_key(203, Tm0) andalso
                            (al_map_get_or(Tm0, 204, -1) =:= xav_i1(Ins)) andalso
                            al_truthy(begin
                                Prev = maps:get(203, Tm0, nil),
                                K = xav_i2(Ins),
                                Cc = xav_i4(Ins),
                                ((K >= 1) andalso
                                    (K =< 7) andalso
                                    (((Prev =:= 0) andalso ((Cc =:= "eq") orelse (Cc =:= "e"))) orelse
                                        ((Prev > 0) andalso (Cc =:= "gt") andalso (K > Prev))))
                            end)) of
                            true -> al_put(Tm, 203, xav_i2(Ins));
                            false -> case (((Op =:= 'str-x') orelse (Op =:= 'stur-x')) andalso
                                (xav_i2(Ins) =:= 28) andalso
                                ((xav_i3(Ins) =:= 216) orelse (xav_i3(Ins) =:= 224))) of
                                true -> maps:remove(204, maps:remove(203, maps:remove(202, maps:remove(201, Tm))));
                                false -> Tm
                            end
                        end
                    end
                end
            end
    end.

%% Pure-MIR step of `tmap` (slot 67) across instruction `ins` at `j` (clears everything on GC safepoint calls, seeding `201` for `rpfix` MV returns).
% -spec xav_a64_csp_step_tmap(list(), list(), integer(), boolean(), map(), xai_str_int_map()) -> map().
xav_a64_csp_step_tmap(St, Ins, J, SpP, Gcs, Rpfix) ->
    Op = al_car(Ins),
    MvRm = case ((Op =:= bl) andalso is_list(xav_i1(Ins))) of
        true -> ((al_map_get_or(Rpfix, xav_i1(Ins), 0) bsr 11) band 254);
        false -> 0
    end,
    case (al_truthy(member(Op, [bl, blr])) andalso al_truthy(SpP)) of
        true ->
            case (MvRm > 0) of
                true -> al_put(#{}, 201, MvRm);
                false -> #{}
            end;
        false ->
            Tm0 = al_at(St, 67),
            Wm = case al_truthy(member(Op, [bl, blr])) of
                true -> 1074266111;
                false -> case (Op =:= lbl) of
                    true -> 196608;
                    false -> xav_a64_gpr_write_mask(Ins)
                end
            end,
            Fclob = xav_a64_csp_clob_flags_p(Op),
            Kstk = (not ((Wm band xav_bit(29)) =:= 0)),
            Kmv = case member(Op, [bl, blr]) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case Kstk of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            (not ((Wm band xav_bit(28)) =:= 0))
                    end
            end,
            Tm1 = case ((al_len(Tm0) =:= 0) orelse
                ((Wm =:= 0) andalso (not al_truthy(Fclob)) andalso (not al_truthy(Kmv)))) of
                true -> Tm0;
                false ->
                    al_map_fold(fun(M, K, V) -> case (K < 0) of
        true -> case al_truthy(Kstk) of
            true -> M;
            false -> al_put(M, K, V)
        end;
        false -> case (K =:= 200) of
            true -> case al_truthy(Fclob) of
                true -> M;
                false ->
                    Nv = (V band (Wm bxor -1)),
                    case (Nv =:= 0) of
                        true -> M;
                        false -> al_put(M, K, Nv)
                    end
            end;
            false -> case (K =:= 201) of
                true -> case al_truthy(Kmv) of
                    true -> M;
                    false -> al_put(M, K, V)
                end;
                false -> case ((K =:= 202) orelse (K =:= 204)) of
                    true -> case (al_truthy(Kmv) orelse (not ((Wm band xav_bit(V)) =:= 0))) of
                        true -> M;
                        false -> al_put(M, K, V)
                    end;
                    false -> case (K =:= 203) of
                        true -> case (al_truthy(Kmv) orelse al_truthy(Fclob)) of
                            true -> M;
                            false -> al_put(M, K, V)
                        end;
                        false -> case ((K >= 100) andalso (K < 131)) of
                            true -> case (not ((Wm band xav_bit(al_wrap((K - 100)))) =:= 0)) of
                                true -> M;
                                false ->
                                    Nv_1 = (V band (Wm bxor -1)),
                                    case (Nv_1 =:= 0) of
                                        true -> M;
                                        false -> al_put(M, K, Nv_1)
                                    end
                            end;
                            false -> case (K < 31) of
                                true -> case (not ((Wm band xav_bit(K)) =:= 0)) of
                                    true -> M;
                                    false -> al_put(M, K, V)
                                end;
                                false -> case ((K >= 300) andalso (K < 331)) of
                                    true -> case (not ((Wm band xav_bit(al_wrap((K - 300)))) =:= 0)) of
                                        true -> M;
                                        false -> al_put(M, K, V)
                                    end;
                                    false -> al_put(M, K, V)
                                end
                            end
                        end
                    end
                end
            end
        end
    end end, #{}, Tm0)
            end,
            Tm1a = xav_a64_csp_tmap_mv(St, Tm0, xav_a64_csp_tmap_store(St, Tm1, Ins, J), Ins),
            D = xav_i1(Ins),
            case al_truthy(member(Op, [bl, blr])) of
                true -> case (MvRm > 0) of
                    true -> al_put(Tm1a, 201, MvRm);
                    false -> Tm1a
                end;
                false -> case (Op =:= lbl) of
                    true -> Tm1a;
                    false -> case ((Op =:= 'tst-bm') andalso
                        al_truthy(fixnump(D)) andalso
                        (D >= 0) andalso
                        (D < 31) andalso
                        (xav_i2(Ins) =:= 0) andalso
                        (xav_i3(Ins) =:= 2)) of
                        true -> case al_truthy(xav_a64_csp_no_tag0_tok_p(al_at(St, D))) of
                            true -> Tm1a;
                            false ->
                                Gm = case maps:is_key(al_wrap((300 + D)), Tm0) of
                                    true -> (xav_bit(D) bor xav_a64_csp_tmap_vid_gmask(St, Tm0, maps:get(al_wrap((300 + D)), Tm0, nil), -1));
                                    false -> xav_bit(D)
                                end,
                                al_put(Tm1a, 200, Gm)
                        end;
                        false -> case ((Op =:= 'cmp-i') andalso
                            al_truthy(fixnump(D)) andalso
                            (D >= 0) andalso
                            (D < 31) andalso
                            (xav_i2(Ins) =:= 0) andalso
                            maps:is_key(al_wrap((100 + D)), Tm0)) of
                            true -> al_put(Tm1a, 200, maps:get(al_wrap((100 + D)), Tm0, nil));
                            false -> case ((Op =:= 'and-bm') andalso
                                al_truthy(fixnump(D)) andalso
                                (D >= 0) andalso
                                (D < 31) andalso
                                al_truthy(fixnump(xav_i2(Ins))) andalso
                                (xav_i2(Ins) >= 0) andalso
                                (xav_i2(Ins) < 31) andalso
                                (xav_i3(Ins) =:= 0) andalso
                                (xav_i4(Ins) =:= 2)) of
                                true -> Rn = xav_i2(Ins),
                                OkRn = (not al_truthy(xav_a64_csp_no_tag0_tok_p(al_at(St, Rn)))),
                                Vid = case (al_truthy(OkRn) andalso maps:is_key(al_wrap((300 + Rn)), Tm0)) of
                                    true -> maps:get(al_wrap((300 + Rn)), Tm0, nil);
                                    false -> -1
                                end,
                                Tm2 = xav_a64_csp_tmap_set_fresh(Tm1a, J, D),
                                Tm3 = case (Vid >= 0) of
                                    true -> al_put(Tm2, D, Vid);
                                    false -> Tm2
                                end,
                                Gm_1 = case al_truthy(OkRn) of
                                    true ->
                                        (case (not (Rn =:= D)) of
    true -> xav_bit(Rn);
    false -> 0
end bor case (Vid >= 0) of
    true -> xav_a64_csp_tmap_vid_gmask(St, Tm0, Vid, D);
    false -> 0
end);
                                    false -> 0
                                end,
                                case (Gm_1 > 0) of
                                    true -> al_put(Tm3, al_wrap((100 + D)), Gm_1);
                                    false -> Tm3
                                end;
                                false -> case ((Op =:= 'orr-r') andalso
                                    al_truthy(fixnump(D)) andalso
                                    (D >= 0) andalso
                                    (D < 31) andalso
                                    al_truthy(fixnump(xav_i2(Ins))) andalso
                                    al_truthy(fixnump(xav_i3(Ins))) andalso
                                    (xav_i2(Ins) >= 0) andalso
                                    (xav_i2(Ins) < 31) andalso
                                    (xav_i3(Ins) >= 0) andalso
                                    (xav_i3(Ins) < 31) andalso
                                    maps:is_key(al_wrap((100 + xav_i2(Ins))), Tm0) andalso
                                    maps:is_key(al_wrap((100 + xav_i3(Ins))), Tm0)) of
                                    true -> Gm_2 = ((maps:get(al_wrap((100 + xav_i2(Ins))), Tm0, nil) bor maps:get(al_wrap((100 + xav_i3(Ins))), Tm0, nil)) band (xav_bit(D) bxor -1)),
                                    Tm2_1 = xav_a64_csp_tmap_set_fresh(Tm1a, J, D),
                                    case (Gm_2 > 0) of
                                        true -> al_put(Tm2_1, al_wrap((100 + D)), Gm_2);
                                        false -> Tm2_1
                                    end;
                                    false -> case ((Op =:= 'mov-rr') andalso
                                        al_truthy(fixnump(D)) andalso
                                        (D >= 0) andalso
                                        (D < 31) andalso
                                        al_truthy(fixnump(xav_i2(Ins))) andalso
                                        (xav_i2(Ins) >= 0) andalso
                                        (xav_i2(Ins) < 31)) of
                                        true -> Rs = xav_i2(Ins),
                                        Tm2_2 = case maps:is_key(al_wrap((300 + Rs)), Tm0) of
                                            true -> al_put(Tm1a, al_wrap((300 + D)), maps:get(al_wrap((300 + Rs)), Tm0, nil));
                                            false -> case (not (D =:= Rs)) of
                                                true -> Fv = al_wrap((100 + al_wrap((al_wrap((J * 64)) + D)))),
                                                al_put(al_put(xav_a64_csp_tmap_kill_vid(Tm1a, Fv), al_wrap((300 + Rs)), Fv), al_wrap((300 + D)), Fv);
                                                false -> xav_a64_csp_tmap_set_fresh(Tm1a, J, D)
                                            end
                                        end,
                                        Tm3_1 = case maps:is_key(Rs, Tm0) of
                                            true -> al_put(Tm2_2, D, maps:get(Rs, Tm0, nil));
                                            false -> Tm2_2
                                        end,
                                        Tm4 = case maps:is_key(al_wrap((100 + Rs)), Tm0) of
                                            true ->
                                                Mv = (maps:get(al_wrap((100 + Rs)), Tm0, nil) band (xav_bit(D) bxor -1)),
                                                case (Mv =:= 0) of
                                                    true -> Tm3_1;
                                                    false -> al_put(Tm3_1, al_wrap((100 + D)), Mv)
                                                end;
                                            false -> Tm3_1
                                        end,
                                        xav_a64_csp_tmap_mov_masks(Tm4, D, Rs);
                                        false -> case (((Op =:= 'ldur-x') orelse (Op =:= 'ldr-x')) andalso
                                            al_truthy(fixnump(D)) andalso
                                            (D >= 0) andalso
                                            (D < 31) andalso
                                            (xav_i2(Ins) =:= 29) andalso
                                            (al_at(St, 29) =:= [f | 0]) andalso
                                            al_truthy(fixnump(xav_i3(Ins))) andalso
                                            (xav_i3(Ins) < 0)) of
                                            true -> case maps:is_key(xav_i3(Ins), Tm0) of
                                                true -> al_put(Tm1a, al_wrap((300 + D)), maps:get(xav_i3(Ins), Tm0, nil));
                                                false ->
                                                    Fv_1 = al_wrap((100 + al_wrap((al_wrap((J * 64)) + D)))),
                                                    al_put(al_put(xav_a64_csp_tmap_kill_vid(Tm1a, Fv_1), xav_i3(Ins), Fv_1), al_wrap((300 + D)), Fv_1)
                                            end;
                                            false -> case ((Op =:= 'ldp-off') andalso
                                                (xav_i3(Ins) =:= 29) andalso
                                                (al_at(St, 29) =:= [f | 0]) andalso
                                                al_truthy(fixnump(xav_i4(Ins)))) of
                                                true -> O1 = al_wrap((8 * xav_i4(Ins))),
                                                O2 = al_wrap((O1 + 8)),
                                                D1 = xav_i1(Ins),
                                                D2 = xav_i2(Ins),
                                                Tm2_3 = case (not (al_truthy(fixnump(D1)) andalso (D1 >= 0) andalso (D1 < 31))) of
                                                    true -> Tm1a;
                                                    false -> case ((O1 < 0) andalso maps:is_key(O1, Tm0)) of
                                                        true -> al_put(Tm1a, al_wrap((300 + D1)), maps:get(O1, Tm0, nil));
                                                        false -> case (O1 < 0) of
                                                            true -> Fv_2 = al_wrap((100 + al_wrap((al_wrap((J * 64)) + D1)))),
                                                            al_put(al_put(xav_a64_csp_tmap_kill_vid(Tm1a, Fv_2), O1, Fv_2), al_wrap((300 + D1)), Fv_2);
                                                            false -> xav_a64_csp_tmap_set_fresh(Tm1a, J, D1)
                                                        end
                                                    end
                                                end,
                                                case (not (al_truthy(fixnump(D2)) andalso (D2 >= 0) andalso (D2 < 31))) of
                                                    true -> Tm2_3;
                                                    false -> case ((O2 < 0) andalso maps:is_key(O2, Tm0)) of
                                                        true -> al_put(Tm2_3, al_wrap((300 + D2)), maps:get(O2, Tm0, nil));
                                                        false -> case (O2 < 0) of
                                                            true -> Fv_3 = al_wrap((100 + al_wrap((al_wrap((J * 64)) + al_wrap((32 + D2)))))),
                                                            al_put(al_put(xav_a64_csp_tmap_kill_vid(Tm2_3, Fv_3), O2, Fv_3), al_wrap((300 + D2)), Fv_3);
                                                            false -> xav_a64_csp_tmap_set_fresh(Tm2_3, J, D2)
                                                        end
                                                    end
                                                end;
                                                false -> case ((Op =:= csel) andalso
                                                    al_truthy(fixnump(D)) andalso
                                                    (D >= 0) andalso
                                                    (D < 31) andalso
                                                    al_truthy(fixnump(xav_i2(Ins))) andalso
                                                    al_truthy(fixnump(xav_i3(Ins)))) of
                                                    true -> R1 = xav_i2(Ins),
                                                    R2 = xav_i3(Ins),
                                                    Tm2_4 = case ((R1 >= 0) andalso
                                                        (R1 < 31) andalso
                                                        (R2 >= 0) andalso
                                                        (R2 < 31) andalso
                                                        maps:is_key(al_wrap((300 + R1)), Tm0) andalso
                                                        maps:is_key(al_wrap((300 + R2)), Tm0) andalso
                                                        (maps:get(al_wrap((300 + R1)), Tm0, nil) =:= maps:get(al_wrap((300 + R2)), Tm0, nil))) of
                                                        true -> al_put(Tm1a, al_wrap((300 + D)), maps:get(al_wrap((300 + R1)), Tm0, nil));
                                                        false -> xav_a64_csp_tmap_set_fresh(Tm1a, J, D)
                                                    end,
                                                    xav_a64_csp_tmap_csel(St, Tm0, Tm2_4, D, R1, R2, Gcs);
                                                    false -> xav_a64_csp_tmap_fresh_wm(Tm1a, Wm, J, 0)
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

%% Upgrade one token `cur` to a proven tag-000 word (`(f0 . ns)` when named, `'tag0` otherwise), leaving pointer/frame/stale unchanged.
% local
% -spec xav_a64_csp_tok_to_f0(any(), map()) -> atom() | {any(), any()}.
xav_a64_csp_tok_to_f0(Cur, Gcs) ->
    case al_truthy(xav_a64_csp_no_tag0_tok_p(Cur)) of
        true -> Cur;
        false -> case al_pairp(xav_a64_csp_tnames(Cur)) of
            true -> case (al_car(Cur) =:= f0) of
                true -> Cur;
                false -> al_cons(f0, al_cdr(Cur))
            end;
            false -> case al_truthy(xav_a64_csp_tag0_p(Cur, Gcs)) of
                true -> Cur;
                false -> tag0
            end
        end
    end.

%% Refine ONLY GPR `r` in `st` to a proven tag-000 word (never broadcasting to unrelated registers by SSA name).
% -spec xav_a64_csp_refine_reg_one(list(), integer(), map()) -> list().
xav_a64_csp_refine_reg_one(St, R, Gcs) ->
    case ((R < 0) orelse (R >= 31)) of
        true -> St;
        false ->
            Cur = al_at(St, R),
            Nw = xav_a64_csp_tok_to_f0(Cur, Gcs),
            case (Nw =:= Cur) of
                true -> St;
                false -> al_put(St, R, Nw)
            end
    end.

%% Refine every GPR `r` (`[r, 31)`) whose bit is set in `gm` via `xav-a64-csp-refine-reg-one`.
% local
% -spec xav_a64_csp_refine_gmask(list(), integer(), integer(), map()) -> list().
xav_a64_csp_refine_gmask(St, Gm, R, Gcs) ->
    case ((R >= 31) orelse (Gm =:= 0)) of
        true -> St;
        false -> case (not ((Gm band xav_bit(R)) =:= 0)) of
            true -> xav_a64_csp_refine_gmask(xav_a64_csp_refine_reg_one(St, R, Gcs), Gm, al_wrap((R + 1)), Gcs);
            false -> xav_a64_csp_refine_gmask(St, Gm, al_wrap((R + 1)), Gcs)
        end
    end.

%% Upgrade ONLY GPRs (`300..330`) and frame slots (`< 0`) in `st` whose MIR copy-ID in `tmap` equals `vid`.
% -spec xav_a64_csp_refine_vid(list(), integer(), map()) -> list().
xav_a64_csp_refine_vid(St, Vid, Gcs) ->
    case (Vid < 0) of
        true -> St;
        false ->
            Tm = al_at(St, 67),
            S1 = al_map_fold(fun(S, K, V) -> case ((K >= 300) andalso (K < 331) andalso (V =:= Vid)) of
        true -> xav_a64_csp_refine_reg_one(S, al_wrap((K - 300)), Gcs);
        false -> S
    end end, St, Tm),
            M0 = al_at(S1, 64),
            M1 = al_map_fold(fun(M, K_1, V_1) -> case ((K_1 < 0) andalso (V_1 =:= Vid) andalso maps:is_key(K_1, M)) of
        true ->
            Cur = maps:get(K_1, M, nil),
            Nw = xav_a64_csp_tok_to_f0(Cur, Gcs),
            case (Nw =:= Cur) of
                true -> M;
                false -> al_put(M, K_1, Nw)
            end;
        false -> M
    end end, M0, Tm),
            case (M1 =:= M0) of
                true -> S1;
                false -> al_put(S1, 64, M1)
            end
    end.

%% On a proven `r == 0` edge, upgrade ONLY MIR-verified copies of `r`'s `(and-bm r src 0 2)` source (`tmap[r]` and `tmap[100+r]`).
% -spec xav_a64_csp_refine_tmap_zero(list(), integer(), map()) -> list().
xav_a64_csp_refine_tmap_zero(St, R, Gcs) ->
    case ((R < 0) orelse (R >= 31)) of
        true -> St;
        false ->
            Tm = al_at(St, 67),
            Vid = al_map_get_or(Tm, R, -1),
            S1 = case (Vid >= 0) of
                true -> xav_a64_csp_refine_vid(St, Vid, Gcs);
                false -> St
            end,
            Gm = al_map_get_or(Tm, al_wrap((100 + R)), 0),
            case (Gm > 0) of
                true -> xav_a64_csp_refine_gmask(S1, Gm, 0, Gcs);
                false -> S1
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

al_map_fold(Fn, Init, M) when is_function(Fn, 3), is_map(M) ->
    maps:fold(fun(K, V, Acc) -> Fn(Acc, K, V) end, Init, M);
al_map_fold(_, _, _) -> erlang:error(badarg).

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

al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

