% [Alien pure view (erlang) | 4 fns, 0 structs | 4 effectful]
-module(acr_linear).
-export([recv_i64_vec/1, recv_f64_vec/1]).

% module acr_linear

%% Non-inlinable hook stub rewritten by src/xa_acr_pass.aln to (call.rt (sym rt_acr_recv_i64_vec) timeout-ms).
%% Calls (self) so stock -O2 leaf inlining never eliminates the direct call site.
% local
% !caps: !actors
% !unique: -> !i64-vec
% -spec a___acr_rt_recv_i64_vec(integer()) -> list(integer()).
a___acr_rt_recv_i64_vec(TimeoutMs) ->
    _S = self(),
    al_vec(lists:duplicate(case is_pid(_S) of
    true -> 0;
    false -> 1
end, TimeoutMs)).

%% Non-inlinable hook stub rewritten by src/xa_acr_pass.aln to (call.rt (sym rt_acr_recv_f64_vec) timeout-ms).
%% Calls (self) so stock -O2 leaf inlining never eliminates the direct call site.
% local
% !caps: !actors
% !unique: -> !f64-vec
% -spec a___acr_rt_recv_f64_vec(integer()) -> list(float()).
a___acr_rt_recv_f64_vec(TimeoutMs) ->
    _S = self(),
    al_vec(case is_pid(_S) of
    true -> nil;
    false -> [al_f64(TimeoutMs)]
end).

%% Receive the next message as a uniquely owned i64-vec (timeout-ms < 0 waits forever). A timeout or a message
%% that is not an i64-vec raises an error, which crashes the receiving actor like any uncaught error.
% !caps: !actors
% !unique: -> !i64-vec
% -spec recv_i64_vec(integer()) -> list(integer()).
recv_i64_vec(TimeoutMs) ->
    a___acr_rt_recv_i64_vec(TimeoutMs).

%% Receive the next message as a uniquely owned f64-vec (timeout-ms < 0 waits forever). A timeout or a message
%% that is not an f64-vec raises an error, which crashes the receiving actor like any uncaught error.
% !caps: !actors
% !unique: -> !f64-vec
% -spec recv_f64_vec(integer()) -> list(float()).
recv_f64_vec(TimeoutMs) ->
    a___acr_rt_recv_f64_vec(TimeoutMs).

%% Alien semantics helpers

al_vec(Xs) -> {al_vec, Xs}.

al_int(X) when is_integer(X) -> X;
al_int(X) when is_float(X) -> trunc(X);
al_int(S) when is_list(S) ->
    case string:to_integer(string:trim(S, leading)) of
        {N, _} when is_integer(N) -> N;
        _ -> 0
    end.

al_f64(X) when is_float(X) -> X;
al_f64(X) when is_integer(X) ->
    try float(X)
    catch
        error:badarg -> case X < 0 of true -> al_neg_inf; false -> al_inf end;
        error:badarith -> case X < 0 of true -> al_neg_inf; false -> al_inf end
    end;
al_f64(S) when is_list(S) ->
    case string:to_float(S) of
        {F, _} when is_float(F) -> F;
        _ -> al_f64(al_int(S))
    end.

