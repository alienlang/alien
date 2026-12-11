% [Alien pure view (erlang) | 40 fns, 3 structs | 26 effectful]
% effects: spawn=1
-module(acr_ets).
-export([ets_new/1, ets_put/3, ets_get/2, ets_has/2, ets_del/2, ets_update_counter/3, ets_get_many/2, ets_put_many/2, ets_size/1, ets_keys/1, ets_delete_table/1]).

%% Sharded ETS table handle holding the list of typed shard actor pids.
-record(etstable, {shards, n_shards}).

%% Reply messages sent from a shard actor back to the calling actor.
%% -type etsshardreply() :: {etsreplyok, integer()} | {etsreplyval, integer(), string() | nil} | {etsreplybool, integer(), boolean()} | {etsreplyint, integer(), integer()} | {etsreplykeys, integer(), list(string())} | {etsreplymany, integer(), list({string(), string()})} | {etsreplyerr, integer(), atom()}.

%% Command messages accepted by each ETS shard actor; deadline is an absolute sys-time-ns (0 = none).
%% -type etsshardcmd() :: {etscmdput, string(), string(), pid(), integer(), integer()} | {etscmdget, string(), pid(), integer(), integer()} | {etscmdhas, string(), pid(), integer(), integer()} | {etscmddel, string(), pid(), integer(), integer()} | {etscmdupdatecounter, string(), integer(), pid(), integer(), integer()} | {etscmdsize, pid(), integer(), integer()} | {etscmdkeys, pid(), integer(), integer()} | {etscmdgetmany, list(string()), pid(), integer(), integer()} | {etscmdputmany, list({string(), string()}), pid(), integer(), integer()} | {etscmdstop}.

% module acr_ets

%% Non-inlinable hook stub rewritten by acr-pass to (call.rt (sym rt_acr_pid_alive) p).
% local
% !caps: !actors
% -spec a___acr_rt_pid_alive(pid()) -> boolean().
a___acr_rt_pid_alive(P) ->
    _S = self(),
    case (P =:= _S) of
        true -> true;
        false -> is_pid(P)
    end.

%% Allocate a process-wide unique correlation reference (falling back to clock only on stock runtime).
% local
% !caps: (!io !actors)
% -spec ets_fresh_ref() -> integer().
ets_fresh_ref() ->
    R = acr_ref:acr_make_ref(),
    case (R =:= nil orelse R =:= []) of
        true -> sys_time_ns();
        false -> R
    end.

make_etstable(Shards, NShards) -> #etstable{shards = Shards, n_shards = NShards}.
etstable_p(X) -> is_record(X, etstable).
etstable_shards(#etstable{shards = Val}) -> Val.
etstable_with_shards(Rec, Val) -> Rec#etstable{shards = Val}.
etstable_n_shards(#etstable{n_shards = Val}) -> Val.
etstable_with_n_shards(Rec, Val) -> Rec#etstable{n_shards = Val}.

%% Accumulate a DJB2-style hash one byte at a time for string keys.
% local
% -spec hash_bytes_loop(string(), integer(), integer(), integer()) -> integer().
hash_bytes_loop(S, I, N, H) ->
    case (I >= N) of
        true -> H;
        false ->
            hash_bytes_loop(
                S,
                al_wrap((I + 1)),
                N,
                (al_wrap((al_wrap((al_wrap((H bsl 5)) + H)) + al_at(S, I))) band 2147483647)
            )
    end.

%% Deterministic non-negative shard index for a string key.
% local
% -spec ets_hash_key(string(), integer()) -> integer().
ets_hash_key(Key, NShards) ->
    al_mod(hash_bytes_loop(Key, 0, al_len(Key), 5381), NShards).

%% Largest 61-bit fixnum; counters never leave the fixnum range so shard arithmetic cannot trap.
% local
% -spec ets_fx_max() -> integer().
ets_fx_max() ->
    1152921504606846975.

%% Smallest 61-bit fixnum.
% local
% -spec ets_fx_min() -> integer().
ets_fx_min() ->
    -1152921504606846976.

%% Accumulate a decimal magnitude with fixnum-only arithmetic, checking acc*10+d <= max before each step;
%% nil on a non-digit byte or when the magnitude would exceed the largest fixnum.
% local
% -spec ets_parse_digits(string(), integer(), integer(), integer()) -> integer() | nil.
ets_parse_digits(S, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            B = al_at(S, I),
            case ((B < 48) orelse (B > 57)) of
                true -> nil;
                false ->
                    D = al_wrap((B - 48)),
                    case (Acc > al_wrap(al_div(al_wrap((ets_fx_max() - D)), 10))) of
                        true -> nil;
                        false -> ets_parse_digits(S, al_wrap((I + 1)), N, al_wrap((al_wrap((Acc * 10)) + D)))
                    end
            end
    end.

%% Parse an optionally negative decimal string into a fixnum; nil when malformed or out of fixnum range.
%% The one magnitude above the largest fixnum, the smallest fixnum itself, is matched exactly.
% local
% -spec ets_parse_fixnum(string()) -> integer() | nil.
ets_parse_fixnum(S) ->
    N = al_len(S),
    Neg = ((N > 0) andalso (al_at(S, 0) =:= 45)),
    Start = case al_truthy(Neg) of
        true -> 1;
        false -> 0
    end,
    case (Start >= N) of
        true -> nil;
        false -> case (S =:= "-1152921504606846976") of
            true -> ets_fx_min();
            false -> Mag = ets_parse_digits(S, Start, N, 0),
            case (Mag =:= nil orelse Mag =:= []) of
                true -> nil;
                false -> case al_truthy(Neg) of
                    true -> al_wrap((0 - Mag));
                    false -> Mag
                end
            end
        end
    end.

%% Add delta to the counter text, returning the new fixnum or a failure symbol ('badarg / 'overflow);
%% the range check runs before the addition so fixnum arithmetic never wraps.
% local
% -spec ets_counter_add(string() | nil, integer()) -> integer() | atom().
ets_counter_add(CurText, Delta) ->
    Cur = case (CurText =:= nil orelse CurText =:= []) of
        true -> 0;
        false -> ets_parse_fixnum(CurText)
    end,
    case (Cur =:= nil orelse Cur =:= []) of
        true -> badarg;
        false -> case ((Delta > 0) andalso (Cur > al_wrap((ets_fx_max() - Delta)))) of
            true -> overflow;
            false -> case ((Delta < 0) andalso (Cur < al_wrap((ets_fx_min() - Delta)))) of
                true -> overflow;
                false -> al_wrap((Cur + Delta))
            end
        end
    end.

%% True when a request deadline has passed, so the shard drops it without applying it.
% local
% !caps: !io
% -spec ets_expired_p(integer()) -> boolean().
ets_expired_p(Deadline) ->
    ((Deadline > 0) andalso (sys_time_ns() > Deadline)).

%% Collect only present keys without a separate membership probe.
% local
% -spec ets_read_entries(#{string() => string()}, list(string()), list({string(), string()})) -> list({string(), string()}).
ets_read_entries(Data, Keys, Acc) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Acc;
        false ->
            Key = al_car(Keys),
            Value = al_map_get_or(Data, Key, nil),
            ets_read_entries(
                Data,
                al_cdr(Keys),
                case (Value =:= nil orelse Value =:= []) of
                    true -> Acc;
                    false -> al_cons(al_cons(Key, Value), Acc)
                end
            )
    end.

%% Apply writes in list order so later duplicate keys win.
% local
% -spec ets_write_entries(#{string() => string()}, list({string(), string()})) -> #{string() => string()}.
ets_write_entries(Data, Entries) ->
    case (Entries =:= nil orelse Entries =:= []) of
        true -> Data;
        false ->
            Entry = al_car(Entries),
            ets_write_entries(al_put(Data, al_car(Entry), al_cdr(Entry)), al_cdr(Entries))
    end.

%% Shard actor recv-match TCO loop managing one partition of the key-value table.
% local
% !caps: (!io !actors)
% -spec ets_shard_loop(#{string() => string()}) -> atom().
ets_shard_loop(Data) ->
    receive
        {etscmdput, Key, Val, From, Ref, Dl} -> case al_truthy(ets_expired_p(Dl)) of
            true -> ets_shard_loop(Data);
            false ->
                (From ! {etsreplyok, Ref}),
                ets_shard_loop(al_put(Data, Key, Val))
        end;
        {etscmdget, Key_1, From_1, Ref_1, Dl_1} -> case al_truthy(ets_expired_p(Dl_1)) of
            true -> nil;
            false -> (From_1 ! {etsreplyval, Ref_1, al_map_get_or(Data, Key_1, nil)})
        end,
        ets_shard_loop(Data);
        {etscmdhas, Key_2, From_2, Ref_2, Dl_2} -> case al_truthy(ets_expired_p(Dl_2)) of
            true -> nil;
            false -> (From_2 ! {etsreplybool, Ref_2, maps:is_key(Key_2, Data)})
        end,
        ets_shard_loop(Data);
        {etscmddel, Key_3, From_3, Ref_3, Dl_3} -> case al_truthy(ets_expired_p(Dl_3)) of
            true -> ets_shard_loop(Data);
            false ->
                Data1 = case maps:is_key(Key_3, Data) of
                    true -> maps:remove(Key_3, Data);
                    false -> Data
                end,
                (From_3 ! {etsreplyok, Ref_3}),
                ets_shard_loop(Data1)
        end;
        {etscmdupdatecounter, Key_4, Delta, From_4, Ref_4, Dl_4} -> case al_truthy(ets_expired_p(Dl_4)) of
            true -> ets_shard_loop(Data);
            false ->
                Res = ets_counter_add(al_map_get_or(Data, Key_4, nil), Delta),
                case is_atom(Res) of
                    true ->
                        (From_4 ! {etsreplyerr, Ref_4, Res}),
                        ets_shard_loop(Data);
                    false ->
                        NewVal = Res,
                        (From_4 ! {etsreplyint, Ref_4, NewVal}),
                        ets_shard_loop(al_put(Data, Key_4, al_str(NewVal)))
                end
        end;
        {etscmdsize, From_5, Ref_5, Dl_5} -> case al_truthy(ets_expired_p(Dl_5)) of
            true -> nil;
            false -> (From_5 ! {etsreplyint, Ref_5, al_len(Data)})
        end,
        ets_shard_loop(Data);
        {etscmdkeys, From_6, Ref_6, Dl_6} -> case al_truthy(ets_expired_p(Dl_6)) of
            true -> nil;
            false -> (From_6 ! {etsreplykeys, Ref_6, maps:keys(Data)})
        end,
        ets_shard_loop(Data);
        {etscmdgetmany, Keys, From_7, Ref_7, Dl_7} -> case al_truthy(ets_expired_p(Dl_7)) of
            true -> nil;
            false -> (From_7 ! {etsreplymany, Ref_7, ets_read_entries(Data, Keys, nil)})
        end,
        ets_shard_loop(Data);
        {etscmdputmany, Entries, From_8, Ref_8, Dl_8} -> case al_truthy(ets_expired_p(Dl_8)) of
            true -> ets_shard_loop(Data);
            false ->
                Data1_1 = ets_write_entries(Data, Entries),
                (From_8 ! {etsreplyok, Ref_8}),
                ets_shard_loop(Data1_1)
        end;
        {etscmdstop} -> stopped;
        _ -> ets_shard_loop(Data)
    end.

%% Spawn n shard actors and collect their typed pids.
% local
% !caps: (!io !actors)
% -spec ets_spawn_shards(integer(), list(pid())) -> list(pid()).
ets_spawn_shards(N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false ->
            P = spawn(fun() -> al_apply(fun() -> ets_shard_loop(#{}) end, nil) end),
            ets_spawn_shards(al_wrap((N - 1)), al_cons(P, Acc))
    end.

%% Create a new sharded ETS table with at least 1 actor shard.
% !caps: (!io !actors)
% -spec ets_new(integer()) -> etstable().
ets_new(NShards) ->
    N = case (NShards < 1) of
        true -> 1;
        false -> NShards
    end,
    Pids = ets_spawn_shards(N, nil),
    make_etstable(Pids, N).

%% Route a key to its shard actor pid.
% local
% -spec ets_shard_for(etstable(), string()) -> pid().
ets_shard_for(Tbl, Key) ->
    al_nth(ets_hash_key(Key, etstable_n_shards(Tbl)), etstable_shards(Tbl)).

%% Milliseconds a request may wait in a shard queue before it is dropped unapplied.
% local
% -spec ets_timeout_ms() -> integer().
ets_timeout_ms() ->
    10000.

%% Absolute deadline for a new request.
% local
% !caps: !io
% -spec ets_deadline() -> integer().
ets_deadline() ->
    al_wrap((sys_time_ns() + al_wrap((ets_timeout_ms() * 1000000)))).

%% Caller wait: the request deadline plus a grace period for a reply sent just before it.
% local
% -spec ets_wait_ms() -> integer().
ets_wait_ms() ->
    al_wrap((ets_timeout_ms() + 2000)).

%% Discard replies left over from earlier timed-out calls; calls are synchronous, so none are current.
% local
% !caps: !actors
% -spec ets_flush_stale() -> boolean().
ets_flush_stale() ->
    receive
        {etsreplyok, _} -> ets_flush_stale();
        {etsreplyval, _, _} -> ets_flush_stale();
        {etsreplybool, _, _} -> ets_flush_stale();
        {etsreplyint, _, _} -> ets_flush_stale();
        {etsreplykeys, _, _} -> ets_flush_stale();
        {etsreplymany, _, _} -> ets_flush_stale();
        {etsreplyerr, _, _} -> ets_flush_stale()
    after 0 ->
        true
    end.

%% Emit a scalar shard call with a fresh ref and dead-shard fast-fail, matching only its reply and optional error.
% @macro
ets_key_rpc(Tbl, Key, Command, Args, Reply, Field, ErrorReply) ->
    Guard = ['fx=', 'r2#', 'ref#'],
    Pat = case al_truthy(Field) of
        true -> [Reply, 'r2#', Field];
        false -> [Reply, 'r2#']
    end,
    Ok = [
        Pat,
        ':when',
        Guard,
        case al_truthy(Field) of
            true -> Field;
            false -> true
        end
    ],
    Timeout = [[':after', ['ets-wait-ms']], nil],
    Clauses = case al_truthy(ErrorReply) of
        true -> [Ok, [[ErrorReply, 'r2#', '_'], ':when', Guard, nil], Timeout];
        false -> [Ok, Timeout]
    end,
    [
        'let',
        [['sh#', ['ets-shard-for', Tbl, Key]]],
        [
            'if',
            ['not', ['__acr_rt_pid_alive', 'sh#']],
            nil,
            [
                progn,
                ['ets-flush-stale'],
                [
                    'let*',
                    [[['me#', [pid, etsshardreply]], [self]], ['ref#', ['ets-fresh-ref']]],
                    [send, 'sh#', [Command | al_cons(Key, (Args ++ ['me#', 'ref#', ['ets-deadline']]))]],
                    al_cons('recv-match', Clauses)
                ]
            ]
        ]
    ].

%% Insert or update a key-value pair in the sharded ETS table.
% !caps: (!io !actors)
% -spec ets_put(etstable(), string(), string()) -> boolean().
ets_put(Tbl, Key, Val) ->
    ets_key_rpc(Tbl, Key, etscmdput, Val(), etsreplyok, nil, nil).

%% Retrieve the value for a key, or nil if absent.
% !caps: (!io !actors)
% -spec ets_get(etstable(), string()) -> string() | nil.
ets_get(Tbl, Key) ->
    ets_key_rpc(Tbl, Key, etscmdget, nil, etsreplyval, val, nil).

%% Check whether a key exists in the sharded ETS table.
% !caps: (!io !actors)
% -spec ets_has(etstable(), string()) -> boolean().
ets_has(Tbl, Key) ->
    ets_key_rpc(Tbl, Key, etscmdhas, nil, etsreplybool, flag, nil).

%% Delete a key from the sharded ETS table.
% !caps: (!io !actors)
% -spec ets_del(etstable(), string()) -> boolean().
ets_del(Tbl, Key) ->
    ets_key_rpc(Tbl, Key, etscmddel, nil, etsreplyok, nil, nil).

%% Atomically add delta to a decimal counter key, returning nil on invalid input, overflow or timeout.
% !caps: (!io !actors)
% -spec ets_update_counter(etstable(), string(), integer()) -> integer() | nil.
ets_update_counter(Tbl, Key, Delta) ->
    ets_key_rpc(Tbl, Key, etscmdupdatecounter, Delta(), etsreplyint, val, etsreplyerr).

%% Group keys by shard; a read does not need to preserve input order.
% local
% -spec ets_group_keys(list(string()), integer(), #{integer() => list(string())}) -> #{integer() => list(string())}.
ets_group_keys(Keys, N, Groups) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> Groups;
        false ->
            Key = al_car(Keys),
            Idx = ets_hash_key(Key, N),
            ets_group_keys(al_cdr(Keys), N, al_put(Groups, Idx, al_cons(Key, al_map_get_or(Groups, Idx, nil))))
    end.

%% Accumulate writes in reverse input order. Reverse each group before sending.
% local
% -spec ets_group_entries(list({string(), string()}), integer(), #{integer() => list({string(), string()})}) -> #{integer() => list({string(), string()})}.
ets_group_entries(Entries, N, Groups) ->
    case (Entries =:= nil orelse Entries =:= []) of
        true -> Groups;
        false ->
            Entry = al_car(Entries),
            Idx = ets_hash_key(al_car(Entry), N),
            ets_group_entries(
                al_cdr(Entries),
                N,
                al_put(Groups, Idx, al_cons(Entry, al_map_get_or(Groups, Idx, nil)))
            )
    end.

%% Bound each wait against the same batch deadline with the scalar reply grace period.
% local
% !caps: !io
% -spec ets_batch_wait(integer()) -> integer().
ets_batch_wait(Deadline) ->
    Left = al_wrap((al_wrap((Deadline + 2000000000)) - sys_time_ns())),
    case (Left =< 0) of
        true -> 0;
        false -> al_wrap((al_wrap(al_div(Left, 1000000)) + 1))
    end.

%% Send one read batch per populated live shard; returns nil immediately if any target shard is dead.
% local
% !caps: !actors
% -spec ets_send_reads(list(pid()), integer(), #{integer() => list(string())}, pid(), integer(), integer()) -> boolean().
ets_send_reads(Shards, Idx, Groups, Me, Ref, Deadline) ->
    case (Shards =:= nil orelse Shards =:= []) of
        true -> true;
        false ->
            Keys = al_map_get_or(Groups, Idx, nil),
            case (Keys =:= nil orelse Keys =:= []) of
                true -> ets_send_reads(al_cdr(Shards), al_wrap((Idx + 1)), Groups, Me, Ref, Deadline);
                false -> case (not al_truthy(a___acr_rt_pid_alive(al_car(Shards)))) of
                    true -> nil;
                    false -> (al_car(Shards) ! {etscmdgetmany, Keys, Me, Ref, Deadline}),
                    ets_send_reads(al_cdr(Shards), al_wrap((Idx + 1)), Groups, Me, Ref, Deadline)
                end
            end
    end.

%% Send each populated live shard one ordered write batch; returns nil immediately if any target shard is dead.
% local
% !caps: !actors
% -spec ets_send_writes(list(pid()), integer(), #{integer() => list({string(), string()})}, pid(), integer(), integer()) -> boolean().
ets_send_writes(Shards, Idx, Groups, Me, Ref, Deadline) ->
    case (Shards =:= nil orelse Shards =:= []) of
        true -> true;
        false ->
            Entries = al_map_get_or(Groups, Idx, nil),
            case (Entries =:= nil orelse Entries =:= []) of
                true -> ets_send_writes(al_cdr(Shards), al_wrap((Idx + 1)), Groups, Me, Ref, Deadline);
                false -> case (not al_truthy(a___acr_rt_pid_alive(al_car(Shards)))) of
                    true -> nil;
                    false -> (al_car(Shards) ! {etscmdputmany, lists:reverse(Entries), Me, Ref, Deadline}),
                    ets_send_writes(al_cdr(Shards), al_wrap((Idx + 1)), Groups, Me, Ref, Deadline)
                end
            end
    end.

%% Merge shard replies as they arrive, discarding partial read results on timeout.
% local
% !caps: (!io !actors)
% -spec ets_await_reads(integer(), integer(), integer(), #{string() => string()}) -> #{string() => string()} | nil.
ets_await_reads(N, Ref, Deadline, Acc) ->
    case (N =:= 0) of
        true -> Acc;
        false ->
            receive
                {etsreplymany, R2, Entries} when (R2 =:= Ref) -> ets_await_reads(al_wrap((N - 1)), Ref, Deadline, ets_write_entries(Acc, Entries))
            after ets_batch_wait(Deadline) ->
                nil
            end
    end.

%% Acknowledge success only after every destination shard completes its batch.
% local
% !caps: (!io !actors)
% -spec ets_await_writes(integer(), integer(), integer()) -> boolean().
ets_await_writes(N, Ref, Deadline) ->
    case (N =:= 0) of
        true -> true;
        false ->
            receive
                {etsreplyok, R2} when (R2 =:= Ref) -> ets_await_writes(al_wrap((N - 1)), Ref, Deadline)
            after ets_batch_wait(Deadline) ->
                nil
            end
    end.

%% Read one snapshot per occupied shard, omitting missing keys. Return nil on dead shard or timeout.
% !caps: (!io !actors)
% -spec ets_get_many(etstable(), list(string())) -> #{string() => string()} | nil.
ets_get_many(Tbl, Keys) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> #{};
        false ->
            Groups = ets_group_keys(Keys, etstable_n_shards(Tbl), #{}),
            _Flushed = ets_flush_stale(),
            Ref = ets_fresh_ref(),
            Deadline = ets_deadline(),
            case al_truthy(ets_send_reads(etstable_shards(Tbl), 0, Groups, self(), Ref, Deadline)) of
                true -> ets_await_reads(al_len(Groups), Ref, Deadline, #{});
                false -> nil
            end
    end.

%% Write independently across shards; last duplicate wins. Failure may leave partial writes.
% !caps: (!io !actors)
% -spec ets_put_many(etstable(), list({string(), string()})) -> boolean().
ets_put_many(Tbl, Entries) ->
    case (Entries =:= nil orelse Entries =:= []) of
        true -> true;
        false ->
            Groups = ets_group_entries(Entries, etstable_n_shards(Tbl), #{}),
            _Flushed = ets_flush_stale(),
            Ref = ets_fresh_ref(),
            Deadline = ets_deadline(),
            case al_truthy(ets_send_writes(etstable_shards(Tbl), 0, Groups, self(), Ref, Deadline)) of
                true -> ets_await_writes(al_len(Groups), Ref, Deadline);
                false -> nil
            end
    end.

%% Accumulate shard sizes by querying each live shard sequentially (skipping dead shards without hanging).
% local
% !caps: (!io !actors)
% -spec ets_size_loop(etstable(), integer(), integer(), integer()) -> integer().
ets_size_loop(Tbl, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            Shard = al_nth(I, etstable_shards(Tbl)),
            case (not al_truthy(a___acr_rt_pid_alive(Shard))) of
                true -> ets_size_loop(Tbl, al_wrap((I + 1)), N, Acc);
                false ->
                    Me = self(),
                    Ref = ets_fresh_ref(),
                    _S = (Shard ! {etscmdsize, Me, Ref, ets_deadline()}),
                    Sz = receive
                        {etsreplyint, R2, Val} when (R2 =:= Ref) -> Val
                    after ets_wait_ms() ->
                        0
                    end,
                    ets_size_loop(Tbl, al_wrap((I + 1)), N, al_wrap((Acc + Sz)))
            end
    end.

%% Return the total number of entries across all shards (not an atomic cross-shard snapshot).
% !caps: (!io !actors)
% -spec ets_size(etstable()) -> integer().
ets_size(Tbl) ->
    ets_flush_stale(),
    ets_size_loop(Tbl, 0, etstable_n_shards(Tbl), 0).

%% Accumulate keys from each live shard sequentially (skipping dead shards without hanging).
% local
% !caps: (!io !actors)
% -spec ets_keys_loop(etstable(), integer(), integer(), list(string())) -> list(string()).
ets_keys_loop(Tbl, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            Shard = al_nth(I, etstable_shards(Tbl)),
            case (not al_truthy(a___acr_rt_pid_alive(Shard))) of
                true -> ets_keys_loop(Tbl, al_wrap((I + 1)), N, Acc);
                false ->
                    Me = self(),
                    Ref = ets_fresh_ref(),
                    _S = (Shard ! {etscmdkeys, Me, Ref, ets_deadline()}),
                    Ks = receive
                        {etsreplykeys, R2, Val} when (R2 =:= Ref) -> Val
                    after ets_wait_ms() ->
                        nil
                    end,
                    ets_keys_loop(Tbl, al_wrap((I + 1)), N, (Acc ++ Ks))
            end
    end.

%% Return all keys across all shards as a single flat list (not an atomic cross-shard snapshot).
% !caps: (!io !actors)
% -spec ets_keys(etstable()) -> list(string()).
ets_keys(Tbl) ->
    ets_flush_stale(),
    ets_keys_loop(Tbl, 0, etstable_n_shards(Tbl), nil).

%% Send stop signal to each shard actor in the list.
% local
% !caps: !actors
% -spec ets_delete_shards(list(pid())) -> boolean().
ets_delete_shards(Shards) ->
    case (Shards =:= nil orelse Shards =:= []) of
        true -> true;
        false ->
            (al_car(Shards) ! {etscmdstop}),
            ets_delete_shards(al_cdr(Shards))
    end.

%% Delete the entire ETS table by asking every shard actor to stop (asynchronous; no exit barrier).
% !caps: !actors
% -spec ets_delete_table(etstable()) -> boolean().
ets_delete_table(Tbl) ->
    ets_delete_shards(etstable_shards(Tbl)).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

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

al_nth(I, L) when is_list(L), I >= 0 ->
    case I < length(L) of
        true -> lists:nth(I + 1, L);
        false -> nil
    end;
al_nth(_, _) -> nil.

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).

