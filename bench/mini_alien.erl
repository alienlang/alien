%%%-------------------------------------------------------------------
%%% mini_alien.erl -- Idiomatic, high-performance Erlang/OTP arm for
%%% the Alien head-to-head 4-workload benchmark suite:
%%%   1. parse-audit <aln-file>
%%%   2. eval-symbolic <bench/workload_eval.aln>
%%%   3. parallel-batch <repo-root> <workers>
%%%   4. live-codegen <n-funcs> <iters-per-func>
%%%
%%% Build:
%%%   erlc -Wall -o /tmp bench/mini_alien.erl
%%% Run:
%%%   erl -noshell -pa /tmp -run mini_alien main <subcommand> <args...>
%%%-------------------------------------------------------------------
-module(mini_alien).

-export([main/0, main/1]).

%%%===================================================================
%%% 1. CLI Entrypoint
%%%===================================================================

main() ->
    main([]).

main(["parse-audit", Path]) ->
    cmd_parse_audit(Path),
    halt(0);
main(["eval-symbolic", Path]) ->
    cmd_eval_symbolic(Path),
    halt(0);
main(["parallel-batch", RepoRoot, WorkersStr]) ->
    Workers = parse_cli_int(WorkersStr, "workers"),
    cmd_parallel_batch(RepoRoot, Workers),
    halt(0);
main(["live-codegen", NFuncsStr, ItersStr]) ->
    NFuncs = parse_cli_int(NFuncsStr, "n-funcs"),
    Iters = parse_cli_int(ItersStr, "iters-per-func"),
    case NFuncs < 0 orelse Iters < 0 of
        true ->
            die("n-funcs and iters-per-func must be non-negative", []);
        false ->
            cmd_live_codegen(NFuncs, Iters),
            halt(0)
    end;
main(_) ->
    io:format(
        standard_error,
        "Usage:~n"
        "  mini_alien parse-audit <aln-file>~n"
        "  mini_alien eval-symbolic <bench/workload_eval.aln>~n"
        "  mini_alien parallel-batch <repo-root> <workers>~n"
        "  mini_alien live-codegen <n-funcs> <iters-per-func>~n",
        []
    ),
    halt(2).

parse_cli_int(Str, Label) ->
    try
        list_to_integer(Str)
    catch
        error:badarg ->
            die("invalid integer for ~s: '~s'", [Label, Str])
    end.

die(Fmt, Args) ->
    io:format(standard_error, "mini_alien: error: " ++ Fmt ++ "~n", Args),
    halt(1).

read_file_bin(Path) ->
    case file:read_file(Path) of
        {ok, Bin} -> Bin;
        {error, Reason} -> die("cannot open file '~s': ~p", [Path, Reason])
    end.

%%%===================================================================
%%% 2. Fast Binary S-Expression Parser
%%%
%%% Value representation (zero atom-table allocations for symbols!):
%%%   []               -> nil / ()
%%%   [H | T]          -> cons cell (proper or improper list)
%%%   Bin (binary)     -> ASCII-lowercased symbol (never <<"nil">>)
%%%   Int (integer)    -> arbitrary-precision signed integer
%%%   {str, Bin}       -> string literal
%%%   {vec, Tuple}     -> vector literal #(...)
%%%   Map (map)        -> persistent HAMT map
%%%   {clo, ...}       -> lexical closure
%%%   {bi, Sym}        -> first-class builtin reference
%%%===================================================================

parse_all(Src) ->
    parse_loop(Src, 0, Src, [], 0, []).

parse_loop(<<C, Rest/binary>>, Pos, Src, Acc, QC, Stack)
  when C =:= $\s orelse C =:= $\t orelse C =:= $\n orelse
       C =:= $\r orelse C =:= $\v orelse C =:= $\f ->
    parse_loop(Rest, Pos + 1, Src, Acc, QC, Stack);
parse_loop(<<$;, Rest/binary>>, Pos, Src, Acc, QC, Stack) ->
    skip_comment(Rest, Pos + 1, Src, Acc, QC, Stack);
parse_loop(<<$(, Rest/binary>>, Pos, Src, Acc, QC, Stack) ->
    parse_loop(Rest, Pos + 1, Src, [], 0, [{list, Acc, QC} | Stack]);
parse_loop(<<$), Rest/binary>>, Pos, Src, Acc, 0, [{list, PAcc, PQC} | PStack]) ->
    Val = finish_list(Acc),
    parse_loop(Rest, Pos + 1, Src, push_val(Val, PQC, PAcc), 0, PStack);
parse_loop(<<$), Rest/binary>>, Pos, Src, Acc, 0, [{vec, PAcc, PQC} | PStack]) ->
    Val = {vec, list_to_tuple(lists:reverse(Acc))},
    parse_loop(Rest, Pos + 1, Src, push_val(Val, PQC, PAcc), 0, PStack);
parse_loop(<<$), _/binary>>, _Pos, _Src, _Acc, _QC, _Stack) ->
    die("unexpected ')'", []);
parse_loop(<<$", Rest/binary>>, Pos, Src, Acc, QC, Stack) ->
    scan_str_fast(Rest, Pos + 1, Pos + 1, Src, Acc, QC, Stack);
parse_loop(<<$', Rest/binary>>, Pos, Src, Acc, QC, Stack) ->
    parse_loop(Rest, Pos + 1, Src, Acc, QC + 1, Stack);
parse_loop(<<"#(", Rest/binary>>, Pos, Src, Acc, QC, Stack) ->
    parse_loop(Rest, Pos + 2, Src, [], 0, [{vec, Acc, QC} | Stack]);
parse_loop(<<C, Rest/binary>>, Pos, Src, Acc, QC, Stack) when C >= $a, C =< $z ->
    scan_sym_lower(Rest, Pos + 1, Pos, Src, Acc, QC, Stack);
parse_loop(<<C, Rest/binary>>, Pos, Src, Acc, QC, Stack) when C >= $0, C =< $9 ->
    scan_uint(Rest, Pos + 1, Pos, C - $0, Src, Acc, QC, Stack);
parse_loop(<<$-, C, Rest/binary>>, Pos, Src, Acc, QC, Stack) when C >= $0, C =< $9 ->
    scan_neg_int(Rest, Pos + 2, Pos, C - $0, Src, Acc, QC, Stack);
parse_loop(<<C, Rest/binary>>, Pos, Src, Acc, QC, Stack) when C >= $A, C =< $Z ->
    scan_sym_upper(Rest, Pos + 1, Pos, Src, Acc, QC, Stack);
parse_loop(<<_, Rest/binary>>, Pos, Src, Acc, QC, Stack) ->
    scan_sym_lower(Rest, Pos + 1, Pos, Src, Acc, QC, Stack);
parse_loop(<<>>, _Pos, _Src, Acc, 0, []) ->
    lists:reverse(Acc);
parse_loop(<<>>, _Pos, _Src, _Acc, _QC, _Stack) ->
    die("unexpected EOF", []).

skip_comment(<<$\n, Rest/binary>>, Pos, Src, Acc, QC, Stack) ->
    parse_loop(Rest, Pos + 1, Src, Acc, QC, Stack);
skip_comment(<<_, Rest/binary>>, Pos, Src, Acc, QC, Stack) ->
    skip_comment(Rest, Pos + 1, Src, Acc, QC, Stack);
skip_comment(<<>>, Pos, Src, Acc, QC, Stack) ->
    parse_loop(<<>>, Pos, Src, Acc, QC, Stack).

finish_list([]) ->
    [];
finish_list([Tail, <<".">> | RevHead]) when RevHead =/= [] ->
    lists:reverse(RevHead, Tail);
finish_list(Acc) ->
    lists:reverse(Acc).

push_val(Val, 0, Acc) ->
    [Val | Acc];
push_val(Val, 1, Acc) ->
    [[<<"quote">>, Val] | Acc];
push_val(Val, QC, Acc) ->
    push_val([<<"quote">>, Val], QC - 1, Acc).

%% Dispatch delimiter byte C immediately after emitting atom Val (zero backtracking!).
emit_and_delim(Val, C, Rest, Pos, Src, Acc, QC, Stack)
  when C =:= $\s orelse C =:= $\t orelse C =:= $\n orelse
       C =:= $\r orelse C =:= $\v orelse C =:= $\f ->
    parse_loop(Rest, Pos + 1, Src, push_val(Val, QC, Acc), 0, Stack);
emit_and_delim(Val, $), Rest, Pos, Src, Acc, QC, [{list, PAcc, PQC} | PStack]) ->
    ListVal = finish_list(push_val(Val, QC, Acc)),
    parse_loop(Rest, Pos + 1, Src, push_val(ListVal, PQC, PAcc), 0, PStack);
emit_and_delim(Val, $), Rest, Pos, Src, Acc, QC, [{vec, PAcc, PQC} | PStack]) ->
    VecVal = {vec, list_to_tuple(lists:reverse(push_val(Val, QC, Acc)))},
    parse_loop(Rest, Pos + 1, Src, push_val(VecVal, PQC, PAcc), 0, PStack);
emit_and_delim(_Val, $), _Rest, _Pos, _Src, _Acc, _QC, []) ->
    die("unexpected ')'", []);
emit_and_delim(Val, $(, Rest, Pos, Src, Acc, QC, Stack) ->
    parse_loop(Rest, Pos + 1, Src, [], 0, [{list, push_val(Val, QC, Acc), 0} | Stack]);
emit_and_delim(Val, $;, Rest, Pos, Src, Acc, QC, Stack) ->
    skip_comment(Rest, Pos + 1, Src, push_val(Val, QC, Acc), 0, Stack);
emit_and_delim(Val, $", Rest, Pos, Src, Acc, QC, Stack) ->
    scan_str_fast(Rest, Pos + 1, Pos + 1, Src, push_val(Val, QC, Acc), 0, Stack);
emit_and_delim(Val, $', Rest, Pos, Src, Acc, QC, Stack) ->
    parse_loop(Rest, Pos + 1, Src, push_val(Val, QC, Acc), 1, Stack).

%% Zero-copy fast path for strings without backslash escapes.
scan_str_fast(<<$", Rest/binary>>, Pos, Start, Src, Acc, QC, Stack) ->
    Val = {str, binary:part(Src, Start, Pos - Start)},
    parse_loop(Rest, Pos + 1, Src, push_val(Val, QC, Acc), 0, Stack);
scan_str_fast(<<$\\, Esc, Rest/binary>>, Pos, Start, Src, Acc, QC, Stack) ->
    Prefix = binary:part(Src, Start, Pos - Start),
    scan_str_esc(Rest, Pos + 2, Pos + 2, Src, [unescape_byte(Esc), Prefix], Acc, QC, Stack);
scan_str_fast(<<_, Rest/binary>>, Pos, Start, Src, Acc, QC, Stack) ->
    scan_str_fast(Rest, Pos + 1, Start, Src, Acc, QC, Stack);
scan_str_fast(<<>>, _Pos, _Start, _Src, _Acc, _QC, _Stack) ->
    die("unterminated string literal", []).

scan_str_esc(<<$", Rest/binary>>, Pos, Start, Src, Parts, Acc, QC, Stack) ->
    Parts2 = case Pos > Start of
        true -> [binary:part(Src, Start, Pos - Start) | Parts];
        false -> Parts
    end,
    Val = {str, iolist_to_binary(lists:reverse(Parts2))},
    parse_loop(Rest, Pos + 1, Src, push_val(Val, QC, Acc), 0, Stack);
scan_str_esc(<<$\\, Esc, Rest/binary>>, Pos, Start, Src, Parts, Acc, QC, Stack) ->
    Parts2 = case Pos > Start of
        true -> [unescape_byte(Esc), binary:part(Src, Start, Pos - Start) | Parts];
        false -> [unescape_byte(Esc) | Parts]
    end,
    scan_str_esc(Rest, Pos + 2, Pos + 2, Src, Parts2, Acc, QC, Stack);
scan_str_esc(<<_, Rest/binary>>, Pos, Start, Src, Parts, Acc, QC, Stack) ->
    scan_str_esc(Rest, Pos + 1, Start, Src, Parts, Acc, QC, Stack);
scan_str_esc(<<>>, _Pos, _Start, _Src, _Parts, _Acc, _QC, _Stack) ->
    die("unterminated string literal", []).

unescape_byte($n) -> $\n;
unescape_byte($t) -> $\t;
unescape_byte($r) -> $\r;
unescape_byte($") -> $";
unescape_byte($\\) -> $\\;
unescape_byte(C) -> C.

scan_uint(<<C, Rest/binary>>, Pos, Start, IntAcc, Src, Acc, QC, Stack)
  when C >= $0, C =< $9 ->
    scan_uint(Rest, Pos + 1, Start, IntAcc * 10 + (C - $0), Src, Acc, QC, Stack);
scan_uint(<<C, Rest/binary>>, Pos, _Start, IntAcc, Src, Acc, QC, Stack)
  when C =:= $\s orelse C =:= $\t orelse C =:= $\n orelse
       C =:= $\r orelse C =:= $\v orelse C =:= $\f ->
    parse_loop(Rest, Pos + 1, Src, push_val(IntAcc, QC, Acc), 0, Stack);
scan_uint(<<$), Rest/binary>>, Pos, _Start, IntAcc, Src, Acc, QC, [{list, PAcc, PQC} | PStack]) ->
    ListVal = finish_list(push_val(IntAcc, QC, Acc)),
    parse_loop(Rest, Pos + 1, Src, push_val(ListVal, PQC, PAcc), 0, PStack);
scan_uint(<<C, Rest/binary>>, Pos, _Start, IntAcc, Src, Acc, QC, Stack)
  when C =:= $\s orelse C =:= $\t orelse C =:= $\n orelse
       C =:= $\r orelse C =:= $\v orelse C =:= $\f orelse
       C =:= $( orelse C =:= $) orelse C =:= $; orelse
       C =:= $" orelse C =:= $' ->
    emit_and_delim(IntAcc, C, Rest, Pos, Src, Acc, QC, Stack);
scan_uint(<<>>, Pos, _Start, IntAcc, Src, Acc, QC, Stack) ->
    parse_loop(<<>>, Pos, Src, push_val(IntAcc, QC, Acc), 0, Stack);
scan_uint(<<C, Rest/binary>>, Pos, Start, _IntAcc, Src, Acc, QC, Stack)
  when C >= $A, C =< $Z ->
    scan_sym_upper(Rest, Pos + 1, Start, Src, Acc, QC, Stack);
scan_uint(<<_, Rest/binary>>, Pos, Start, _IntAcc, Src, Acc, QC, Stack) ->
    scan_sym_lower(Rest, Pos + 1, Start, Src, Acc, QC, Stack).

scan_neg_int(<<C, Rest/binary>>, Pos, Start, IntAcc, Src, Acc, QC, Stack)
  when C >= $0, C =< $9 ->
    scan_neg_int(Rest, Pos + 1, Start, IntAcc * 10 + (C - $0), Src, Acc, QC, Stack);
scan_neg_int(<<C, Rest/binary>>, Pos, _Start, IntAcc, Src, Acc, QC, Stack)
  when C =:= $\s orelse C =:= $\t orelse C =:= $\n orelse
       C =:= $\r orelse C =:= $\v orelse C =:= $\f ->
    parse_loop(Rest, Pos + 1, Src, push_val(-IntAcc, QC, Acc), 0, Stack);
scan_neg_int(<<$), Rest/binary>>, Pos, _Start, IntAcc, Src, Acc, QC, [{list, PAcc, PQC} | PStack]) ->
    ListVal = finish_list(push_val(-IntAcc, QC, Acc)),
    parse_loop(Rest, Pos + 1, Src, push_val(ListVal, PQC, PAcc), 0, PStack);
scan_neg_int(<<C, Rest/binary>>, Pos, _Start, IntAcc, Src, Acc, QC, Stack)
  when C =:= $\s orelse C =:= $\t orelse C =:= $\n orelse
       C =:= $\r orelse C =:= $\v orelse C =:= $\f orelse
       C =:= $( orelse C =:= $) orelse C =:= $; orelse
       C =:= $" orelse C =:= $' ->
    emit_and_delim(-IntAcc, C, Rest, Pos, Src, Acc, QC, Stack);
scan_neg_int(<<>>, Pos, _Start, IntAcc, Src, Acc, QC, Stack) ->
    parse_loop(<<>>, Pos, Src, push_val(-IntAcc, QC, Acc), 0, Stack);
scan_neg_int(<<C, Rest/binary>>, Pos, Start, _IntAcc, Src, Acc, QC, Stack)
  when C >= $A, C =< $Z ->
    scan_sym_upper(Rest, Pos + 1, Start, Src, Acc, QC, Stack);
scan_neg_int(<<_, Rest/binary>>, Pos, Start, _IntAcc, Src, Acc, QC, Stack) ->
    scan_sym_lower(Rest, Pos + 1, Start, Src, Acc, QC, Stack).

scan_sym_lower(<<C, Rest/binary>>, Pos, Start, Src, Acc, QC, Stack)
  when C =:= $\s orelse C =:= $\t orelse C =:= $\n orelse
       C =:= $\r orelse C =:= $\v orelse C =:= $\f ->
    Val = slice_sym_lower(Src, Start, Pos - Start),
    parse_loop(Rest, Pos + 1, Src, push_val(Val, QC, Acc), 0, Stack);
scan_sym_lower(<<$), Rest/binary>>, Pos, Start, Src, Acc, QC, [{list, PAcc, PQC} | PStack]) ->
    Val = slice_sym_lower(Src, Start, Pos - Start),
    ListVal = finish_list(push_val(Val, QC, Acc)),
    parse_loop(Rest, Pos + 1, Src, push_val(ListVal, PQC, PAcc), 0, PStack);
scan_sym_lower(<<C, Rest/binary>>, Pos, Start, Src, Acc, QC, Stack)
  when C =:= $\s orelse C =:= $\t orelse C =:= $\n orelse
       C =:= $\r orelse C =:= $\v orelse C =:= $\f orelse
       C =:= $( orelse C =:= $) orelse C =:= $; orelse
       C =:= $" orelse C =:= $' ->
    Val = slice_sym_lower(Src, Start, Pos - Start),
    emit_and_delim(Val, C, Rest, Pos, Src, Acc, QC, Stack);
scan_sym_lower(<<>>, Pos, Start, Src, Acc, QC, Stack) ->
    Val = slice_sym_lower(Src, Start, Pos - Start),
    parse_loop(<<>>, Pos, Src, push_val(Val, QC, Acc), 0, Stack);
scan_sym_lower(<<C, Rest/binary>>, Pos, Start, Src, Acc, QC, Stack)
  when C >= $A, C =< $Z ->
    scan_sym_upper(Rest, Pos + 1, Start, Src, Acc, QC, Stack);
scan_sym_lower(<<_, Rest/binary>>, Pos, Start, Src, Acc, QC, Stack) ->
    scan_sym_lower(Rest, Pos + 1, Start, Src, Acc, QC, Stack).

scan_sym_upper(<<C, Rest/binary>>, Pos, Start, Src, Acc, QC, Stack)
  when C =:= $\s orelse C =:= $\t orelse C =:= $\n orelse
       C =:= $\r orelse C =:= $\v orelse C =:= $\f ->
    Val = slice_sym_upper(Src, Start, Pos - Start),
    parse_loop(Rest, Pos + 1, Src, push_val(Val, QC, Acc), 0, Stack);
scan_sym_upper(<<$), Rest/binary>>, Pos, Start, Src, Acc, QC, [{list, PAcc, PQC} | PStack]) ->
    Val = slice_sym_upper(Src, Start, Pos - Start),
    ListVal = finish_list(push_val(Val, QC, Acc)),
    parse_loop(Rest, Pos + 1, Src, push_val(ListVal, PQC, PAcc), 0, PStack);
scan_sym_upper(<<C, Rest/binary>>, Pos, Start, Src, Acc, QC, Stack)
  when C =:= $\s orelse C =:= $\t orelse C =:= $\n orelse
       C =:= $\r orelse C =:= $\v orelse C =:= $\f orelse
       C =:= $( orelse C =:= $) orelse C =:= $; orelse
       C =:= $" orelse C =:= $' ->
    Val = slice_sym_upper(Src, Start, Pos - Start),
    emit_and_delim(Val, C, Rest, Pos, Src, Acc, QC, Stack);
scan_sym_upper(<<>>, Pos, Start, Src, Acc, QC, Stack) ->
    Val = slice_sym_upper(Src, Start, Pos - Start),
    parse_loop(<<>>, Pos, Src, push_val(Val, QC, Acc), 0, Stack);
scan_sym_upper(<<_, Rest/binary>>, Pos, Start, Src, Acc, QC, Stack) ->
    scan_sym_upper(Rest, Pos + 1, Start, Src, Acc, QC, Stack).

slice_sym_lower(Src, Start, 3) ->
    case binary:part(Src, Start, 3) of
        <<"nil">> -> [];
        Tok -> Tok
    end;
slice_sym_lower(Src, Start, Len) ->
    binary:part(Src, Start, Len).

slice_sym_upper(Src, Start, Len) ->
    case ascii_downcase(binary:part(Src, Start, Len)) of
        <<"nil">> -> [];
        Tok -> Tok
    end.

ascii_downcase(Bin) ->
    << <<(if C >= $A, C =< $Z -> C + 32; true -> C end)>> || <<C>> <= Bin >>.

%%%===================================================================
%%% 3. Representation-Independent AST Node Counter & S-Exp Formatter
%%%===================================================================

count_node([_ | _] = L, Acc) ->
    count_list(L, Acc + 1);
count_node({vec, T}, Acc) ->
    count_tuple(T, tuple_size(T), Acc + 1);
count_node(_, Acc) ->
    Acc + 1.

count_list([H | T], Acc) ->
    count_list(T, count_node(H, Acc));
count_list([], Acc) ->
    Acc;
count_list(Tail, Acc) ->
    count_node(Tail, Acc).

count_tuple(_T, 0, Acc) ->
    Acc;
count_tuple(T, I, Acc) ->
    count_tuple(T, I - 1, count_node(element(I, T), Acc)).

count_forms_stats([], Defuns, Forms, Nodes) ->
    {Defuns, Forms, Nodes};
count_forms_stats([F | Rest], Defuns, Forms, Nodes) ->
    N2 = count_node(F, Nodes),
    D2 = case F of
        [H, _, _ | _] when H =:= <<"defun">>;
                           H =:= <<"defun-local">>;
                           H =:= <<"def">>;
                           H =:= <<"def-">> ->
            Defuns + 1;
        _ ->
            Defuns
    end,
    count_forms_stats(Rest, D2, Forms + 1, N2).

format_sexp([]) ->
    <<"nil">>;
format_sexp(Int) when is_integer(Int) ->
    integer_to_binary(Int);
format_sexp(Sym) when is_binary(Sym) ->
    Sym;
format_sexp({str, S}) ->
    [$", escape_str(S), $"];
format_sexp([H | T]) ->
    [$(, format_sexp(H), format_list_tail(T), $)];
format_sexp({vec, Tuple}) ->
    case tuple_size(Tuple) of
        0 -> <<"#()">>;
        N -> [<<"#(">>, format_vec_elems(Tuple, 1, N), $)]
    end;
format_sexp({clo, _, _, _, _}) ->
    <<"#<closure>">>;
format_sexp({bi, _}) ->
    <<"#<builtin>">>;
format_sexp(M) when is_map(M) ->
    <<"#<map>">>.

format_list_tail([]) ->
    [];
format_list_tail([H | T]) ->
    [$\s, format_sexp(H) | format_list_tail(T)];
format_list_tail(Tail) ->
    [<<" . ">>, format_sexp(Tail)].

format_vec_elems(Tuple, N, N) ->
    format_sexp(element(N, Tuple));
format_vec_elems(Tuple, I, N) ->
    [format_sexp(element(I, Tuple)), $\s | format_vec_elems(Tuple, I + 1, N)].

escape_str(Bin) ->
    escape_str_loop(Bin, []).

escape_str_loop(<<>>, Acc) ->
    lists:reverse(Acc);
escape_str_loop(<<$", Rest/binary>>, Acc) ->
    escape_str_loop(Rest, [<<"\\\"">> | Acc]);
escape_str_loop(<<$\\, Rest/binary>>, Acc) ->
    escape_str_loop(Rest, [<<"\\\\">> | Acc]);
escape_str_loop(<<$\n, Rest/binary>>, Acc) ->
    escape_str_loop(Rest, [<<"\\n">> | Acc]);
escape_str_loop(<<$\t, Rest/binary>>, Acc) ->
    escape_str_loop(Rest, [<<"\\t">> | Acc]);
escape_str_loop(<<$\r, Rest/binary>>, Acc) ->
    escape_str_loop(Rest, [<<"\\r">> | Acc]);
escape_str_loop(<<C, Rest/binary>>, Acc) ->
    escape_str_loop(Rest, [C | Acc]).

%%%===================================================================
%%% 4. Workload 1: Static Auditor (parse-audit)
%%%===================================================================

init_audit_symkind() ->
    Builtins = [
        <<"cons">>, <<"car">>, <<"cdr">>, <<"cadr">>, <<"cddr">>, <<"caar">>, <<"cdar">>,
        <<"list">>, <<"null">>, <<"not">>, <<"pairp">>, <<"symbolp">>, <<"stringp">>,
        <<"numberp">>, <<"functionp">>, <<"eq">>, <<"equal">>, <<"append">>, <<"reverse">>,
        <<"length">>, <<"nth">>, <<"elt">>, <<"assoc">>, <<"member">>,
        <<"+">>, <<"-">>, <<"*">>, <<"/">>, <<"mod">>, <<"<">>, <<">">>, <<"<=">>, <<">=">>, <<"=">>,
        <<"string-length">>, <<"string-ref">>, <<"substring">>, <<"string-append">>,
        <<"string-downcase">>, <<"char-code">>, <<"symbol-to-string">>, <<"string-to-symbol">>,
        <<"string-to-number">>, <<"number-to-string">>, <<"format-sexp">>, <<"parse-lisp">>,
        <<"format-program">>, <<"print">>, <<"print-err">>, <<"read-file">>, <<"write-file">>,
        <<"cli-args">>, <<"apply">>, <<"funcall">>, <<"error">>,
        <<"vec">>, <<"vec-ref">>, <<"vec-set">>, <<"vec-len">>, <<"vecp">>,
        <<"make-map">>, <<"map-get">>, <<"map-put">>, <<"map-del">>, <<"map-has">>,
        <<"map-len">>, <<"map-keys">>, <<"mapp">>,
        <<"bytes-byte">>, <<"bytes-u32">>, <<"bytes-u64">>, <<"bytes-concat">>,
        <<"bytes-patch-u32">>, <<"bytes-write-file">>, <<"bytes-u32-at">>, <<"bytes-u64-at">>,
        <<"char-code-at">>, <<"string-eq-at">>, <<"string-find">>, <<"string-join">>,
        <<"xa-jit-call">>,
        <<"fx+">>, <<"fx-">>, <<"fx*">>, <<"fx/">>, <<"fxmod">>,
        <<"fx<">>, <<"fx>">>, <<"fx<=">>, <<"fx>=">>, <<"fx=">>,
        <<"fxand">>, <<"fxor">>, <<"fxxor">>, <<"fxshl">>, <<"fxshr">>,
        <<"spawn">>, <<"self">>, <<"pidp">>, <<"send">>, <<"recv">>, <<"recv-timeout">>,
        <<"monitor">>, <<"node-listen">>, <<"node-connect">>, <<"make-pid">>,
        <<"sys-argv">>, <<"sys-stat">>, <<"sys-mkdir">>, <<"sys-rename">>, <<"sys-unlink">>,
        <<"sys-time-ns">>, <<"sys-readdir">>, <<"sys-exec">>,
        <<"len">>, <<"at">>, <<"put">>, <<"str">>, <<"sym">>, <<"int">>, <<"cat">>,
        <<"sub">>, <<"byte">>, <<"get">>, <<"has">>, <<"del">>, <<"map">>
    ],
    M0 = lists:foldl(fun(B, M) -> M#{B => builtin} end, #{}, Builtins),
    Specials = [
        {<<"quote">>, quote},
        {<<"if">>, special},
        {<<"let">>, 'let'},
        {<<"let*">>, 'let*'},
        {<<"and">>, special},
        {<<"or">>, special},
        {<<"cond">>, 'cond'},
        {<<"case">>, 'case'},
        {<<"lambda">>, lambda},
        {<<"progn">>, special},
        {<<"setq">>, special},
        {<<"while">>, special},
        {<<"catch-return">>, special},
        {<<"return-val">>, special},
        {<<"values">>, special},
        {<<"mv-let">>, mv_let},
        {<<"bind">>, mv_let},
        {<<"defun">>, special},
        {<<"defun-local">>, special},
        {<<"def">>, special},
        {<<"def-">>, special},
        {<<"struct">>, special},
        {<<"defvar">>, special},
        {<<"export">>, special}
    ],
    lists:foldl(fun({S, Kind}, M) -> M#{S => Kind} end, M0, Specials).

is_special_kind(Kind) ->
    Kind =:= special orelse Kind =:= quote orelse Kind =:= 'let' orelse
    Kind =:= 'let*' orelse Kind =:= lambda orelse Kind =:= mv_let orelse
    Kind =:= 'cond' orelse Kind =:= 'case'.

cons_len(L) ->
    cons_len(L, 0).

cons_len([_ | T], N) ->
    cons_len(T, N + 1);
cons_len(_, N) ->
    N.

audit_scan_top([], SymKind, Defuns, NDefuns, NForms, Nodes) ->
    {SymKind, Defuns, NDefuns, NForms, Nodes};
audit_scan_top([F | Rest], SymKind, Defuns, NDefuns, NForms, Nodes) ->
    Nodes2 = count_node(F, Nodes),
    case F of
        [H, Name, Params | Body]
          when (H =:= <<"defun">> orelse H =:= <<"defun-local">> orelse
                H =:= <<"def">> orelse H =:= <<"def-">>),
               is_binary(Name) ->
            Arity = cons_len(Params),
            SymKind2 = case maps:get(Name, SymKind, undefined) of
                K when K =/= undefined ->
                    case is_special_kind(K) of
                        true -> SymKind;
                        false -> SymKind#{Name => Arity}
                    end;
                undefined ->
                    SymKind#{Name => Arity}
            end,
            audit_scan_top(
                Rest, SymKind2, [{Params, Body} | Defuns],
                NDefuns + 1, NForms + 1, Nodes2
            );
        [<<"defvar">>, Name | _] when is_binary(Name) ->
            SymKind2 = case is_map_key(Name, SymKind) of
                true -> SymKind;
                false -> SymKind#{Name => global}
            end,
            audit_scan_top(Rest, SymKind2, Defuns, NDefuns, NForms + 1, Nodes2);
        _ ->
            audit_scan_top(Rest, SymKind, Defuns, NDefuns, NForms + 1, Nodes2)
    end.

bind_param_list([V | T], Bound) when is_binary(V) ->
    Bound2 = case is_map_key(V, Bound) of
        true -> Bound;
        false -> Bound#{V => true}
    end,
    bind_param_list(T, Bound2);
bind_param_list([_ | T], Bound) ->
    bind_param_list(T, Bound);
bind_param_list(_, Bound) ->
    Bound.

audit_defuns([], Issues, _SymKind) ->
    Issues;
audit_defuns([{Params, Body} | Rest], Issues, SymKind) ->
    Bound = bind_param_list(Params, #{}),
    Issues2 = audit_list(Body, Bound, Issues, SymKind),
    audit_defuns(Rest, Issues2, SymKind).

audit_list([H | T], Bound, Issues, SymKind) ->
    Issues2 = audit_expr(H, Bound, Issues, SymKind),
    audit_list(T, Bound, Issues2, SymKind);
audit_list([], _Bound, Issues, _SymKind) ->
    Issues;
audit_list(Tail, Bound, Issues, SymKind) ->
    audit_expr(Tail, Bound, Issues, SymKind).

audit_tuple(_T, 0, _Bound, Issues, _SymKind) ->
    Issues;
audit_tuple(T, I, Bound, Issues, SymKind) ->
    Issues2 = audit_expr(element(I, T), Bound, Issues, SymKind),
    audit_tuple(T, I - 1, Bound, Issues2, SymKind).

audit_expr([Head | Args], Bound, Issues, SymKind) when is_binary(Head) ->
    audit_call(Head, Args, Bound, Issues, SymKind);
audit_expr([Head | Args], Bound, Issues, SymKind) ->
    Issues2 = audit_expr(Head, Bound, Issues, SymKind),
    audit_list(Args, Bound, Issues2, SymKind);
audit_expr(<<"t">>, _Bound, Issues, _SymKind) ->
    Issues;
audit_expr(Sym, Bound, Issues, SymKind) when is_binary(Sym) ->
    case is_map_key(Sym, Bound) of
        true ->
            Issues;
        false ->
            case maps:get(Sym, SymKind, unknown) of
                K when is_integer(K); K =:= builtin; K =:= global ->
                    Issues;
                _ ->
                    Issues + 1
            end
    end;
audit_expr({vec, Tuple}, Bound, Issues, SymKind) ->
    audit_tuple(Tuple, tuple_size(Tuple), Bound, Issues, SymKind);
audit_expr(_, _Bound, Issues, _SymKind) ->
    Issues.

%% Direct fast-path matching for the most frequent special forms.
audit_call(<<"quote">>, _Args, _Bound, Issues, _SymKind) ->
    Issues;
audit_call(<<"if">>, Args, Bound, Issues, SymKind) ->
    audit_list(Args, Bound, Issues, SymKind);
audit_call(<<"and">>, Args, Bound, Issues, SymKind) ->
    audit_list(Args, Bound, Issues, SymKind);
audit_call(<<"or">>, Args, Bound, Issues, SymKind) ->
    audit_list(Args, Bound, Issues, SymKind);
audit_call(<<"progn">>, Args, Bound, Issues, SymKind) ->
    audit_list(Args, Bound, Issues, SymKind);
audit_call(<<"let">>, [Bindings | Body], Bound, Issues, SymKind) ->
    {Bound2, Issues2} = audit_let(Bindings, Bound, Bound, Issues, SymKind),
    audit_list(Body, Bound2, Issues2, SymKind);
audit_call(<<"let">>, _, _Bound, Issues, _SymKind) ->
    Issues;
audit_call(<<"let*">>, [Bindings | Body], Bound, Issues, SymKind) ->
    {Bound2, Issues2} = audit_letstar(Bindings, Bound, Issues, SymKind),
    audit_list(Body, Bound2, Issues2, SymKind);
audit_call(<<"let*">>, _, _Bound, Issues, _SymKind) ->
    Issues;
audit_call(<<"cond">>, Args, Bound, Issues, SymKind) ->
    audit_cond(Args, Bound, Issues, SymKind);
audit_call(<<"case">>, [Expr | Clauses], Bound, Issues, SymKind) ->
    Issues2 = audit_expr(Expr, Bound, Issues, SymKind),
    audit_case(Clauses, Bound, Issues2, SymKind);
audit_call(<<"case">>, _, _Bound, Issues, _SymKind) ->
    Issues;
audit_call(<<"lambda">>, [Params | Body], Bound, Issues, SymKind) ->
    Bound2 = bind_param_list(Params, Bound),
    audit_list(Body, Bound2, Issues, SymKind);
audit_call(<<"lambda">>, _, _Bound, Issues, _SymKind) ->
    Issues;
audit_call(Head, [Vars, Prod | Body], Bound, Issues, SymKind)
  when Head =:= <<"mv-let">>; Head =:= <<"bind">> ->
    Issues2 = audit_expr(Prod, Bound, Issues, SymKind),
    Bound2 = bind_param_list(Vars, Bound),
    audit_list(Body, Bound2, Issues2, SymKind);
audit_call(Head, _, _Bound, Issues, _SymKind)
  when Head =:= <<"mv-let">>; Head =:= <<"bind">> ->
    Issues;
audit_call(Head, Args, Bound, Issues, SymKind) ->
    case maps:get(Head, SymKind, unknown) of
        special ->
            audit_list(Args, Bound, Issues, SymKind);
        Arity when is_integer(Arity) ->
            Issues1 = case is_map_key(Head, Bound) orelse cons_len(Args) =/= Arity of
                true -> Issues + 1;
                false -> Issues
            end,
            audit_list(Args, Bound, Issues1, SymKind);
        builtin ->
            Issues1 = case is_map_key(Head, Bound) of
                true -> Issues + 1;
                false -> Issues
            end,
            audit_list(Args, Bound, Issues1, SymKind);
        _ ->
            %% global or unknown callee
            audit_list(Args, Bound, Issues + 1, SymKind)
    end.

audit_let([B | Rest], OldBound, NewBound, Issues, SymKind) ->
    case B of
        [V | BRest] ->
            Issues2 = case BRest of
                [Rhs | _] -> audit_expr(Rhs, OldBound, Issues, SymKind);
                _ -> Issues
            end,
            NewBound2 = case is_binary(V) andalso not is_map_key(V, NewBound) of
                true -> NewBound#{V => true};
                false -> NewBound
            end,
            audit_let(Rest, OldBound, NewBound2, Issues2, SymKind);
        V when is_binary(V) ->
            NewBound2 = case is_map_key(V, NewBound) of
                true -> NewBound;
                false -> NewBound#{V => true}
            end,
            audit_let(Rest, OldBound, NewBound2, Issues, SymKind);
        _ ->
            audit_let(Rest, OldBound, NewBound, Issues, SymKind)
    end;
audit_let(_, _OldBound, NewBound, Issues, _SymKind) ->
    {NewBound, Issues}.

audit_letstar([B | Rest], CurBound, Issues, SymKind) ->
    case B of
        [V | BRest] ->
            Issues2 = case BRest of
                [Rhs | _] -> audit_expr(Rhs, CurBound, Issues, SymKind);
                _ -> Issues
            end,
            CurBound2 = case is_binary(V) andalso not is_map_key(V, CurBound) of
                true -> CurBound#{V => true};
                false -> CurBound
            end,
            audit_letstar(Rest, CurBound2, Issues2, SymKind);
        V when is_binary(V) ->
            CurBound2 = case is_map_key(V, CurBound) of
                true -> CurBound;
                false -> CurBound#{V => true}
            end,
            audit_letstar(Rest, CurBound2, Issues, SymKind);
        _ ->
            audit_letstar(Rest, CurBound, Issues, SymKind)
    end;
audit_letstar(_, CurBound, Issues, _SymKind) ->
    {CurBound, Issues}.

audit_cond([Cl | Rest], Bound, Issues, SymKind) ->
    Issues2 = case Cl of
        [_ | _] -> audit_list(Cl, Bound, Issues, SymKind);
        _ -> audit_expr(Cl, Bound, Issues, SymKind)
    end,
    audit_cond(Rest, Bound, Issues2, SymKind);
audit_cond(_, _Bound, Issues, _SymKind) ->
    Issues.

audit_case([[_Datum | ClBody] | Rest], Bound, Issues, SymKind) ->
    Issues2 = audit_list(ClBody, Bound, Issues, SymKind),
    audit_case(Rest, Bound, Issues2, SymKind);
audit_case([_ | Rest], Bound, Issues, SymKind) ->
    audit_case(Rest, Bound, Issues, SymKind);
audit_case(_, _Bound, Issues, _SymKind) ->
    Issues.

cmd_parse_audit(Path) ->
    Src = read_file_bin(Path),
    _ = erlang:process_flag(min_heap_size, min(16000000, max(65536, byte_size(Src) * 2))),
    Forms = parse_all(Src),
    SymKind0 = init_audit_symkind(),
    {SymKind, Defuns, NDefuns, NForms, Nodes} =
        audit_scan_top(Forms, SymKind0, [], 0, 0, 0),
    Issues = audit_defuns(Defuns, 0, SymKind),
    io:format(
        "AUDIT defuns=~B forms=~B nodes=~B issues=~B~n",
        [NDefuns, NForms, Nodes, Issues]
    ).

%%%===================================================================
%%% 5. Workload 2: Native BEAM Tail-Recursive Symbolic Evaluator
%%%===================================================================

lookup_lex(Sym, Lex) ->
    lookup_lex(Sym, Lex, 0).

lookup_lex(_Sym, [], _Depth) ->
    not_found;
lookup_lex(Sym, [FrameSyms | Rest], Depth) ->
    case find_slot(Sym, FrameSyms, 1) of
        not_found -> lookup_lex(Sym, Rest, Depth + 1);
        Slot when Depth =:= 0 -> {l0, Slot};
        Slot -> {lex, Depth, Slot}
    end.

find_slot(_Sym, [], _Idx) ->
    not_found;
find_slot(Sym, [Sym | _], Idx) ->
    Idx;
find_slot(Sym, [_ | Rest], Idx) ->
    find_slot(Sym, Rest, Idx + 1).

prep_body([], _Lex, _FnMap) ->
    [];
prep_body([E], Lex, FnMap) ->
    prep_expr(E, Lex, FnMap);
prep_body(Exprs, Lex, FnMap) ->
    {progn_e, [prep_expr(E, Lex, FnMap) || E <- Exprs]}.

prep_expr(<<"t">>, _Lex, _FnMap) ->
    <<"t">>;
prep_expr(Sym, Lex, _FnMap) when is_binary(Sym) ->
    case lookup_lex(Sym, Lex) of
        not_found -> {glob, Sym};
        Loc -> Loc
    end;
prep_expr(Int, _Lex, _FnMap) when is_integer(Int) ->
    Int;
prep_expr([], _Lex, _FnMap) ->
    [];
prep_expr({str, _} = S, _Lex, _FnMap) ->
    {lit, S};
prep_expr({vec, _} = V, _Lex, _FnMap) ->
    {lit, V};
prep_expr([<<"quote">>, Datum | _], _Lex, _FnMap) ->
    {lit, Datum};
prep_expr([<<"if">>, Cond, Then], Lex, FnMap) ->
    {if_e, prep_expr(Cond, Lex, FnMap), prep_expr(Then, Lex, FnMap), []};
prep_expr([<<"if">>, Cond, Then, Else | _], Lex, FnMap) ->
    {if_e,
     prep_expr(Cond, Lex, FnMap),
     prep_expr(Then, Lex, FnMap),
     prep_expr(Else, Lex, FnMap)};
prep_expr([<<"let">>, RawBindings | Body], Lex, FnMap) ->
    Bindings = case is_list(RawBindings) of true -> RawBindings; false -> [] end,
    Vars = [hd(B) || B <- Bindings],
    Rhss = [case B of [_, R | _] -> prep_expr(R, Lex, FnMap); _ -> [] end || B <- Bindings],
    BodyE = prep_body(Body, [Vars | Lex], FnMap),
    case Rhss of
        [] -> BodyE;
        [R1] -> {let1, R1, BodyE};
        [R1, R2] -> {let2, R1, R2, BodyE};
        [R1, R2, R3] -> {let3, R1, R2, R3, BodyE};
        _ -> {let_n, Rhss, BodyE}
    end;
prep_expr([<<"let*">>, RawBindings | Body], Lex, FnMap) ->
    Bindings = case is_list(RawBindings) of true -> RawBindings; false -> [] end,
    {RevRhss, FinalLex} = lists:foldl(
        fun(B, {AccR, CurLex}) ->
            V = hd(B),
            RhsE = case B of [_, R | _] -> prep_expr(R, CurLex, FnMap); _ -> [] end,
            {[RhsE | AccR], [[V] | CurLex]}
        end,
        {[], Lex},
        Bindings
    ),
    BodyE = prep_body(Body, FinalLex, FnMap),
    case lists:reverse(RevRhss) of
        [] -> BodyE;
        Rhss -> {letstar_e, Rhss, BodyE}
    end;
prep_expr([<<"and">> | Exprs], Lex, FnMap) ->
    {and_e, [prep_expr(E, Lex, FnMap) || E <- Exprs]};
prep_expr([<<"or">> | Exprs], Lex, FnMap) ->
    {or_e, [prep_expr(E, Lex, FnMap) || E <- Exprs]};
prep_expr([<<"cond">> | Clauses], Lex, FnMap) ->
    Prepped = lists:map(
        fun([Test | ClBody]) ->
            TestE = prep_expr(Test, Lex, FnMap),
            case ClBody of
                [] -> {TestE, no_body};
                _ -> {TestE, {body, prep_body(ClBody, Lex, FnMap)}}
            end
        end,
        Clauses
    ),
    {cond_e, Prepped};
prep_expr([<<"lambda">>, RawParams | Body], Lex, FnMap) ->
    Params = case is_list(RawParams) of true -> RawParams; false -> [] end,
    {lambda_e, length(Params), prep_body(Body, [Params | Lex], FnMap)};
prep_expr([<<"progn">> | Exprs], Lex, FnMap) ->
    prep_body(Exprs, Lex, FnMap);
prep_expr([<<"funcall">>, FnE | ArgEs], Lex, FnMap) ->
    PFn = prep_expr(FnE, Lex, FnMap),
    PArgs = [prep_expr(A, Lex, FnMap) || A <- ArgEs],
    case PArgs of
        [] -> {funcall0, PFn};
        [A1] -> {funcall1, PFn, A1};
        [A1, A2] -> {funcall2, PFn, A1, A2};
        _ -> {funcall_n, PFn, PArgs}
    end;
prep_expr([<<"apply">>, FnE | ArgEs], Lex, FnMap) ->
    {apply_e, prep_expr(FnE, Lex, FnMap), [prep_expr(A, Lex, FnMap) || A <- ArgEs]};
prep_expr([Head | ArgEs], Lex, FnMap) when is_binary(Head) ->
    PArgs = [prep_expr(A, Lex, FnMap) || A <- ArgEs],
    case lookup_lex(Head, Lex) of
        not_found ->
            case maps:get(Head, FnMap, undefined) of
                {Idx, _Arity} ->
                    make_user_call(Idx, PArgs);
                undefined ->
                    prep_builtin_call(Head, PArgs)
            end;
        Loc ->
            case PArgs of
                [] -> {funcall0, Loc};
                [A1] -> {funcall1, Loc, A1};
                [A1, A2] -> {funcall2, Loc, A1, A2};
                _ -> {funcall_n, Loc, PArgs}
            end
    end;
prep_expr([Head | ArgEs], Lex, FnMap) ->
    PFn = prep_expr(Head, Lex, FnMap),
    PArgs = [prep_expr(A, Lex, FnMap) || A <- ArgEs],
    {funcall_n, PFn, PArgs}.

make_user_call(Idx, []) -> {call0, Idx};
make_user_call(Idx, [A1]) -> {call1, Idx, A1};
make_user_call(Idx, [A1, A2]) -> {call2, Idx, A1, A2};
make_user_call(Idx, [A1, A2, A3]) -> {call3, Idx, A1, A2, A3};
make_user_call(Idx, [A1, A2, A3, A4]) -> {call4, Idx, A1, A2, A3, A4};
make_user_call(Idx, Args) -> {call_n, Idx, Args}.

prep_builtin_call(<<"+">>, [A, B]) -> {add2, A, B};
prep_builtin_call(<<"fx+">>, [A, B]) -> {add2, A, B};
prep_builtin_call(<<"+">>, [A, B, C]) -> {add3, A, B, C};
prep_builtin_call(<<"-">>, [A, B]) -> {sub2, A, B};
prep_builtin_call(<<"fx-">>, [A, B]) -> {sub2, A, B};
prep_builtin_call(<<"*">>, [A, B]) -> {mul2, A, B};
prep_builtin_call(<<"fx*">>, [A, B]) -> {mul2, A, B};
prep_builtin_call(<<"mod">>, [A, B]) -> {mod2, A, B};
prep_builtin_call(<<"fxmod">>, [A, B]) -> {mod2, A, B};
prep_builtin_call(<<">=">>, [A, B]) -> {ge2, A, B};
prep_builtin_call(<<"fx>=">>, [A, B]) -> {ge2, A, B};
prep_builtin_call(<<"<=">>, [A, B]) -> {le2, A, B};
prep_builtin_call(<<"fx<=">>, [A, B]) -> {le2, A, B};
prep_builtin_call(<<"=">>, [A, B]) -> {num_eq2, A, B};
prep_builtin_call(<<"fx=">>, [A, B]) -> {num_eq2, A, B};
prep_builtin_call(<<"<">>, [A, B]) -> {lt2, A, B};
prep_builtin_call(<<"fx<">>, [A, B]) -> {lt2, A, B};
prep_builtin_call(<<">">>, [A, B]) -> {gt2, A, B};
prep_builtin_call(<<"fx>">>, [A, B]) -> {gt2, A, B};
prep_builtin_call(<<"cons">>, [A, B]) -> {cons_e, A, B};
prep_builtin_call(<<"car">>, [A]) -> {car_e, A};
prep_builtin_call(<<"cdr">>, [A]) -> {cdr_e, A};
prep_builtin_call(<<"cadr">>, [A]) -> {cadr_e, A};
prep_builtin_call(<<"null">>, [A]) -> {null_e, A};
prep_builtin_call(<<"not">>, [A]) -> {null_e, A};
prep_builtin_call(<<"numberp">>, [A]) -> {nump_e, A};
prep_builtin_call(<<"symbolp">>, [A]) -> {symp_e, A};
prep_builtin_call(<<"eq">>, [A, B]) -> {eq_e, A, B};
prep_builtin_call(<<"equal">>, [A, B]) -> {equal_e, A, B};
prep_builtin_call(<<"nth">>, [A, B]) -> {nth_e, A, B};
prep_builtin_call(<<"reverse">>, [A]) -> {rev_e, A};
prep_builtin_call(<<"list">>, [A, B]) -> {list2, A, B};
prep_builtin_call(<<"list">>, [A, B, C]) -> {list3, A, B, C};
prep_builtin_call(<<"make-map">>, []) -> make_map_e;
prep_builtin_call(<<"map-get">>, [M, K]) -> {map_get_e, M, K};
prep_builtin_call(<<"map-put">>, [M, K, V]) -> {map_put_e, M, K, V};
prep_builtin_call(<<"map-len">>, [M]) -> {map_len_e, M};
prep_builtin_call(<<"number-to-string">>, [A]) -> {num_to_str_e, A};
prep_builtin_call(<<"string-append">>, [A, B]) -> {str_append2_e, A, B};
prep_builtin_call(Head, PArgs) -> {builtin_e, Head, PArgs}.

%% Tail-recursive BEAM evaluator (50,000+ tail recursion in O(1) stack!).
eval({l0, Slot}, Frame, _Parent, _Fns, _Ctx) ->
    element(Slot, Frame);
eval(Int, _Frame, _Parent, _Fns, _Ctx) when is_integer(Int) ->
    Int;
eval([], _Frame, _Parent, _Fns, _Ctx) ->
    [];
eval(<<"t">>, _Frame, _Parent, _Fns, _Ctx) ->
    <<"t">>;
eval({lit, Val}, _Frame, _Parent, _Fns, _Ctx) ->
    Val;
eval({lex, Depth, Slot}, _Frame, Parent, _Fns, _Ctx) ->
    lookup_parent(Depth, Slot, Parent);
eval({if_e, Cond, Then, Else}, Frame, Parent, Fns, Ctx) ->
    case eval(Cond, Frame, Parent, Fns, Ctx) of
        [] -> eval(Else, Frame, Parent, Fns, Ctx);
        _ -> eval(Then, Frame, Parent, Fns, Ctx)
    end;
eval({call0, Idx}, _Frame, _Parent, Fns, Ctx) ->
    eval(element(Idx, Fns), {}, undefined, Fns, Ctx);
eval({call1, Idx, A1}, Frame, Parent, Fns, Ctx) ->
    V1 = eval(A1, Frame, Parent, Fns, Ctx),
    eval(element(Idx, Fns), {V1}, undefined, Fns, Ctx);
eval({call2, Idx, A1, A2}, Frame, Parent, Fns, Ctx) ->
    V1 = eval(A1, Frame, Parent, Fns, Ctx),
    V2 = eval(A2, Frame, Parent, Fns, Ctx),
    eval(element(Idx, Fns), {V1, V2}, undefined, Fns, Ctx);
eval({call3, Idx, A1, A2, A3}, Frame, Parent, Fns, Ctx) ->
    V1 = eval(A1, Frame, Parent, Fns, Ctx),
    V2 = eval(A2, Frame, Parent, Fns, Ctx),
    V3 = eval(A3, Frame, Parent, Fns, Ctx),
    eval(element(Idx, Fns), {V1, V2, V3}, undefined, Fns, Ctx);
eval({call4, Idx, A1, A2, A3, A4}, Frame, Parent, Fns, Ctx) ->
    V1 = eval(A1, Frame, Parent, Fns, Ctx),
    V2 = eval(A2, Frame, Parent, Fns, Ctx),
    V3 = eval(A3, Frame, Parent, Fns, Ctx),
    V4 = eval(A4, Frame, Parent, Fns, Ctx),
    eval(element(Idx, Fns), {V1, V2, V3, V4}, undefined, Fns, Ctx);
eval({call_n, Idx, Args}, Frame, Parent, Fns, Ctx) ->
    Vals = eval_args(Args, Frame, Parent, Fns, Ctx),
    eval(element(Idx, Fns), list_to_tuple(Vals), undefined, Fns, Ctx);
eval({add2, A, B}, Frame, Parent, Fns, Ctx) ->
    eval(A, Frame, Parent, Fns, Ctx) + eval(B, Frame, Parent, Fns, Ctx);
eval({add3, A, B, C}, Frame, Parent, Fns, Ctx) ->
    eval(A, Frame, Parent, Fns, Ctx) +
    eval(B, Frame, Parent, Fns, Ctx) +
    eval(C, Frame, Parent, Fns, Ctx);
eval({sub2, A, B}, Frame, Parent, Fns, Ctx) ->
    eval(A, Frame, Parent, Fns, Ctx) - eval(B, Frame, Parent, Fns, Ctx);
eval({mul2, A, B}, Frame, Parent, Fns, Ctx) ->
    eval(A, Frame, Parent, Fns, Ctx) * eval(B, Frame, Parent, Fns, Ctx);
eval({mod2, A, B}, Frame, Parent, Fns, Ctx) ->
    eval(A, Frame, Parent, Fns, Ctx) rem eval(B, Frame, Parent, Fns, Ctx);
eval({ge2, A, B}, Frame, Parent, Fns, Ctx) ->
    case eval(A, Frame, Parent, Fns, Ctx) >= eval(B, Frame, Parent, Fns, Ctx) of
        true -> <<"t">>;
        false -> []
    end;
eval({le2, A, B}, Frame, Parent, Fns, Ctx) ->
    case eval(A, Frame, Parent, Fns, Ctx) =< eval(B, Frame, Parent, Fns, Ctx) of
        true -> <<"t">>;
        false -> []
    end;
eval({num_eq2, A, B}, Frame, Parent, Fns, Ctx) ->
    case eval(A, Frame, Parent, Fns, Ctx) =:= eval(B, Frame, Parent, Fns, Ctx) of
        true -> <<"t">>;
        false -> []
    end;
eval({lt2, A, B}, Frame, Parent, Fns, Ctx) ->
    case eval(A, Frame, Parent, Fns, Ctx) < eval(B, Frame, Parent, Fns, Ctx) of
        true -> <<"t">>;
        false -> []
    end;
eval({gt2, A, B}, Frame, Parent, Fns, Ctx) ->
    case eval(A, Frame, Parent, Fns, Ctx) > eval(B, Frame, Parent, Fns, Ctx) of
        true -> <<"t">>;
        false -> []
    end;
eval({cons_e, A, B}, Frame, Parent, Fns, Ctx) ->
    [eval(A, Frame, Parent, Fns, Ctx) | eval(B, Frame, Parent, Fns, Ctx)];
eval({car_e, A}, Frame, Parent, Fns, Ctx) ->
    case eval(A, Frame, Parent, Fns, Ctx) of
        [H | _] -> H;
        [] -> []
    end;
eval({cdr_e, A}, Frame, Parent, Fns, Ctx) ->
    case eval(A, Frame, Parent, Fns, Ctx) of
        [_ | T] -> T;
        [] -> []
    end;
eval({cadr_e, A}, Frame, Parent, Fns, Ctx) ->
    case eval(A, Frame, Parent, Fns, Ctx) of
        [_, B | _] -> B;
        _ -> []
    end;
eval({null_e, A}, Frame, Parent, Fns, Ctx) ->
    case eval(A, Frame, Parent, Fns, Ctx) of
        [] -> <<"t">>;
        _ -> []
    end;
eval({nump_e, A}, Frame, Parent, Fns, Ctx) ->
    case is_integer(eval(A, Frame, Parent, Fns, Ctx)) of
        true -> <<"t">>;
        false -> []
    end;
eval({symp_e, A}, Frame, Parent, Fns, Ctx) ->
    case is_binary(eval(A, Frame, Parent, Fns, Ctx)) of
        true -> <<"t">>;
        false -> []
    end;
eval({eq_e, A, B}, Frame, Parent, Fns, Ctx) ->
    case eval(A, Frame, Parent, Fns, Ctx) =:= eval(B, Frame, Parent, Fns, Ctx) of
        true -> <<"t">>;
        false -> []
    end;
eval({equal_e, A, B}, Frame, Parent, Fns, Ctx) ->
    case eval(A, Frame, Parent, Fns, Ctx) =:= eval(B, Frame, Parent, Fns, Ctx) of
        true -> <<"t">>;
        false -> []
    end;
eval({nth_e, IdxE, ListE}, Frame, Parent, Fns, Ctx) ->
    lisp_nth(eval(IdxE, Frame, Parent, Fns, Ctx), eval(ListE, Frame, Parent, Fns, Ctx));
eval({rev_e, A}, Frame, Parent, Fns, Ctx) ->
    lists:reverse(eval(A, Frame, Parent, Fns, Ctx));
eval({list2, A, B}, Frame, Parent, Fns, Ctx) ->
    [eval(A, Frame, Parent, Fns, Ctx), eval(B, Frame, Parent, Fns, Ctx)];
eval({list3, A, B, C}, Frame, Parent, Fns, Ctx) ->
    [eval(A, Frame, Parent, Fns, Ctx),
     eval(B, Frame, Parent, Fns, Ctx),
     eval(C, Frame, Parent, Fns, Ctx)];
eval(make_map_e, _Frame, _Parent, _Fns, _Ctx) ->
    #{};
eval({map_get_e, ME, KE}, Frame, Parent, Fns, Ctx) ->
    M = eval(ME, Frame, Parent, Fns, Ctx),
    K = eval(KE, Frame, Parent, Fns, Ctx),
    maps:get(K, M, []);
eval({map_put_e, ME, KE, VE}, Frame, Parent, Fns, Ctx) ->
    M = eval(ME, Frame, Parent, Fns, Ctx),
    K = eval(KE, Frame, Parent, Fns, Ctx),
    V = eval(VE, Frame, Parent, Fns, Ctx),
    M#{K => V};
eval({map_len_e, ME}, Frame, Parent, Fns, Ctx) ->
    map_size(eval(ME, Frame, Parent, Fns, Ctx));
eval({num_to_str_e, A}, Frame, Parent, Fns, Ctx) ->
    {str, integer_to_binary(eval(A, Frame, Parent, Fns, Ctx))};
eval({str_append2_e, A, B}, Frame, Parent, Fns, Ctx) ->
    {str, S1} = eval(A, Frame, Parent, Fns, Ctx),
    {str, S2} = eval(B, Frame, Parent, Fns, Ctx),
    {str, <<S1/binary, S2/binary>>};
eval({cond_e, Clauses}, Frame, Parent, Fns, Ctx) ->
    eval_cond(Clauses, Frame, Parent, Fns, Ctx);
eval({funcall0, FnE}, Frame, Parent, Fns, Ctx) ->
    case eval(FnE, Frame, Parent, Fns, Ctx) of
        {clo, _, Body, CFrame, CParent} ->
            eval(Body, {}, {CFrame, CParent}, Fns, Ctx);
        Other ->
            apply_callable(Other, [], Fns, Ctx)
    end;
eval({funcall1, FnE, A1}, Frame, Parent, Fns, Ctx) ->
    Fn = eval(FnE, Frame, Parent, Fns, Ctx),
    V1 = eval(A1, Frame, Parent, Fns, Ctx),
    case Fn of
        {clo, _, Body, CFrame, CParent} ->
            eval(Body, {V1}, {CFrame, CParent}, Fns, Ctx);
        Other ->
            apply_callable(Other, [V1], Fns, Ctx)
    end;
eval({funcall2, FnE, A1, A2}, Frame, Parent, Fns, Ctx) ->
    Fn = eval(FnE, Frame, Parent, Fns, Ctx),
    V1 = eval(A1, Frame, Parent, Fns, Ctx),
    V2 = eval(A2, Frame, Parent, Fns, Ctx),
    case Fn of
        {clo, _, Body, CFrame, CParent} ->
            eval(Body, {V1, V2}, {CFrame, CParent}, Fns, Ctx);
        Other ->
            apply_callable(Other, [V1, V2], Fns, Ctx)
    end;
eval({funcall_n, FnE, ArgEs}, Frame, Parent, Fns, Ctx) ->
    Fn = eval(FnE, Frame, Parent, Fns, Ctx),
    Vals = eval_args(ArgEs, Frame, Parent, Fns, Ctx),
    apply_callable(Fn, Vals, Fns, Ctx);
eval({apply_e, FnE, ArgEs}, Frame, Parent, Fns, Ctx) ->
    Fn = eval(FnE, Frame, Parent, Fns, Ctx),
    Vals = eval_args(ArgEs, Frame, Parent, Fns, Ctx),
    FlatArgs = flatten_apply_args(Vals),
    apply_callable(Fn, FlatArgs, Fns, Ctx);
eval({let1, R1, Body}, Frame, Parent, Fns, Ctx) ->
    V1 = eval(R1, Frame, Parent, Fns, Ctx),
    eval(Body, {V1}, {Frame, Parent}, Fns, Ctx);
eval({let2, R1, R2, Body}, Frame, Parent, Fns, Ctx) ->
    V1 = eval(R1, Frame, Parent, Fns, Ctx),
    V2 = eval(R2, Frame, Parent, Fns, Ctx),
    eval(Body, {V1, V2}, {Frame, Parent}, Fns, Ctx);
eval({let3, R1, R2, R3, Body}, Frame, Parent, Fns, Ctx) ->
    V1 = eval(R1, Frame, Parent, Fns, Ctx),
    V2 = eval(R2, Frame, Parent, Fns, Ctx),
    V3 = eval(R3, Frame, Parent, Fns, Ctx),
    eval(Body, {V1, V2, V3}, {Frame, Parent}, Fns, Ctx);
eval({let_n, Rhss, Body}, Frame, Parent, Fns, Ctx) ->
    Vals = eval_args(Rhss, Frame, Parent, Fns, Ctx),
    eval(Body, list_to_tuple(Vals), {Frame, Parent}, Fns, Ctx);
eval({letstar_e, Rhss, Body}, Frame, Parent, Fns, Ctx) ->
    eval_letstar(Rhss, Body, Frame, Parent, Fns, Ctx);
eval({and_e, Exprs}, Frame, Parent, Fns, Ctx) ->
    eval_and(Exprs, Frame, Parent, Fns, Ctx);
eval({or_e, Exprs}, Frame, Parent, Fns, Ctx) ->
    eval_or(Exprs, Frame, Parent, Fns, Ctx);
eval({progn_e, Exprs}, Frame, Parent, Fns, Ctx) ->
    eval_progn(Exprs, Frame, Parent, Fns, Ctx);
eval({lambda_e, Arity, Body}, Frame, Parent, _Fns, _Ctx) ->
    {clo, Arity, Body, Frame, Parent};
eval({glob, Sym}, _Frame, _Parent, Fns, {FnMap, Globals}) ->
    case maps:find(Sym, Globals) of
        {ok, Val} ->
            Val;
        error ->
            case maps:find(Sym, FnMap) of
                {ok, {Idx, Arity}} ->
                    {clo, Arity, element(Idx, Fns), undefined, undefined};
                error ->
                    {bi, Sym}
            end
    end;
eval({builtin_e, Head, ArgEs}, Frame, Parent, Fns, Ctx) ->
    Vals = eval_args(ArgEs, Frame, Parent, Fns, Ctx),
    call_builtin(Head, Vals, Fns, Ctx).

lookup_parent(1, Slot, {PFrame, _}) ->
    element(Slot, PFrame);
lookup_parent(D, Slot, {_, PParent}) ->
    lookup_parent(D - 1, Slot, PParent).

eval_args([], _Frame, _Parent, _Fns, _Ctx) ->
    [];
eval_args([E | Rest], Frame, Parent, Fns, Ctx) ->
    [eval(E, Frame, Parent, Fns, Ctx) | eval_args(Rest, Frame, Parent, Fns, Ctx)].

eval_letstar([], Body, Frame, Parent, Fns, Ctx) ->
    eval(Body, Frame, Parent, Fns, Ctx);
eval_letstar([Rhs | Rest], Body, Frame, Parent, Fns, Ctx) ->
    V = eval(Rhs, Frame, Parent, Fns, Ctx),
    eval_letstar(Rest, Body, {V}, {Frame, Parent}, Fns, Ctx).

eval_cond([], _Frame, _Parent, _Fns, _Ctx) ->
    [];
eval_cond([{TestE, ClauseBody} | Rest], Frame, Parent, Fns, Ctx) ->
    case eval(TestE, Frame, Parent, Fns, Ctx) of
        [] ->
            eval_cond(Rest, Frame, Parent, Fns, Ctx);
        Val ->
            case ClauseBody of
                no_body -> Val;
                {body, BodyE} -> eval(BodyE, Frame, Parent, Fns, Ctx)
            end
    end.

eval_and([], _Frame, _Parent, _Fns, _Ctx) ->
    <<"t">>;
eval_and([Last], Frame, Parent, Fns, Ctx) ->
    eval(Last, Frame, Parent, Fns, Ctx);
eval_and([E | Rest], Frame, Parent, Fns, Ctx) ->
    case eval(E, Frame, Parent, Fns, Ctx) of
        [] -> [];
        _ -> eval_and(Rest, Frame, Parent, Fns, Ctx)
    end.

eval_or([], _Frame, _Parent, _Fns, _Ctx) ->
    [];
eval_or([Last], Frame, Parent, Fns, Ctx) ->
    eval(Last, Frame, Parent, Fns, Ctx);
eval_or([E | Rest], Frame, Parent, Fns, Ctx) ->
    case eval(E, Frame, Parent, Fns, Ctx) of
        [] -> eval_or(Rest, Frame, Parent, Fns, Ctx);
        Val -> Val
    end.

eval_progn([], _Frame, _Parent, _Fns, _Ctx) ->
    [];
eval_progn([Last], Frame, Parent, Fns, Ctx) ->
    eval(Last, Frame, Parent, Fns, Ctx);
eval_progn([E | Rest], Frame, Parent, Fns, Ctx) ->
    _ = eval(E, Frame, Parent, Fns, Ctx),
    eval_progn(Rest, Frame, Parent, Fns, Ctx).

apply_callable({clo, _Arity, Body, CFrame, CParent}, Vals, Fns, Ctx) ->
    eval(Body, list_to_tuple(Vals), {CFrame, CParent}, Fns, Ctx);
apply_callable({bi, Sym}, Vals, Fns, Ctx) ->
    call_builtin(Sym, Vals, Fns, Ctx);
apply_callable(Sym, Vals, Fns, {FnMap, _} = Ctx) when is_binary(Sym) ->
    case maps:find(Sym, FnMap) of
        {ok, {Idx, _Arity}} ->
            eval(element(Idx, Fns), list_to_tuple(Vals), undefined, Fns, Ctx);
        error ->
            call_builtin(Sym, Vals, Fns, Ctx)
    end;
apply_callable(Other, _Vals, _Fns, _Ctx) ->
    die("object is not callable: ~p", [Other]).

flatten_apply_args([Last]) when is_list(Last) ->
    Last;
flatten_apply_args([H | T]) ->
    [H | flatten_apply_args(T)].

lisp_nth(Idx, _L) when Idx < 0 ->
    [];
lisp_nth(0, [H | _]) ->
    H;
lisp_nth(Idx, [_ | T]) ->
    lisp_nth(Idx - 1, T);
lisp_nth(_, _) ->
    [].

lisp_bool(true) -> <<"t">>;
lisp_bool(false) -> [].

call_builtin(<<"+">>, Args, _Fns, _Ctx) ->
    lists:foldl(fun(X, Acc) -> Acc + X end, 0, Args);
call_builtin(<<"fx+">>, [A, B], _Fns, _Ctx) ->
    A + B;
call_builtin(<<"-">>, [A], _Fns, _Ctx) ->
    -A;
call_builtin(<<"-">>, [A | Rest], _Fns, _Ctx) ->
    lists:foldl(fun(X, Acc) -> Acc - X end, A, Rest);
call_builtin(<<"fx-">>, [A], _Fns, _Ctx) ->
    -A;
call_builtin(<<"fx-">>, [A, B], _Fns, _Ctx) ->
    A - B;
call_builtin(<<"*">>, Args, _Fns, _Ctx) ->
    lists:foldl(fun(X, Acc) -> Acc * X end, 1, Args);
call_builtin(<<"fx*">>, [A, B], _Fns, _Ctx) ->
    A * B;
call_builtin(<<"/">>, [A, B], _Fns, _Ctx) ->
    A div B;
call_builtin(<<"fx/">>, [A, B], _Fns, _Ctx) ->
    A div B;
call_builtin(<<"mod">>, [A, B], _Fns, _Ctx) ->
    A rem B;
call_builtin(<<"fxmod">>, [A, B], _Fns, _Ctx) ->
    A rem B;
call_builtin(<<"<">>, [A, B], _Fns, _Ctx) ->
    lisp_bool(A < B);
call_builtin(<<"fx<">>, [A, B], _Fns, _Ctx) ->
    lisp_bool(A < B);
call_builtin(<<">">>, [A, B], _Fns, _Ctx) ->
    lisp_bool(A > B);
call_builtin(<<"fx>">>, [A, B], _Fns, _Ctx) ->
    lisp_bool(A > B);
call_builtin(<<"<=">>, [A, B], _Fns, _Ctx) ->
    lisp_bool(A =< B);
call_builtin(<<"fx<=">>, [A, B], _Fns, _Ctx) ->
    lisp_bool(A =< B);
call_builtin(<<">=">>, [A, B], _Fns, _Ctx) ->
    lisp_bool(A >= B);
call_builtin(<<"fx>=">>, [A, B], _Fns, _Ctx) ->
    lisp_bool(A >= B);
call_builtin(<<"=">>, [A, B], _Fns, _Ctx) ->
    lisp_bool(A =:= B);
call_builtin(<<"fx=">>, [A, B], _Fns, _Ctx) ->
    lisp_bool(A =:= B);
call_builtin(<<"cons">>, [A, B], _Fns, _Ctx) ->
    [A | B];
call_builtin(<<"car">>, [[H | _]], _Fns, _Ctx) ->
    H;
call_builtin(<<"car">>, [[]], _Fns, _Ctx) ->
    [];
call_builtin(<<"cdr">>, [[_ | T]], _Fns, _Ctx) ->
    T;
call_builtin(<<"cdr">>, [[]], _Fns, _Ctx) ->
    [];
call_builtin(<<"cadr">>, [[_, B | _]], _Fns, _Ctx) ->
    B;
call_builtin(<<"cadr">>, [_], _Fns, _Ctx) ->
    [];
call_builtin(<<"cddr">>, [[_, _ | T]], _Fns, _Ctx) ->
    T;
call_builtin(<<"cddr">>, [_], _Fns, _Ctx) ->
    [];
call_builtin(<<"caar">>, [[[H | _] | _]], _Fns, _Ctx) ->
    H;
call_builtin(<<"caar">>, [_], _Fns, _Ctx) ->
    [];
call_builtin(<<"cdar">>, [[[_ | T] | _]], _Fns, _Ctx) ->
    T;
call_builtin(<<"cdar">>, [_], _Fns, _Ctx) ->
    [];
call_builtin(<<"list">>, Args, _Fns, _Ctx) ->
    Args;
call_builtin(<<"null">>, [X], _Fns, _Ctx) ->
    lisp_bool(X =:= []);
call_builtin(<<"not">>, [X], _Fns, _Ctx) ->
    lisp_bool(X =:= []);
call_builtin(<<"pairp">>, [[_ | _]], _Fns, _Ctx) ->
    <<"t">>;
call_builtin(<<"pairp">>, [_], _Fns, _Ctx) ->
    [];
call_builtin(<<"symbolp">>, [X], _Fns, _Ctx) ->
    lisp_bool(is_binary(X));
call_builtin(<<"stringp">>, [{str, _}], _Fns, _Ctx) ->
    <<"t">>;
call_builtin(<<"stringp">>, [_], _Fns, _Ctx) ->
    [];
call_builtin(<<"numberp">>, [X], _Fns, _Ctx) ->
    lisp_bool(is_integer(X));
call_builtin(<<"functionp">>, [{clo, _, _, _, _}], _Fns, _Ctx) ->
    <<"t">>;
call_builtin(<<"functionp">>, [{bi, _}], _Fns, _Ctx) ->
    <<"t">>;
call_builtin(<<"functionp">>, [_], _Fns, _Ctx) ->
    [];
call_builtin(<<"vecp">>, [{vec, _}], _Fns, _Ctx) ->
    <<"t">>;
call_builtin(<<"vecp">>, [_], _Fns, _Ctx) ->
    [];
call_builtin(<<"mapp">>, [X], _Fns, _Ctx) ->
    lisp_bool(is_map(X));
call_builtin(<<"eq">>, [A, B], _Fns, _Ctx) ->
    lisp_bool(A =:= B);
call_builtin(<<"equal">>, [A, B], _Fns, _Ctx) ->
    lisp_bool(A =:= B);
call_builtin(<<"append">>, Args, _Fns, _Ctx) ->
    lisp_append(Args);
call_builtin(<<"reverse">>, [Xs], _Fns, _Ctx) ->
    lists:reverse(Xs);
call_builtin(<<"length">>, [{vec, T}], _Fns, _Ctx) ->
    tuple_size(T);
call_builtin(<<"length">>, [{str, B}], _Fns, _Ctx) ->
    byte_size(B);
call_builtin(<<"length">>, [Xs], _Fns, _Ctx) ->
    cons_len(Xs);
call_builtin(<<"nth">>, [Idx, Xs], _Fns, _Ctx) ->
    lisp_nth(Idx, Xs);
call_builtin(<<"elt">>, [{vec, T}, Idx], _Fns, _Ctx) ->
    case Idx >= 0 andalso Idx < tuple_size(T) of
        true -> element(Idx + 1, T);
        false -> []
    end;
call_builtin(<<"elt">>, [Xs, Idx], _Fns, _Ctx) ->
    lisp_nth(Idx, Xs);
call_builtin(<<"assoc">>, [Key, Xs], _Fns, _Ctx) ->
    lisp_assoc(Key, Xs);
call_builtin(<<"member">>, [Key, Xs], _Fns, _Ctx) ->
    lisp_member(Key, Xs);
call_builtin(<<"string-length">>, [{str, B}], _Fns, _Ctx) ->
    byte_size(B);
call_builtin(<<"string-ref">>, [{str, B}, Idx], _Fns, _Ctx) ->
    I = case Idx < 0 of true -> Idx + byte_size(B); false -> Idx end,
    {str, binary:part(B, I, 1)};
call_builtin(<<"substring">>, [{str, B}, A, Z], _Fns, _Ctx) ->
    Len = byte_size(B),
    A1 = max(0, A),
    Z1 = min(Len, Z),
    {str, binary:part(B, A1, max(0, Z1 - A1))};
call_builtin(<<"string-append">>, Args, _Fns, _Ctx) ->
    {str, iolist_to_binary([B || {str, B} <- Args])};
call_builtin(<<"string-downcase">>, [{str, B}], _Fns, _Ctx) ->
    {str, ascii_downcase(B)};
call_builtin(<<"char-code">>, [{str, <<C, _/binary>>}], _Fns, _Ctx) ->
    C;
call_builtin(<<"char-code-at">>, [{str, B}, Idx], _Fns, _Ctx) ->
    I = case Idx < 0 of true -> Idx + byte_size(B); false -> Idx end,
    binary:at(B, I);
call_builtin(<<"symbol-to-string">>, [Sym], _Fns, _Ctx) when is_binary(Sym) ->
    {str, Sym};
call_builtin(<<"string-to-symbol">>, [{str, B}], _Fns, _Ctx) ->
    case ascii_downcase(B) of
        <<"nil">> -> [];
        Low -> Low
    end;
call_builtin(<<"string-to-number">>, [{str, B}], _Fns, _Ctx) ->
    try
        binary_to_integer(B)
    catch
        error:badarg -> []
    end;
call_builtin(<<"number-to-string">>, [N], _Fns, _Ctx) ->
    {str, integer_to_binary(N)};
call_builtin(<<"format-sexp">>, [X], _Fns, _Ctx) ->
    {str, iolist_to_binary(format_sexp(X))};
call_builtin(<<"make-map">>, [], _Fns, _Ctx) ->
    #{};
call_builtin(<<"map-get">>, [M, K], _Fns, _Ctx) ->
    maps:get(K, M, []);
call_builtin(<<"map-get">>, [M, K, Default], _Fns, _Ctx) ->
    maps:get(K, M, Default);
call_builtin(<<"map-put">>, [M, K, V], _Fns, _Ctx) ->
    M#{K => V};
call_builtin(<<"map-del">>, [M, K], _Fns, _Ctx) ->
    maps:remove(K, M);
call_builtin(<<"map-has">>, [M, K], _Fns, _Ctx) ->
    lisp_bool(is_map_key(K, M));
call_builtin(<<"map-len">>, [M], _Fns, _Ctx) ->
    map_size(M);
call_builtin(<<"map-keys">>, [M], _Fns, _Ctx) ->
    maps:keys(M);
call_builtin(<<"vec">>, Args, _Fns, _Ctx) ->
    {vec, list_to_tuple(Args)};
call_builtin(<<"vec-ref">>, [{vec, T}, Idx], _Fns, _Ctx) ->
    element(Idx + 1, T);
call_builtin(<<"vec-set">>, [{vec, T}, Idx, V], _Fns, _Ctx) ->
    {vec, setelement(Idx + 1, T, V)};
call_builtin(<<"vec-len">>, [{vec, T}], _Fns, _Ctx) ->
    tuple_size(T);
call_builtin(<<"print">>, [{str, B}], _Fns, _Ctx) ->
    io:format("~s~n", [B]),
    [];
call_builtin(<<"print">>, [X], _Fns, _Ctx) ->
    io:format("~s~n", [format_sexp(X)]),
    [];
call_builtin(<<"error">>, [{str, Msg} | _], _Fns, _Ctx) ->
    die("lisp error: ~s", [Msg]);
call_builtin(<<"error">>, _, _Fns, _Ctx) ->
    die("lisp error", []);
call_builtin(Sym, _Args, _Fns, _Ctx) ->
    die("unknown evaluator function: ~s", [Sym]).

lisp_append([]) -> [];
lisp_append([Last]) -> Last;
lisp_append([H | T]) -> H ++ lisp_append(T).

lisp_assoc(_Key, []) -> [];
lisp_assoc(Key, [[Key | _] = Pair | _]) -> Pair;
lisp_assoc(Key, [_ | Rest]) -> lisp_assoc(Key, Rest).

lisp_member(_Key, []) -> [];
lisp_member(Key, [Key | _] = L) -> L;
lisp_member(Key, [_ | Rest]) -> lisp_member(Key, Rest).

cmd_eval_symbolic(Path) ->
    Src = read_file_bin(Path),
    Forms = parse_all(Src),
    %% Pass 1: assign 1-based indices to all top-level defun forms
    {FnMap, RevDefs, RevOthers, _NextIdx} = lists:foldl(
        fun(Form, {FM, Defs, Others, Idx}) ->
            case Form of
                [H, Name, RawParams | Body]
                  when (H =:= <<"defun">> orelse H =:= <<"defun-local">> orelse
                        H =:= <<"def">> orelse H =:= <<"def-">>),
                       is_binary(Name) ->
                    Params = case is_list(RawParams) of true -> RawParams; false -> [] end,
                    {FM#{Name => {Idx, length(Params)}},
                     [{Params, Body} | Defs],
                     Others,
                     Idx + 1};
                _ ->
                    {FM, Defs, [Form | Others], Idx}
            end
        end,
        {#{}, [], [], 1},
        Forms
    ),
    %% Pass 2: prepare all defun bodies with O(1) lexical slots & direct call indices
    Bodies = [prep_body(Body, [Params], FnMap) || {Params, Body} <- lists:reverse(RevDefs)],
    Fns = list_to_tuple(Bodies),
    %% Pass 3: evaluate any top-level defvar / expression forms
    Globals = lists:foldl(
        fun(Form, Globs) ->
            Ctx = {FnMap, Globs},
            case Form of
                [<<"defvar">>, Name | Rest] when is_binary(Name) ->
                    Val = case Rest of
                        [Init | _] -> eval(prep_expr(Init, [], FnMap), {}, undefined, Fns, Ctx);
                        [] -> []
                    end,
                    Globs#{Name => Val};
                _ ->
                    _ = eval(prep_expr(Form, [], FnMap), {}, undefined, Fns, Ctx),
                    Globs
            end
        end,
        #{},
        lists:reverse(RevOthers)
    ),
    case maps:find(<<"bench-main">>, FnMap) of
        {ok, {MainIdx, _}} ->
            Res = eval(element(MainIdx, Fns), {}, undefined, Fns, {FnMap, Globals}),
            io:format("EVAL ~s~n", [format_sexp(Res)]);
        error ->
            die("bench-main not defined in '~s'", [Path])
    end.

%%%===================================================================
%%% 6. Workload 3: Parallel Multi-File Batch (Native BEAM Process Pool)
%%%===================================================================

%% Exact 18 files from SPEC.md (ordered largest-first for optimal makespan).
par_batch_files() ->
    [
        "src/xa_comp_mac.aln",
        "src/xa_comp_traits.aln",
        "src/xa_comp_types.aln",
        "src/xa_comp_o2.aln",
        "src/xa_comp_caps.aln",
        "tools/xa_self_test.aln",
        "src/xa_be_a64.aln",
        "src/xa_be_x64.aln",
        "src/xa_air_lower.aln",
        "tools/xa_eval_ext.aln",
        "tools/xa_xao_linker.aln",
        "src/xa_comp_mod.aln",
        "src/xa_air_rt_w1_data.aln",
        "src/xa_air.aln",
        "tools/xa_cli.aln",
        "src/xa_ir_asm.aln",
        "src/xa_stdlib_embed.aln",
        "src/xa_stdlib.aln"
    ].

build_par_jobs(RepoRoot) ->
    Paths = [filename:join(RepoRoot, Rel) || Rel <- par_batch_files()],
    lists:append([lists:duplicate(4, P) || P <- Paths]).

par_worker_loop(Coordinator) ->
    receive
        {job, Path} ->
            Src = read_file_bin(Path),
            Forms = parse_all(Src),
            Stats = count_forms_stats(Forms, 0, 0, 0),
            Coordinator ! {done, self(), Stats},
            par_worker_loop(Coordinator);
        stop ->
            ok
    end.

par_dispatch_init([], _Workers, Active) ->
    {[], Active};
par_dispatch_init(Jobs, [], Active) ->
    {Jobs, Active};
par_dispatch_init([Job | RestJobs], [Pid | RestW], Active) ->
    Pid ! {job, Job},
    par_dispatch_init(RestJobs, RestW, Active + 1).

par_collect_loop(_Jobs, 0, TD, TF, TN) ->
    {TD, TF, TN};
par_collect_loop(Jobs, Active, TD, TF, TN) ->
    receive
        {done, WorkerPid, {D, F, N}} ->
            case Jobs of
                [NextJob | RestJobs] ->
                    WorkerPid ! {job, NextJob},
                    par_collect_loop(RestJobs, Active, TD + D, TF + F, TN + N);
                [] ->
                    WorkerPid ! stop,
                    par_collect_loop([], Active - 1, TD + D, TF + F, TN + N)
            end
    end.

cmd_parallel_batch(RepoRoot, RawWorkers) ->
    Jobs = build_par_jobs(RepoRoot),
    NumJobs = length(Jobs),
    NumWorkers = min(max(1, RawWorkers), NumJobs),
    WorkerHeap = min(1500000, max(65536, 12000000 div NumWorkers)),
    Self = self(),
    Workers = [
        spawn_link(fun() ->
            _ = erlang:process_flag(min_heap_size, WorkerHeap),
            par_worker_loop(Self)
        end)
        || _ <- lists:seq(1, NumWorkers)
    ],
    {RemJobs, Active} = par_dispatch_init(Jobs, Workers, 0),
    {TD, TF, TN} = par_collect_loop(RemJobs, Active, 0, 0, 0),
    io:format(
        "PAR files=~B defuns=~B forms=~B nodes=~B~n",
        [NumJobs, TD, TF, TN]
    ).

%%%===================================================================
%%% 7. Workload 4: Genuine In-Process OTP Live Codegen
%%%===================================================================

split_token_forms(Tokens) ->
    split_token_forms(Tokens, [], []).

split_token_forms([], [], Acc) ->
    lists:reverse(Acc);
split_token_forms([{dot, _} = Dot | Rest], Cur, Acc) ->
    FormToks = lists:reverse([Dot | Cur]),
    split_token_forms(Rest, [], [FormToks | Acc]);
split_token_forms([Tok | Rest], Cur, Acc) ->
    split_token_forms(Rest, [Tok | Cur], Acc).

parse_erl_source(Src) ->
    case erl_scan:string(Src) of
        {ok, Tokens, _EndLoc} ->
            FormTokLists = split_token_forms(Tokens),
            lists:map(
                fun(FToks) ->
                    case erl_parse:parse_form(FToks) of
                        {ok, Form} -> Form;
                        {error, Err} -> die("erl_parse failed: ~p", [Err])
                    end
                end,
                FormTokLists
            );
        {error, ErrInfo, _EndLoc} ->
            die("erl_scan failed: ~p", [ErrInfo])
    end.

gen_module_source(ModName, K) ->
    InitAcc = K + 7,
    M = K * 7 + 13,
    M2 = M + 2,
    C = K * 11 + 31,
    D = K + 3,
    lists:flatten(io_lib:format(
        "-module(~s).~n"
        "-export([gen_fn/1]).~n"
        "gen_fn(N) -> loop(0, N, ~B).~n"
        "loop(I, N, Acc) when I >= N -> Acc;~n"
        "loop(I, N, Acc) ->~n"
        "    Next = case Acc rem ~B of~n"
        "        0 -> (Acc * ~B + ~B + I * 3) rem 1048576;~n"
        "        _ -> (Acc * ~B + ~B + I) rem 1048576~n"
        "    end,~n"
        "    loop(I + 1, N, Next).~n",
        [ModName, InitAcc, D, M, C, M2, C]
    )).

live_codegen_loop(K, NFuncs, _Iters, Checksum) when K >= NFuncs ->
    Checksum;
live_codegen_loop(K, NFuncs, Iters, Checksum) ->
    ModName = "mini_alien_gen_" ++ integer_to_list(K),
    Src = gen_module_source(ModName, K),
    Forms = parse_erl_source(Src),
    case compile:forms(Forms, [return_errors]) of
        {ok, Mod, Bin} ->
            case code:load_binary(Mod, ModName ++ ".erl", Bin) of
                {module, Mod} ->
                    Val = Mod:gen_fn(Iters),
                    _ = code:delete(Mod),
                    _ = code:purge(Mod),
                    live_codegen_loop(K + 1, NFuncs, Iters, Checksum + Val);
                {error, Reason} ->
                    die("code:load_binary failed for ~s: ~p", [ModName, Reason])
            end;
        Error ->
            die("compile:forms failed for ~s: ~p", [ModName, Error])
    end.

cmd_live_codegen(NFuncs, Iters) ->
    Checksum = live_codegen_loop(0, NFuncs, Iters, 0),
    io:format("CODEGEN n=~B checksum=~B~n", [NFuncs, Checksum]).
