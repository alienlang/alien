% [Alien pure view (erlang) | 4 fns, 2 structs | 1 effectful]
-module(alien_mod).
-export([category_name/1, reimbursable_cents/1, sum_reimbursable/2, main/0]).

%% Immutable expense record carrying a category, amount in cents, and short note.
-record(expense, {cat, cents, note}).

%% Closed algebraic data type for expense categories (omitting a variant in match fails to compile).
%% -type category() :: {food} | {travel} | {tools} | {other, string()}.

make_expense(Cat, Cents, Note) -> #expense{cat = Cat, cents = Cents, note = Note}.
expense_p(X) -> is_record(X, expense).
expense_cat(#expense{cat = Val}) -> Val.
expense_with_cat(Rec, Val) -> Rec#expense{cat = Val}.
expense_cents(#expense{cents = Val}) -> Val.
expense_with_cents(Rec, Val) -> Rec#expense{cents = Val}.
expense_note(#expense{note = Val}) -> Val.
expense_with_note(Rec, Val) -> Rec#expense{note = Val}.

%% Maps a Category variant to a display label via exhaustive pattern matching.
% -spec category_name(category()) -> string().
category_name(C) ->
    case C of
        {food} -> "food";
        {travel} -> "travel";
        {tools} -> "tools";
        {other, Lbl} -> ("other:" ++ Lbl);
        _ -> nil
    end.

%% Computes reimbursable cents: Travel and Tools at 100%, Food capped at $25, Other at 0.
% -spec reimbursable_cents(expense()) -> integer().
reimbursable_cents(E) ->
    Amt = expense_cents(E),
    case expense_cat(E) of
        {travel} -> Amt;
        {tools} -> Amt;
        {food} when (Amt > 2500) -> 2500;
        {food} -> Amt;
        {other, _} -> 0;
        _ -> nil
    end.

%% Pure tail-recursive sum of reimbursable cents across a list of expenses.
% -spec sum_reimbursable(list(expense()), integer()) -> integer().
sum_reimbursable(Items, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Acc;
        false -> sum_reimbursable(al_cdr(Items), (Acc + reimbursable_cents(al_car(Items))))
    end.

%% Builds a sample expense list and prints each category and total reimbursable cents.
% !caps: !io
% -spec main() -> integer().
main() ->
    E1 = make_expense({food}, 3200, "team lunch"),
    E2 = make_expense({travel}, 14500, "train ticket"),
    E3 = make_expense({tools}, 4900, "profiler license"),
    E4 = make_expense({other, "swag"}, 1800, "stickers"),
    Items = [E1, E2, E3, E4],
    Reimb = sum_reimbursable(Items, 0),
    print(("Categories: " ++ category_name(expense_cat(E1)) ++ ", " ++ category_name(expense_cat(E2)) ++ ", " ++ category_name(expense_cat(E3)) ++ ", " ++ category_name(expense_cat(E4)))),
    print(("Reimbursable cents: " ++ al_str(Reimb))),
    0.

%% Alien semantics helpers

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_str({'$al_nf', pos_inf}) -> "inf";
al_str({'$al_nf', neg_inf}) -> "-inf";
al_str({'$al_nf', nan}) -> "nan";
al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

