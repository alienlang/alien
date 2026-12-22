% [Alien pure view (erlang) | 4 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([clamp_spend/2, safe_remaining/2, sum_tiers/1, demo/0]).

%% Clamps an expense spend into [0, cap] with a machine-checked postcondition.
% -spec clamp_spend(integer(), integer()) -> integer().
clamp_spend(Spend, Cap) ->
    al_assert((Cap >= 0), "requires"),
    Result_1 = case (Spend < 0) of
        true -> 0;
        false -> case (Spend > Cap) of
            true -> Cap;
            false -> Spend
        end
    end,
    al_assert(((Result_1 >= 0) andalso (Result_1 =< Cap)), "ensures"),
    Result_1.

%% Computes remaining non-negative budget after a clamped spend (proven never to underflow below 0).
% -spec safe_remaining(integer(), integer()) -> integer().
safe_remaining(Budget, Spend) ->
    al_assert((Budget >= 0), "requires"),
    Result_1 = (Budget - clamp_spend(Spend, Budget)),
    al_assert(((Result_1 >= 0) andalso (Result_1 =< Budget)), "ensures"),
    Result_1.

%% Verified terminating recursive sum of 1..n (proven non-negative and overflow-free in 61-bit i64).
% -spec sum_tiers(integer()) -> integer().
sum_tiers(N) ->
    % decreases: N
    al_assert(((N >= 0) andalso (N =< 1000)), "requires"),
    Result_1 = case (N =< 0) of
        true -> 0;
        false -> (N + sum_tiers((N - 1)))
    end,
    al_assert(((Result_1 >= 0) andalso (Result_1 =< (N * 1000))), "ensures"),
    Result_1.

%% Pure verified entry point combining all three proven invariants.
% -spec demo() -> {integer(), integer(), integer()}.
demo() ->
    al_vec([clamp_spend(4200, 2500), safe_remaining(10000, 14000), sum_tiers(10)]).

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

