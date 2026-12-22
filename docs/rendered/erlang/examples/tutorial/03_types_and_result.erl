% [Alien pure view (erlang) | 5 fns, 1 structs | 1 effectful]
-module(alien_mod).
-export([validate_tag/1, validate_cents/1, build_entry/2, describe_outcome/1, main/0]).

%% Parsed expense entry validated from raw input fields.
-record(entry, {tag, cents}).

make_entry(Tag, Cents) -> #entry{tag = Tag, cents = Cents}.
entry_p(X) -> is_record(X, entry).
entry_tag(#entry{tag = Val}) -> Val.
entry_with_tag(Rec, Val) -> Rec#entry{tag = Val}.
entry_cents(#entry{cents = Val}) -> Val.
entry_with_cents(Rec, Val) -> Rec#entry{cents = Val}.

%% Validates a non-empty tag, returning Ok or a descriptive Err without throwing exceptions.
% -spec validate_tag(string()) -> result:result(string(), string()).
validate_tag(Tag) ->
    case (al_len(Tag) == 0) of
        true -> result:err("empty category tag");
        false -> result:ok(Tag)
    end.

%% Validates that an expense amount is strictly positive and within the $10,000 single-item cap.
% -spec validate_cents(integer()) -> result:result(integer(), string()).
validate_cents(Cents) ->
    case (Cents =< 0) of
        true -> result:err("amount must be positive");
        false -> case (Cents > 1000000) of
            true -> result:err("amount exceeds single-item cap");
            false -> result:ok(Cents)
        end
    end.

%% Chains both pure checks via result-and-then, short-circuiting on the first Err.
% -spec build_entry(string(), integer()) -> result:result(entry(), string()).
build_entry(Tag, Cents) ->
    result:result_and_then(
        validate_tag(Tag),
        fun(CleanTag) -> result:result_map(validate_cents(Cents), fun(CleanCents) -> make_entry(CleanTag, CleanCents) end) end
    ).

%% Formats a Result into a human-readable status line using explicit Ok/Err accessors.
% -spec describe_outcome(result:result(entry(), string())) -> string().
describe_outcome(R) ->
    case al_truthy(result:ok_p(R)) of
        true ->
            E = result:ok_val(R),
            ("OK: " ++ entry_tag(E) ++ " = " ++ al_str(entry_cents(E)) ++ "c");
        false -> ("ERR: " ++ result:err_err(R))
    end.

%% Exercises valid and invalid inputs under --strict-types with zero exceptions.
% !caps: !io
% -spec main() -> integer().
main() ->
    print(describe_outcome(build_entry("travel", 8900))),
    print(describe_outcome(build_entry("", 500))),
    print(describe_outcome(build_entry("food", -50))),
    0.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_len(nil) -> 0;
al_len({al_vec, L}) -> length(L);
al_len(M) when is_map(M) -> map_size(M);
al_len(L) when is_list(L) -> length(L);
al_len(B) when is_binary(B) -> byte_size(B).

al_str({'$al_nf', pos_inf}) -> "inf";
al_str({'$al_nf', neg_inf}) -> "-inf";
al_str({'$al_nf', nan}) -> "nan";
al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

