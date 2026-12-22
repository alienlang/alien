% [Alien pure view (erlang) | 3 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([ledger_core__apply_tax/2, ledger_core__net_budget/3, main/0]).

%% Pure core module: declares zero effects, so the whole file compiles under --caps none.
% module ledger.core

%% Applies an integer percentage tax rate (e.g. 8 for 8%) purely without any I/O.
% -spec ledger_core__apply_tax(integer(), integer()) -> integer().
ledger_core__apply_tax(Cents, RatePct) ->
    (Cents + al_div((Cents * RatePct), 100)).

%% Computes remaining budget after taxed spend.
% -spec ledger_core__net_budget(integer(), integer(), integer()) -> integer().
ledger_core__net_budget(BudgetCents, SpendCents, RatePct) ->
    (BudgetCents - ledger_core__apply_tax(SpendCents, RatePct)).

%% Pure entry point: compiles and runs under --caps none (zero filesystem, network, or stdout authority).
% -spec main() -> integer().
main() ->
    ledger_core__net_budget(50000, 12000, 8).

%% Alien semantics helpers

al_div(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    Q = A div B,
    case (A rem B =/= 0) andalso ((A < 0) =/= (B < 0)) of
        true -> Q - 1;
        false -> Q
    end;
al_div(A, B) when is_float(A), is_float(B) ->
    A / B.

