% [Alien pure view (erlang) | 18 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([weight_userid_weight_of/1, weight_i64_weight_of/1, weight_port_weight_of/1, weight_of/1, port_number/1, bump_port/1, sum_dyn_weights/2, buf_roundtrip/2, pack_and_sum_dyn/2, verify_port_demo/0, verify_buf_demo/0, eval_demo/0, main/0]).
-export_type([userid/0, buf/0, meters/0]).

-opaque userid() :: integer().

%% -opaque port() :: integer().

-opaque buf() :: list(integer()).

%% Pure numeric weight trait implemented separately for UserId, its base i64, and Port.
% Alien trait Weight: statically monomorphized, zero runtime dispatch.
% -callback weight_of(A) -> integer().

-opaque meters() :: float().

% Alien impl (Weight userid)
% -spec weight_userid_weight_of(userid()) -> integer().
weight_userid_weight_of(X) ->
    V = X,
    case ((V >= 0) andalso (V < 1000000)) of
        true -> (V + 10);
        false -> 10
    end.

% Alien impl (Weight i64)
% -spec weight_i64_weight_of(integer()) -> integer().
weight_i64_weight_of(X) ->
    case ((X >= 0) andalso (X < 1000000)) of
        true -> (X + 100);
        false -> 100
    end.

% Alien impl (Weight port)
% -spec weight_port_weight_of(port()) -> integer().
weight_port_weight_of(X) ->
    X.

% Alien resolves trait method weight-of statically; this view dispatches on the implementing argument.
weight_of(X) when is_integer(X) ->
    weight_i64_weight_of(X);
weight_of(X) ->
    weight_userid_weight_of(X).

al_dyn_weight_weight_of({dyn, weight_userid, Recv}) ->
    weight_userid_weight_of(Recv);
al_dyn_weight_weight_of({dyn, weight_i64, Recv}) ->
    weight_i64_weight_of(Recv);
al_dyn_weight_weight_of({dyn, weight_port, Recv}) ->
    weight_port_weight_of(Recv).

%% Reads the validated numeric port out of a Port newtype, statically guaranteed in 1..65535.
% -spec port_number(port()) -> integer().
port_number(P) ->
    Result_1 = P,
    al_assert(((Result_1 >= 1) andalso (Result_1 =< 65535)), "ensures"),
    Result_1.

%% Increments a port below 65535 while preserving the Port refinement contract.
% -spec bump_port(port()) -> port().
bump_port(P) ->
    al_assert((P < 65535), "requires"),
    (P + 1).

%% Sums two closed-world (dyn Weight) values, verified against every packed Weight instance.
% -spec sum_dyn_weights({dyn, atom(), any()}, {dyn, atom(), any()}) -> integer().
sum_dyn_weights(A, B) ->
    Result_1 = (al_dyn_weight_weight_of(A) + al_dyn_weight_weight_of(B)),
    al_assert(((Result_1 >= 2) andalso (Result_1 =< 2100000)), "ensures"),
    Result_1.

%% Reads the length of a borrowed &Buf through borrow projection without consuming ownership.
% local
% &borrow: B: &buf
% -spec buf_len(buf()) -> integer().
buf_len(B) ->
    al_len(B).

%% Reads slot 0 of a borrowed &Buf safely without consuming the caller's unique handle.
% local
% &borrow: B: &buf
% -spec buf_head(buf()) -> integer().
buf_head(B) ->
    al_vec_get_or(B, 0, 0).

%% Updates slot 0 of an affine Buf in place via FBIP and returns the updated Buf handle.
% local
% -spec buf_set_head(buf(), integer()) -> buf().
buf_set_head(B, V) ->
    case (al_len(B) > 0) of
        true -> vec_set(B, 0, V);
        false -> B
    end.

%% Borrows an affine Buf twice, updates slot 0 in place via FBIP, and sums len, old, and new heads.
% -spec buf_roundtrip(buf(), integer()) -> integer().
buf_roundtrip(B, V) ->
    N = buf_len(B),
    Before = buf_head(B),
    B2 = buf_set_head(B, V),
    After = buf_head(B2),
    case ((N >= 0) andalso
        (N =< 1000000) andalso
        (Before >= -1000000) andalso
        (Before =< 1000000) andalso
        (After >= -1000000) andalso
        (After =< 1000000)) of
        true -> (N + (Before + After));
        false -> 0
    end.

%% Closed-world pack driver supplying concrete UserId and Port pack sites for sum-dyn-weights.
% -spec pack_and_sum_dyn(userid(), port()) -> integer().
pack_and_sum_dyn(U, P) ->
    sum_dyn_weights({dyn, weight_userid, U}, {dyn, weight_port, P}).

%% Verifiable refined Port entry proving bump-port produces a valid port in 1..65535.
% -spec verify_port_demo() -> integer().
verify_port_demo() ->
    Result_1 = port_number(bump_port(8080)),
    al_assert(((Result_1 >= 1) andalso (Result_1 =< 65535)), "ensures"),
    Result_1.

%% Affine Buf demo entry exercising &Buf borrow projection and post-borrow FBIP update (native-verified).
% -spec verify_buf_demo() -> integer().
verify_buf_demo() ->
    buf_roundtrip(al_vec([10, 20, 30]), 50).

%% Adds two distances using unboxed f64 parameters and return without allocating any wrapper.
% local
% -spec add_meters(meters(), meters()) -> meters().
add_meters(A, B) ->
    (A + B).

%% Scales a distance by a constant factor while preserving the nominal Meters type.
% local
% -spec scale_meters(meters(), float()) -> meters().
scale_meters(M, K) ->
    (M * K).

%% Computes the scaled distance in meters as an integer, shared by eval-demo and main.
% local
% -spec demo_meters() -> integer().
demo_meters() ->
    trunc(scale_meters(add_meters(1.5, 2.5), 3.0)).

%% Runs the UserId, unboxed Meters, refined Port, and affine Buf subset (matches alien-eval identically).
% -spec eval_demo() -> list(integer()).
eval_demo() ->
    Uid = 7,
    Uid2 = 12,
    [Uid2, demo_meters(), verify_port_demo(), verify_buf_demo()].

%% Runs all nominal, unboxed f64, refined, coexisting trait/dyn, and affine/borrow newtype demos.
% -spec main() -> list(integer()).
main() ->
    Uid = 7,
    Uid2 = 12,
    [
        Uid2,
        demo_meters(),
        verify_port_demo(),
        weight_of(Uid),
        weight_of(7),
        pack_and_sum_dyn(Uid, 8081),
        verify_buf_demo()
    ].

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_assert(Cond, Kind) ->
    case al_truthy(Cond) of
        true -> ok;
        false -> erlang:error({contract_failed, Kind})
    end.

al_vec(Xs) -> {al_vec, Xs}.

al_vec_get_or({al_vec, L}, I, D) when is_integer(I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    case K >= 0 andalso K < Len of
        true -> lists:nth(K + 1, L);
        false -> D
    end;
al_vec_get_or(_, _, _) -> erlang:error(badarg).

al_len(nil) -> 0;
al_len({al_vec, L}) -> length(L);
al_len(M) when is_map(M) -> map_size(M);
al_len(L) when is_list(L) -> length(L);
al_len(B) when is_binary(B) -> byte_size(B).

