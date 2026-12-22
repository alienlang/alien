% [Alien pure view (erlang) | 3 fns, 0 structs | 1 effectful]
-module(alien_mod).
-export([format_cents/1, total_three/3, xa_cli_main/0]).

%% Formats an integer amount in cents as a readable dollar string (e.g. 1250 -> "$12.50").
% -spec format_cents(integer()) -> string().
format_cents(Cents) ->
    Dollars = al_div(Cents, 100),
    Rem = al_mod(Cents, 100),
    Pad = case (Rem < 10) of
        true -> "0";
        false -> ""
    end,
    ("$" ++ al_str(Dollars) ++ "." ++ Pad ++ al_str(Rem)).

%% Pure helper computing the total of three expense amounts in cents.
% -spec total_three(integer(), integer(), integer()) -> integer().
total_three(A, B, C) ->
    (A + (B + C)).

%% Script and native CLI entry point printing our first formatted ledger total.
% !caps: !io
% -spec xa_cli_main() -> integer().
xa_cli_main() ->
    Total = total_three(1250, 480, 2305),
    print(("Ledger total: " ++ format_cents(Total))),
    0.

%% Alien semantics helpers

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

al_str({'$al_nf', pos_inf}) -> "inf";
al_str({'$al_nf', neg_inf}) -> "-inf";
al_str({'$al_nf', nan}) -> "nan";
al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

