% [Alien pure view (erlang) | 41 fns, 3 structs | 3 effectful]
-module(alien_mod).
-export([ord_i64_cmp/2, show_i64_show/1, ord_str_cmp/2, show_str_show/1, ord_score_cmp/2, cmp/2, show_score_show/1, show/1, merge_sort/1, clamp/3, map_sorted/2, render/1, convert_i64_str/1, convert_score_str/1, seq_head_list/1, seq_len_list/1, seq_head_str/1, seq_len_str/1, first_or/3, with_tag/2, store_memstore_store_get/2, store_layered_s_store_get/2, store_get/2, fetch_or/3, main/0]).
-export_type([scorerec/0]).

%% Named record ordered by points first and tag second, showing traits over a user struct type.
-record(score, {tag, pts}).

%% Pure in-memory store.
-record(memstore, {m}).

%% Overlay store: a pure top map consulted before a base store of any type and any effects.
-record(layered, {top, base}).

%% Total order over one type: cmp returns a negative, zero, or positive i64 like strcmp.
% Alien trait Ord: statically monomorphized, zero runtime dispatch.
% -callback cmp(A, A) -> integer().

%% Rendering of one type to a stable, human-readable string.
% Alien trait Show: statically monomorphized, zero runtime dispatch.
% -callback show(A) -> string().

%% Structural record with an optional :note key, checked statically on map literals and updates.
-type scorerec() :: #{':note' => string(), ':pts' := integer(), ':tag' := string()}.

%% Multi-parameter conversion trait resolved at compile time from argument and expected types.
% trait Convert(A, B)
% -callback convert(A) -> B.

%% Sequence trait with an associated element type Elem, avoiding extra type parameters on callers.
% trait Seq(C)
% type Elem
% -callback seq_head(C) -> Elem | nil.
% -callback seq_len(C) -> integer().

%% Key-value source whose lookups perform effect !e: each impl binds !e, to !pure for an in-memory map or
%% to a capability for an effectful source (the !fs-ro FileStore of examples/traits_fs_demo.aln).
% Alien trait Store: statically monomorphized, zero runtime dispatch.
% Effects: !e
% -callback store_get(S, string()) -> string() | nil.

make_score(Tag, Pts) -> #score{tag = Tag, pts = Pts}.
score_p(X) -> is_record(X, score).
score_tag(#score{tag = Val}) -> Val.
score_with_tag(Rec, Val) -> Rec#score{tag = Val}.
score_pts(#score{pts = Val}) -> Val.
score_with_pts(Rec, Val) -> Rec#score{pts = Val}.

%% Three-way integer comparison normalized to -1/0/1, contracted so callers may rely on the sign
%% alone and never on a subtraction that could overflow the 61-bit fixnum range.
% local
% -spec i64_cmp(integer(), integer()) -> integer().
i64_cmp(X, Y) ->
    Result_1 = case (X < Y) of
        true -> -1;
        false -> case (X > Y) of
            true -> 1;
            false -> 0
        end
    end,
    al_assert(((Result_1 >= -1) andalso (Result_1 =< 1)), "ensures"),
    Result_1.

% Alien impl (Ord i64)
% -spec ord_i64_cmp(integer(), integer()) -> integer().
ord_i64_cmp(X, Y) ->
    i64_cmp(X, Y).

% Alien impl (Show i64)
% -spec show_i64_show(integer()) -> string().
show_i64_show(X) ->
    al_str(X).

%% Compares two strings byte by byte from index i, the loop behind the (Ord str) impl.
% local
% -spec str_cmp_at(string(), string(), integer()) -> integer().
str_cmp_at(X, Y, I) ->
    % decreases: (al_len(X) - I)
    al_assert(((I >= 0) andalso (I =< al_len(X))), "requires"),
    case ((I >= al_len(X)) andalso (I >= al_len(Y))) of
        true -> 0;
        false -> case (I >= al_len(X)) of
            true -> -1;
            false -> case (I >= al_len(Y)) of
                true -> 1;
                false -> case (al_at(X, I) < al_at(Y, I)) of
                    true -> -1;
                    false -> case (al_at(X, I) > al_at(Y, I)) of
                        true -> 1;
                        false -> str_cmp_at(X, Y, (I + 1))
                    end
                end
            end
        end
    end.

% Alien impl (Ord str)
% -spec ord_str_cmp(string(), string()) -> integer().
ord_str_cmp(X, Y) ->
    str_cmp_at(X, Y, 0).

% Alien impl (Show str)
% -spec show_str_show(string()) -> string().
show_str_show(X) ->
    X.

% Alien impl (Ord score)
% -spec ord_score_cmp(score(), score()) -> integer().
ord_score_cmp(X, Y) ->
    D = cmp(score_pts(X), score_pts(Y)),
    case (D =:= 0) of
        true -> cmp(score_tag(X), score_tag(Y));
        false -> D
    end.

% Alien resolves trait method cmp statically; this view dispatches on the implementing argument.
cmp(X, Y) when is_integer(X) ->
    ord_i64_cmp(X, Y);
cmp(X, Y) when is_list(X) ->
    ord_str_cmp(X, Y);
cmp(X, Y) ->
    ord_score_cmp(X, Y).

% Alien impl (Show score)
% -spec show_score_show(score()) -> string().
show_score_show(X) ->
    (score_tag(X) ++ ":" ++ al_str(score_pts(X))).

% Alien resolves trait method show statically; this view dispatches on the implementing argument.
show(X) when is_integer(X) ->
    show_i64_show(X);
show(X) when is_list(X) ->
    show_str_show(X);
show(X) ->
    show_score_show(X).

al_dyn_show_show({dyn, show_i64, Recv}) ->
    show_i64_show(Recv);
al_dyn_show_show({dyn, show_str, Recv}) ->
    show_str_show(Recv);
al_dyn_show_show({dyn, show_score, Recv}) ->
    show_score_show(Recv).

%% Reverses one element list onto acc in a single tail-recursive pass, the loop every worker shares.
% local
% -spec rev_onto(list(A), list(A)) -> list(A).
rev_onto(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> rev_onto(al_cdr(Xs), al_cons(al_car(Xs), Acc))
    end.

%% Reverses a list of runs, the same loop one level up, so each merge pass can rebuild in input order.
% local
% -spec rev_runs(list(list(A)), list(list(A))) -> list(list(A)).
rev_runs(Runs, Acc) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> Acc;
        false -> rev_runs(al_cdr(Runs), al_cons(al_car(Runs), Acc))
    end.

%% Merges two Ord-sorted lists into one, accumulating in reverse to stay tail recursive and stable.
% local
% requires: A: Ord
% -spec merge_onto(list(A), list(A), list(A)) -> list(A).
merge_onto(Xs, Ys, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> rev_onto(Acc, Ys);
        false -> case (Ys =:= nil orelse Ys =:= []) of
            true -> rev_onto(Acc, Xs);
            false -> case (cmp(al_car(Xs), al_car(Ys)) =< 0) of
                true -> merge_onto(al_cdr(Xs), Ys, al_cons(al_car(Xs), Acc));
                false -> merge_onto(Xs, al_cdr(Ys), al_cons(al_car(Ys), Acc))
            end
        end
    end.

%% Wraps one element as a one-element run, the base case every bottom-up merge starts from.
% local
% -spec one_run(A) -> list(A).
one_run(X) ->
    [X].

%% Seeds the bottom-up sort with one single-element run per input element, in input order.
% local
% -spec singletons(list(A), list(list(A))) -> list(list(A)).
singletons(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> rev_runs(Acc, nil);
        false -> singletons(al_cdr(Xs), al_cons(one_run(al_car(Xs)), Acc))
    end.

%% Merges adjacent run pairs once, halving the run count while preserving stability.
% local
% requires: A: Ord
% -spec merge_pass(list(list(A)), list(list(A))) -> list(list(A)).
merge_pass(Runs, Acc) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> rev_runs(Acc, nil);
        false -> case al_null(al_cdr(Runs)) of
            true -> merge_pass(al_cdr(Runs), al_cons(merge_onto(al_car(Runs), nil, nil), Acc));
            false -> merge_pass(al_cdr(al_cdr(Runs)), al_cons(merge_onto(al_car(Runs), al_car(al_cdr(Runs)), nil), Acc))
        end
    end.

%% Repeats merge passes until a single run remains, giving O(n log n) merges in O(1) stack.
% local
% requires: A: Ord
% -spec merge_rounds(list(list(A))) -> list(A).
merge_rounds(Runs) ->
    case (Runs =:= nil orelse Runs =:= []) of
        true -> nil;
        false -> case al_null(al_cdr(Runs)) of
            true -> al_car(Runs);
            false -> merge_rounds(merge_pass(Runs, nil))
        end
    end.

%% Stable bottom-up merge sort for any Ord type, specialized per element type with no dispatch.
% requires: A: Ord
% -spec merge_sort(list(A)) -> list(A).
merge_sort(Xs) ->
    merge_rounds(singletons(Xs, nil)).

%% Clamps x into the inclusive lo..hi window of any Ord type, returning one of its three arguments.
% requires: A: Ord
% -spec clamp(A, A, A) -> A.
clamp(X, Lo, Hi) ->
    Result_1 = case (cmp(X, Lo) < 0) of
        true -> Lo;
        false -> case (cmp(X, Hi) > 0) of
            true -> Hi;
            false -> X
        end
    end,
    al_assert(((Result_1 =:= X) orelse (Result_1 =:= Lo) orelse (Result_1 =:= Hi)), "ensures"),
    Result_1.

%% Applies an effect-annotated transform to every element, preserving order and the caller's effect.
% local
% !caps: !e
% -spec map_onto(fun((A) -> A), list(A), list(A)) -> list(A).
map_onto(F, Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> rev_onto(Acc, nil);
        false -> map_onto(F, al_cdr(Xs), al_cons(F(al_car(Xs)), Acc))
    end.

%% Sorts first, then maps: one constrained generic that is generic in its element type and its effect.
% !caps: !e
% requires: A: Ord
% -spec map_sorted(fun((A) -> A), list(A)) -> list(A).
map_sorted(F, Xs) ->
    map_onto(F, merge_sort(Xs), nil).

%% Joins shown elements with commas, the tail-recursive worker behind render.
% local
% requires: A: Show
% -spec show_onto(list(A), string()) -> string().
show_onto(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false ->
            show_onto(
                al_cdr(Xs),
                case (Acc =:= "") of
                    true -> show(al_car(Xs));
                    false -> (Acc ++ "," ++ show(al_car(Xs)))
                end
            )
    end.

%% Renders any Show list as a single comma-separated line, so every demo row prints identically.
% requires: A: Show
% -spec render(list(A)) -> string().
render(Xs) ->
    show_onto(Xs, "").

%% Doubles a score's points, the pure transform passed to map-sorted at the Score instance.
% local
% -spec double_pts(score()) -> score().
double_pts(S) ->
    make_score(score_tag(S), (2 * score_pts(S))).

%% Integer sample carrying duplicates and negatives, declared so its element type is inferable.
% local
% -spec nums() -> list(integer()).
nums() ->
    [42, -7, 13, 0, 13, 99, -7].

%% String sample carrying a duplicate and a shared prefix, to exercise lexicographic byte order.
% local
% -spec fruits() -> list(string()).
fruits() ->
    ["pear", "fig", "apple", "fig", "quince"].

%% Score roster whose ties on points are broken by tag, exercising both impls of the struct type.
% local
% -spec roster() -> list(score()).
roster() ->
    [make_score("mu", 30), make_score("alpha", 12), make_score("zeta", 30), make_score("beta", 7)].

% Alien impl (Convert i64 str) [convert_i64_str]
% -spec convert_i64_str(integer()) -> string().
convert_i64_str(X) ->
    al_str(X).

% Alien impl (Convert score str) [convert_score_str]
% -spec convert_score_str(score()) -> string().
convert_score_str(X) ->
    (score_tag(X) ++ "=" ++ al_str(score_pts(X))).

%% Renders a ScoreRec structural record, including its optional :note when present.
% local
% -spec format_rec(scorerec()) -> string().
format_rec(X) ->
    Note = al_map_get_or(X, ':note', ""),
    case (Note =:= "") of
        true -> (maps:get(':tag', X, nil) ++ ":" ++ al_str(maps:get(':pts', X, nil)));
        false -> (maps:get(':tag', X, nil) ++ ":" ++ al_str(maps:get(':pts', X, nil)) ++ "[" ++ Note ++ "]")
    end.

% Alien impl (Seq list-a) [seq_list]
% type Elem = A
% -spec seq_head_list(list(A)) -> A | nil.
seq_head_list(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> al_car(Xs)
    end.

% -spec seq_len_list(list(A)) -> integer().
seq_len_list(Xs) ->
    al_len(Xs).

% Alien impl (Seq str) [seq_str]
% type Elem = integer()
% -spec seq_head_str(string()) -> integer() | nil.
seq_head_str(Xs) ->
    case (al_len(Xs) =:= 0) of
        true -> nil;
        false -> al_at(Xs, 0)
    end.

% -spec seq_len_str(string()) -> integer().
seq_len_str(Xs) ->
    al_len(Xs).

%% Returns the leading element of any Seq container, falling back to default d when empty.
% where Seq(C)
% -spec first_or(map(), C, term()) -> term().
first_or(_XarW0, Xs, D) ->
    H = (maps:get(seq_head, _XarW0))(Xs),
    case (H =:= nil orelse H =:= []) of
        true -> D;
        false -> H
    end.

%% Row-polymorphic updater that replaces :tag while preserving every other key of the caller's record.
% -spec with_tag(#{':tag' := string(), _ => term()}, string()) -> #{':tag' := string(), _ => term()}.
with_tag(Rec, Tag) ->
    al_put(Rec, ':tag', Tag).

make_memstore(M) -> #memstore{m = M}.
memstore_p(X) -> is_record(X, memstore).
memstore_m(#memstore{m = Val}) -> Val.
memstore_with_m(Rec, Val) -> Rec#memstore{m = Val}.

make_layered(Top, Base) -> #layered{top = Top, base = Base}.
layered_p(X) -> is_record(X, layered).
layered_top(#layered{top = Val}) -> Val.
layered_with_top(Rec, Val) -> Rec#layered{top = Val}.
layered_base(#layered{base = Val}) -> Val.
layered_with_base(Rec, Val) -> Rec#layered{base = Val}.

% Alien impl (Store memstore)
% -spec store_memstore_store_get(memstore(), string()) -> string() | nil.
store_memstore_store_get(X, K) ->
    maps:get(K, memstore_m(X), nil).

% Alien impl (Store layered-s)
% requires: S: Store
% -spec store_layered_s_store_get(layered(S), string()) -> string() | nil.
store_layered_s_store_get(X, K) ->
    H = maps:get(K, layered_top(X), nil),
    case al_truthy(H) of
        true -> H;
        false -> store_get(layered_base(X), K)
    end.

% Alien resolves trait method store-get statically; this view dispatches on the implementing argument.
store_get(X, K) when is_tuple(X), tuple_size(X) >= 1, element(1, X) =:= memstore ->
    store_memstore_store_get(X, K);
store_get(X, K) ->
    store_layered_s_store_get(X, K).

al_dyn_store_store_get({dyn, store_memstore, Recv}, K) ->
    store_memstore_store_get(Recv, K);
al_dyn_store_store_get({dyn, store_layered_s, Recv}, K) ->
    store_layered_s_store_get(Recv, K).

%% Effect-polymorphic lookup with a default: each specialization takes its store's effects, so the pure
%% instances below run under --caps none and an effectful store requires its capability at the caller.
% !caps: !e
% requires: A: Store
% -spec fetch_or(A, string(), string()) -> string().
fetch_or(St, K, D) ->
    V = store_get(St, K),
    case al_truthy(V) of
        true -> V;
        false -> D
    end.

%% Joins a heterogeneous list of (dyn Show) trait objects, each dispatched through its own pack's vtable.
% local
% -spec show_dyns(list({dyn, atom(), any()}), string()) -> string().
show_dyns(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false ->
            show_dyns(
                al_cdr(Xs),
                begin
                    S = al_dyn_show_show(al_car(Xs)),
                    case (Acc =:= "") of
                        true -> S;
                        false -> (Acc ++ "," ++ S)
                    end
                end
            )
    end.

%% First store in a (dyn Store) chain holding k, or d; one loop serves packs of different concrete types.
% local
% -spec dyn_fetch(list({dyn, atom(), any()}), string(), string()) -> string().
dyn_fetch(Xs, K, D) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> D;
        false ->
            V = al_dyn_store_store_get(al_car(Xs), K),
            case al_truthy(V) of
                true -> V;
                false -> dyn_fetch(al_cdr(Xs), K, D)
            end
    end.

%% The Wave-T18B rows: effect-polymorphic lookups on a pure and a layered store, then the same Show and
%% Store traits used as runtime trait objects over heterogeneous element types.
% local
% -spec t18b_rows() -> list(string()).
t18b_rows() ->
    Mem = make_memstore(#{"lang" => "alien", "ed" => "mem"}),
    Layered = make_layered(#{"ed" => "top"}, Mem),
    Shows = [{dyn, show_i64, 42}, {dyn, show_str, "fig"}, {dyn, show_score, make_score("mu", 30)}],
    Chain = [{dyn, store_layered_s, Layered}, {dyn, store_memstore, Mem}],
    [
        ("fetch=" ++ fetch_or(Mem, "lang", "?") ++ "/" ++ fetch_or(Layered, "ed", "?") ++ "/" ++ fetch_or(Layered, "zz", "-")),
        ("dyn=" ++ show_dyns(Shows, "")),
        ("chain=" ++ dyn_fetch(Chain, "ed", "-") ++ "/" ++ dyn_fetch(Chain, "lang", "-") ++ "/" ++ dyn_fetch(Chain, "zz", "-"))
    ].

%% One generic sort, one generic clamp, an effect-polymorphic map, and the Wave-T15 and Wave-T18B demos.
% -spec main() -> list(string()).
main() ->
    ClampedI64 = [clamp(42, 0, 10), clamp(-7, 0, 10), clamp(5, 0, 10)],
    ClampedStr = [clamp("pear", "fig", "kiwi"), clamp("ant", "fig", "kiwi")],
    ClampedScore = [clamp(make_score("mu", 30), make_score("beta", 7), make_score("alpha", 12))],
    Rec0 = #{':tag' => "omega", ':pts' => 42},
    Rec1 = with_tag(al_put(Rec0, ':note', "top"), "prime"),
    ConvN = convert_i64_str(42),
    ConvS = convert_score_str(make_score("omega", 42)),
    Lead = first_or(
        #{seq_head => fun seq_head_list/1, seq_len => fun seq_len_list/1},
        merge_sort(roster()),
        make_score("none", 0)
    ),
    LeadByte = first_or(#{seq_head => fun seq_head_str/1, seq_len => fun seq_len_str/1}, "Alien", 0),
    ([
    render(merge_sort(nums())),
    render(merge_sort(fruits())),
    render(merge_sort(roster())),
    render(ClampedI64),
    render(ClampedStr),
    render(ClampedScore),
    render(map_sorted(fun double_pts/1, roster())),
    (ConvN ++ "/" ++ ConvS),
    format_rec(Rec1),
    (show(Lead) ++ "/" ++ al_str(seq_len_list(roster()))),
    ("b0=" ++ al_str(LeadByte) ++ "/len=" ++ al_str(seq_len_str("Alien")))
] ++ t18b_rows()).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_assert(Cond, Kind) ->
    case al_truthy(Cond) of
        true -> ok;
        false -> erlang:error({contract_failed, Kind})
    end.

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

al_put(M, K, V) when is_map(M) -> maps:put(K, V, M);
al_put({al_vec, L}, I, V) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    {Prefix, [_ | Suffix]} = lists:split(K, L),
    {al_vec, Prefix ++ [V | Suffix]}.

al_len(nil) -> 0;
al_len({al_vec, L}) -> length(L);
al_len(M) when is_map(M) -> map_size(M);
al_len(L) when is_list(L) -> length(L);
al_len(B) when is_binary(B) -> byte_size(B).

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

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

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

