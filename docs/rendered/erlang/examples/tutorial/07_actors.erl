% [Alien pure view (erlang) | 4 fns, 2 structs | 4 effectful]
% effects: spawn=1
-module(alien_mod).
-export([main/0]).
-export_type([replypid/0, ledgerpid/0]).

%% Reply messages sent back from the ledger actor to a caller.
%% -type replymsg() :: {totalreply, integer()} | {stopped}.

%% Typed actor handle that only accepts ReplyMsg values.
-type replypid() :: pid().

%% Command protocol accepted by the stateful ledger actor.
%% -type ledgermsg() :: {addexpense, integer()} | {gettotal, replypid()} | {stop, replypid()}.

%% Typed actor handle that only accepts LedgerMsg commands.
-type ledgerpid() :: pid().

%% Stateful actor loop holding the running total purely as a tail-recursive argument (zero locks).
% local
% !caps: !actors
% -spec ledger_loop(integer()) -> integer().
ledger_loop(Total) ->
    receive
        {addexpense, Cents} -> ledger_loop((Total + Cents));
        {gettotal, Caller} -> (Caller ! {totalreply, Total}),
        ledger_loop(Total);
        {stop, Caller_1} -> (Caller_1 ! {stopped}),
        Total
    end.

%% Selectively receives a TotalReply from the ledger actor.
% local
% !caps: !actors
% -spec await_total() -> integer().
await_total() ->
    receive
        {totalreply, Cents} -> Cents
    end.

%% Selectively receives the synchronous Stopped confirmation before main exits.
% local
% !caps: !actors
% -spec await_stop() -> atom().
await_stop() ->
    receive
        {stopped} -> stopped
    end.

%% Spawns a stateful ledger actor, sends three expenses, queries the running total, and confirms shutdown.
% !caps: (!io !actors)
% -spec main() -> integer().
main() ->
    Ledger = spawn(fun() -> ledger_loop(0) end),
    _1 = (Ledger ! {addexpense, 1250}),
    _2 = (Ledger ! {addexpense, 480}),
    _3 = (Ledger ! {addexpense, 2305}),
    _4 = (Ledger ! {gettotal, self()}),
    Total = await_total(),
    _5 = (Ledger ! {stop, self()}),
    _6 = await_stop(),
    print(("Actor ledger total: " ++ al_str(Total))),
    0.

%% Alien semantics helpers

al_str({'$al_nf', pos_inf}) -> "inf";
al_str({'$al_nf', neg_inf}) -> "-inf";
al_str({'$al_nf', nan}) -> "nan";
al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

