% [Alien pure view (erlang) | 13 fns, 0 structs | 1 effectful]
-module(alien_mod).
-export([demo/0, al_toplevel/0]).
-export_type([scoremap/0, optscore/0, scorecard/0, parseout/0]).

%% Map associating string keys with 64-bit integer scores for lookup demos.
-type scoremap() :: #{string() => integer()}.

%% Nullable score used by the nil-short-circuiting macro examples.
-type optscore() :: integer() | nil.

%% Fixed-shape card pairing an entry label with its normalized score.
-type scorecard() :: {string(), integer()}.

%% Closed-union payload of a parse-positive result: the accepted score or its error message.
-type parseout() :: integer() | string().

%% Increments a number by 1; used as a bare-symbol step in some-> demos.
% local
% -spec inc(integer()) -> integer().
inc(N) ->
    (N + 1).

%% Doubles a number; used as a bare-symbol step in -> and cond-> demos.
% local
% -spec dbl(integer()) -> integer().
dbl(N) ->
    (N * 2).

%% Returns the map value only when strictly positive, yielding nil otherwise as a typed (? i64).
% local
% -spec lookup_pos(scoremap(), string()) -> optscore().
lookup_pos(M, Key) ->
    V = al_map_get_or(M, Key, 0),
    case (V > 0) of
        true -> V;
        false -> nil
    end.

%% Halves even integers and returns nil for odd ones as (? i64) to drive nil-short-circuiting pipelines.
% local
% -spec safe_half(integer()) -> optscore().
safe_half(N) ->
    case (al_mod(N, 2) == 0) of
        true -> al_div(N, 2);
        false -> nil
    end.

%% Narrows a nullable OptScore to a guaranteed i64 via flow-sensitive null checking.
% local
% -spec score_or(optscore(), integer()) -> integer().
score_or(V, Fallback) ->
    case (not (V =:= nil orelse V =:= [])) of
        true -> V;
        false -> Fallback
    end.

%% Splits an integer into quotient and remainder using statically checked multiple return values.
% local
% -spec split_score(integer()) -> {integer(), integer()}.
split_score(N) ->
    {values, al_div(N, 2), al_mod(N, 2)}.

%% Packs a label and narrowed optional score into a fixed-arity heterogeneous (tuple str i64).
% local
% -spec make_score_card(string(), optscore()) -> scorecard().
make_score_card(Label, V) ->
    al_vec([Label, score_or(V, 0)]).

%% Applies an effect-polymorphic unary transform (fn (i64) i64 !e) to an integer score.
% local
% !caps: !e
% -spec apply_score(fun((integer()) -> integer()), integer()) -> integer().
apply_score(F, N) ->
    F(N).

%% Wraps positive numbers in (ok . n) and others in (err . msg) to exercise let-ok unwrapping,
%% widening each payload into the closed union (or i64 str).
% local
% -spec parse_positive(integer()) -> {atom(), parseout()}.
parse_positive(N) ->
    case (N > 0) of
        true ->
            V = N,
            al_cons(ok, V);
        false ->
            V_1 = "non-positive",
            al_cons(err, V_1)
    end.

%% Narrows a let-ok payload to i64 by ruling out the str alternative, falling back to 0 on a message.
% local
% -spec parse_out_i64(parseout()) -> integer().
parse_out_i64(V) ->
    case is_list(V) of
        true -> 0;
        false -> V
    end.

%% Wraps positive integers in result/Ok and non-positive ones in result/Err for let-result demos.
% local
% -spec check_pos_res(integer()) -> result:result(integer(), string()).
check_pos_res(N) ->
    case (N > 0) of
        true -> result:ok(N);
        false -> result:err("non-positive")
    end.

%% Looks up a strictly positive score as a typed Option for let-some and do-with demos.
% local
% -spec lookup_pos_opt(scoremap(), string()) -> result:option(integer()).
lookup_pos_opt(M, Key) ->
    V = al_map_get_or(M, Key, 0),
    case (V > 0) of
        true -> result:some(V);
        false -> result:none()
    end.

%% Exercises all 16 standard macros from lib/macros.aln alongside T7 typed helpers and returns a tagged summary list.
% -spec demo() -> list(any()).
demo() ->
    Scores = #{"alpha" => 10, "beta" => 0},
    A = when_((3 > 2), 10, 11),
    B = unless(nil, 22),
    C = if_let(v(lookup_pos(Scores, "alpha")), (v * 3), 0),
    D = when_let(v(lookup_pos(Scores, "alpha")), (v + 5)),
    E = a__to_(3, 4, fun dbl/1),
    F = doto([1, 2], car(), cdr()),
    G = let_ok(
        (x(parse_positive(7)))(y(parse_positive((parse_out_i64(x) + 3)))),
        al_cons(ok, (parse_out_i64(y) * 2))
    ),
    H = cond_let(
        v(lookup_pos(Scores, "beta"), (v + 100)),
        v(lookup_pos(Scores, "alpha"), (v + 5)),
        else_(0)
    ),
    I = some_to_(Scores, lookup_pos("alpha"), fun safe_half/1, fun inc/1),
    J = some_to_(Scores, lookup_pos("beta"), fun safe_half/1, fun inc/1),
    K = as_to_(3, n, (n + 7), (n * 2), (100 - n)),
    L = cond_to_(10, (2 > 1), 5, (2 < 1), 99, true, fun dbl/1),
    M = and_let_star_((x(lookup_pos(Scores, "alpha")))(y(safe_half(x))), (x + y)),
    Nt = score_val(make_score(42)),
    Lr = let_result((x(check_pos_res(7)))(y(check_pos_res((x + 3)))), result:ok((y * 2))),
    Ls = let_some((x(lookup_pos_opt(Scores, "alpha")))(y(result:some(5))), result:some((x + y))),
    Dw = do_with(
        'result/option-and-then',
        (x(lookup_pos_opt(Scores, "alpha")))(a_wild(result:some(0)), y(result:some(2))),
        result:some((x * y))
    ),
    Card = make_score_card("alpha", lookup_pos(Scores, "alpha")),
    Boosted = apply_score(fun(X) -> (X + 1) end, al_at(Card, 1)),
    SplitSum = begin
        {values, Q, R} = split_score(Boosted),
        (Q + R)
    end,
    [
        'macros-ok',
        ['when', A, unless, B, 'if-let', C, 'when-let', D],
        [thread, E, doto, F, 'let-ok', G, 'cond-let', H],
        ['some-ok', I, 'some-nil', J, as, K, 'cond', L, 'and-let', M],
        [
            newtype,
            Nt,
            'let-result',
            result:result_unwrap_or(Lr, 0),
            'let-some',
            result:option_unwrap_or(Ls, 0),
            'do-with',
            result:option_unwrap_or(Dw, 0)
        ],
        ['card-label', al_at(Card, 0), boosted, Boosted, 'split-sum', SplitSum]
    ].

al_toplevel() ->
    newtype(score, i64).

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

al_map_get_or(M, K, D) when is_map(M) ->
    case maps:find(K, M) of
        {ok, V} -> V;
        error -> D
    end;
al_map_get_or(_, _, _) -> erlang:error(badarg).

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

