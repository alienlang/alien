% [Alien pure view (erlang) | 17 fns, 2 structs | 6 effectful]
-module(result).
-export([option_unwrap_or/2, option_map/2, option_and_then/2, option_or/2, result_unwrap_or/2, result_map/2, result_map_err/2, result_and_then/2, result_or_else/2, result_to_option/1, option_to_result/2, map_get_opt/2, vec_get_opt/2, pvec_get_opt/2, list_head_opt/1, from_try/1, parse_lisp_result/1]).

%% Optional value ADT representing either absence (`None`) or a present payload (`Some`).
%% -type option(A) :: {none} | {some, A}.

%% Fallible outcome ADT representing either a success value (`Ok`) or an error payload (`Err`).
%% -type result(Ok, Err) :: {ok, Ok} | {err, Err}.

% module result

%% Extracts the payload from Some or yields the fallback on None without raising.
% -spec option_unwrap_or(option(A), A) -> A.
option_unwrap_or(O, Default) ->
    case O of
        {none} -> Default;
        {some, V} -> V;
        _ -> nil
    end.

%% Transforms a Some payload with a unary function (propagating its effects) while preserving None.
% !caps: !e
% -spec option_map(option(A), fun((A) -> B)) -> option(B).
option_map(O, F) ->
    case O of
        {none} -> {none};
        {some, V} -> {some, F(V)};
        _ -> nil
    end.

%% Chains a fallible Option-returning step over Some (propagating its effects), short-circuiting on None.
% !caps: !e
% -spec option_and_then(option(A), fun((A) -> option(B))) -> option(B).
option_and_then(O, F) ->
    case O of
        {none} -> {none};
        {some, V} -> F(V);
        _ -> nil
    end.

%% Returns the primary Option when present, falling back to an alternative Option on None.
% -spec option_or(option(A), option(A)) -> option(A).
option_or(O, Alt) ->
    case O of
        {none} -> Alt;
        {some, _} -> O;
        _ -> nil
    end.

%% Extracts the payload from Ok or yields the fallback on Err without raising.
% -spec result_unwrap_or(result(Ok, Err), Ok) -> Ok.
result_unwrap_or(R, Default) ->
    case R of
        {ok, V} -> V;
        {err, _} -> Default;
        _ -> nil
    end.

%% Transforms an Ok payload with a unary function (propagating its effects) while re-wrapping Err unchanged.
% !caps: !e
% -spec result_map(result(Ok, Err), fun((Ok) -> Ok2)) -> result(Ok2, Err).
result_map(R, F) ->
    case R of
        {ok, V} -> {ok, F(V)};
        {err, E} -> {err, E};
        _ -> nil
    end.

%% Transforms an Err payload with a unary function (propagating its effects) while re-wrapping Ok unchanged.
% !caps: !e
% -spec result_map_err(result(Ok, Err), fun((Err) -> Err2)) -> result(Ok, Err2).
result_map_err(R, F) ->
    case R of
        {ok, V} -> {ok, V};
        {err, E} -> {err, F(E)};
        _ -> nil
    end.

%% Chains a fallible Result-returning step over Ok (propagating its effects), short-circuiting and re-wrapping Err.
% !caps: !e
% -spec result_and_then(result(Ok, Err), fun((Ok) -> result(Ok2, Err))) -> result(Ok2, Err).
result_and_then(R, F) ->
    case R of
        {ok, V} -> F(V);
        {err, E} -> {err, E};
        _ -> nil
    end.

%% Recovers from Err with an effect-polymorphic callback, preserving a successful payload unchanged.
% !caps: !e
% -spec result_or_else(result(Ok, Err), fun((Err) -> result(Ok, Err2))) -> result(Ok, Err2).
result_or_else(R, F) ->
    case R of
        {ok, V} -> {ok, V};
        {err, E} -> F(E);
        _ -> nil
    end.

%% Converts Ok to Some and discards any Err payload as None.
% -spec result_to_option(result(Ok, Err)) -> option(Ok).
result_to_option(R) ->
    case R of
        {ok, V} -> {some, V};
        {err, _E} -> {none};
        _ -> nil
    end.

%% Promotes an Option into a Result, supplying the given error value when absent.
% -spec option_to_result(option(A), Err) -> result(A, Err).
option_to_result(O, E) ->
    case O of
        {none} -> {err, E};
        {some, V} -> {ok, V};
        _ -> nil
    end.

%% Safe map lookup returning Some even when the stored value is nil, or None if absent;
%% uses one HAMT lookup on the common non-nil hit path and re-probes only on nil.
% -spec map_get_opt(#{K => V}, K) -> option(V).
map_get_opt(M, Key) ->
    Val = maps:get(Key, M, nil),
    case ((not (Val =:= nil orelse Val =:= [])) orelse maps:is_key(Key, M)) of
        true -> {some, Val};
        false -> {none}
    end.

%% Checks a generic index without narrowing exact BigInts to fixnums at the function boundary.
% -spec vec_get_opt(list(A), Index) -> option(A).
vec_get_opt(V, I) ->
    case al_null(is_number(I)) of
        true -> error("vec-get-opt: expected integer index");
        false ->
            N = al_len(V),
            Pos = al_int(I),
            Idx = case (Pos < 0) of
                true -> (Pos + N);
                false -> Pos
            end,
            case ((Idx < 0) orelse (Idx >= N)) of
                true -> {none};
                false -> {some, al_at(V, Idx)}
            end
    end.

%% Safe persistent-vector lookup supporting negative and BigInt indices; errors on non-integer index.
%% Calls the stdlib's private xa-pvec-len / xa-pvec-ref so a user pvec-len / pvec-ref override cannot hijack it.
% -spec pvec_get_opt(list(A), Index) -> option(A).
pvec_get_opt(Pv, I) ->
    case al_null(is_number(I)) of
        true -> error("pvec-get-opt: expected integer index");
        false ->
            N = xa_pvec_len(Pv),
            Pos = al_int(I),
            Idx = case (Pos < 0) of
                true -> (Pos + N);
                false -> Pos
            end,
            case ((Idx < 0) orelse (Idx >= N)) of
                true -> {none};
                false -> {some, xa_pvec_ref(Pv, Idx)}
            end
    end.

%% Safe list head extraction returning Some on pairs (including nil car) and None on nil.
% -spec list_head_opt(list(A)) -> option(A).
list_head_opt(Xs) ->
    case (is_list(Xs) andalso Xs =/= []) of
        true -> {some, al_car(Xs)};
        false -> {none}
    end.

%% Adapts a runtime #(ok v) / #(err msg) try-vector into Result, returning Err on malformed inputs.
%% The input stays an unconstrained type parameter so any runtime value still reaches the Err path
%% instead of a parameter type guard, and the Ok payload type b is chosen by the caller's context.
% -spec from_try(A) -> result(B, string()).
from_try(R) ->
    case ((is_tuple(R) andalso element(1, R) =:= al_vec) andalso (al_len(R) =:= 2)) of
        true ->
            Tag = al_at(R, 0),
            case (Tag =:= ok) of
                true -> K = 1,
                {ok, al_at(al_vec([0, al_at(R, 1)]), K)};
                false -> case (Tag =:= err) of
                    true -> Payload = al_at(R, 1),
                    {err, case is_list(Payload) of
    true -> Payload;
    false -> format_sexp(Payload)
end};
                    false -> {err, "from-try: invalid try result"}
                end
            end;
        false -> {err, "from-try: invalid try result"}
    end.

%% Pure S-expression parser returning Ok forms or Err message without requiring !try; calls the stdlib's
%% private reader core so a user try-parse-lisp override cannot hijack it. The form payload stays generic.
% -spec parse_lisp_result(string()) -> result(A, string()).
parse_lisp_result(Src) ->
    from_try(xa_std_parse_lisp_try(Src)).

%% Alien semantics helpers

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

al_car([H | _]) -> H;
al_car(_) -> nil.

al_int(X) when is_integer(X) -> X;
al_int(X) when is_float(X) -> trunc(X);
al_int(S) when is_list(S) ->
    case string:to_integer(string:trim(S, leading)) of
        {N, _} when is_integer(N) -> N;
        _ -> 0
    end.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

