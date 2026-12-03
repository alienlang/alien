% [Alien pure view (erlang) | 8 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([demo/0, al_toplevel/0]).
-export_type([scoremap/0]).

%% Map associating string keys with 64-bit integer scores for lookup demos.
-type scoremap() :: #{string() => integer()}.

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

%% Returns the map value only when strictly positive, yielding nil otherwise to drive conditional macros.
% local
% -spec lookup_pos(scoremap(), string()) -> any().
lookup_pos(M, Key) ->
    V = al_map_get_or(M, Key, 0),
    case (V > 0) of
        true -> V;
        false -> nil
    end.

%% Halves even integers and returns nil for odd ones to exercise nil-short-circuiting pipelines.
% local
% -spec safe_half(integer()) -> any().
safe_half(N) ->
    case (al_mod(N, 2) == 0) of
        true -> al_div(N, 2);
        false -> nil
    end.

%% Wraps positive numbers in (ok . n) and others in (err . msg) to exercise let-ok unwrapping.
% local
% -spec parse_positive(integer()) -> any().
parse_positive(N) ->
    case (N > 0) of
        true -> al_cons(ok, N);
        false -> al_cons(err, "non-positive")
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

%% Exercises all 16 standard macros from lib/macros.aln and returns a tagged summary list.
demo() ->
    Scores = #{"alpha" => 10, "beta" => 0},
    A = when_((3 > 2), 10, 11),
    B = unless(nil, 22),
    C = if_let(v(lookup_pos(Scores, "alpha")), (v * 3), 0),
    D = when_let(v(lookup_pos(Scores, "alpha")), (v + 5)),
    E = a__to_(3, 4, fun dbl/1),
    F = doto([1, 2], car(), cdr()),
    G = let_ok((x(parse_positive(7)))(y(parse_positive((x + 3)))), al_cons(ok, (y * 2))),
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
        ]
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

al_map_get_or(M, K, D) when is_map(M) ->
    case maps:find(K, M) of
        {ok, V} -> V;
        error -> D
    end;
al_map_get_or(_, _, _) -> erlang:error(badarg).

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

