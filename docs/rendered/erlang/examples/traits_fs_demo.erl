% [Alien pure view (erlang) | 6 fns, 2 structs | 4 effectful]
-module(alien_mod).
-export([store_memstore_store_get/2, store_filestore_store_get/2, store_get/2, fetch_or/3, main/0]).

%% Pure in-memory store.
-record(memstore, {m}).

%% Read-only directory store: key k names the file dir/k.
-record(filestore, {dir}).

%% Key-value source whose lookups perform effect !e, bound by each impl.
% Alien trait Store: statically monomorphized, zero runtime dispatch.
% Effects: !e
% -callback store_get(S, string()) -> string() | nil.

make_memstore(M) -> #memstore{m = M}.
memstore_p(X) -> is_record(X, memstore).
memstore_m(#memstore{m = Val}) -> Val.
memstore_with_m(Rec, Val) -> Rec#memstore{m = Val}.

make_filestore(Dir) -> #filestore{dir = Dir}.
filestore_p(X) -> is_record(X, filestore).
filestore_dir(#filestore{dir = Val}) -> Val.
filestore_with_dir(Rec, Val) -> Rec#filestore{dir = Val}.

% Alien impl (Store memstore)
% -spec store_memstore_store_get(memstore(), string()) -> string() | nil.
store_memstore_store_get(X, K) ->
    maps:get(K, memstore_m(X), nil).

%% Drops one trailing newline, so a one-line file reads as its bare value.
% local
% -spec chomp(string()) -> string().
chomp(S) ->
    case ((al_len(S) > 0) andalso (al_at(S, al_wrap((al_len(S) - 1))) =:= 10)) of
        true -> al_sub(S, 0, al_wrap((al_len(S) - 1)));
        false -> S
    end.

% Alien impl (Store filestore)
% !caps: !fs-ro
% -spec store_filestore_store_get(filestore(), string()) -> string() | nil.
store_filestore_store_get(X, K) ->
    Path = (filestore_dir(X) ++ "/" ++ K),
    case al_truthy(sys_stat(Path)) of
        true -> chomp(read_file(Path));
        false -> nil
    end.

% Alien resolves trait method store-get statically; this view dispatches on the implementing argument.
store_get(X, K) when is_tuple(X), tuple_size(X) >= 1, element(1, X) =:= memstore ->
    store_memstore_store_get(X, K);
store_get(X, K) ->
    store_filestore_store_get(X, K).

al_dyn_store_store_get({dyn, store_memstore, Recv}, K) ->
    store_memstore_store_get(Recv, K);
al_dyn_store_store_get({dyn, store_filestore, Recv}, K) ->
    store_filestore_store_get(Recv, K).

%% Effect-polymorphic lookup with a default: pure for MemStore, !fs-ro for FileStore.
% !caps: !e
% requires: A: Store
% -spec fetch_or(A, string(), string()) -> string().
fetch_or(St, K, D) ->
    V = store_get(St, K),
    case al_truthy(V) of
        true -> V;
        false -> D
    end.

%% First store in a (dyn (Store !fs-ro)) chain holding k, or d; each call is charged !fs-ro.
% local
% !caps: !fs-ro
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

%% Pure and !fs-ro lookups, then one heterogeneous trait-object chain over both instances.
% !caps: !fs-ro
% -spec main() -> list(string()).
main() ->
    Mem = make_memstore(#{"ostype" => "mem-first", "lang" => "alien"}),
    Disk = make_filestore("/proc/sys/kernel"),
    Chain = [{dyn, store_filestore, Disk}, {dyn, store_memstore, Mem}],
    [
        ("mem=" ++ fetch_or(Mem, "lang", "?")),
        ("disk=" ++ fetch_or(Disk, "ostype", "?") ++ "/" ++ fetch_or(Disk, "no-such-key", "-")),
        ("chain=" ++ dyn_fetch(Chain, "ostype", "-") ++ "/" ++ dyn_fetch(Chain, "lang", "-") ++ "/" ++ dyn_fetch(Chain, "zz", "-"))
    ].

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_at(nil, _) -> nil;
al_at({al_vec, L}, I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L);
al_at(L, I) when is_list(L) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L).

al_len(nil) -> 0;
al_len({al_vec, L}) -> length(L);
al_len(M) when is_map(M) -> map_size(M);
al_len(L) when is_list(L) -> length(L);
al_len(B) when is_binary(B) -> byte_size(B).

al_sub({al_vec, L}, I, J) -> {al_vec, lists:sublist(L, I + 1, J - I)};
al_sub(L, I, J) when is_list(L) -> lists:sublist(L, I + 1, J - I).

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

