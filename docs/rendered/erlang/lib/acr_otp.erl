% [Alien pure view (erlang) | 66 fns, 14 structs | 53 effectful]
% effects: spawn=8
-module(acr_otp).
-export([gen_start/3, gen_call/3, gen_cast/2, gen_stop/2, dyn_sup_start/3, dyn_sup_start_child/2, dyn_sup_terminate_child/2, dyn_sup_which_children/1, dyn_sup_stop/1, task_pool_start_opts/3, task_pool_start/2, task_pool_submit/3, task_pool_stop/1, acr_otp_self_check/0, pubsub_start/0, pubsub_subscribe/3, pubsub_unsubscribe/3, pubsub_publish/3, pubsub_stop/1]).

%% Supervisor bookkeeping: live children by id, children whose kill was not yet confirmed, and
%% the restart timestamps inside the sliding intensity window.
-record(dsupstate, {children, zombies, restart_ts, max_restarts, max_seconds}).

%% Pending task entry waiting in the pool queue; deadline is absolute sys-time-ns (0 = none).
-record(tppending, {ref, caller, arg, deadline}).

%% In-flight task metadata tracked per busy worker for crash fast-fail and completion checks.
-record(tpinflight, {ref, caller}).

%% Dispatcher state: idle and all workers, busy assignments, and a bounded two-list FIFO queue.
-record(tpstate, {idle, all, busy, front, back, npend, max_pend}).

%% Reply messages sent by a gen-server (or a call proxy) back to a synchronous caller.
%% -type genreply(R) :: {gencallreply, integer(), R} | {gencallfailed, integer()} | {genstopped, integer()}.

%% Command messages accepted by a gen-server actor.
%% -type genmsg(Q, R, K) :: {gencall, integer(), pid(), Q} | {gencast, K} | {genstop, integer(), pid()}.

%% Reply messages sent by a dynamic supervisor back to callers.
%% -type dynsupreply(M) :: {dynsupstarted, integer(), pid() | nil} | {dynsuptermed, integer(), boolean()} | {dynsupchildren, integer(), list({atom(), pid()})} | {dynsupstopped, integer()}.

%% Command messages accepted by a dynamic supervisor actor.
%% -type dynsupcmd(M) :: {dynsupstartchild, integer(), pid(), atom()} | {dynsuptermchild, integer(), pid(), atom()} | {dynsupwhichchildren, integer(), pid()} | {dynsupstop, integer(), pid()} | {dynsupchildlinked, pid()}.

%% Reply messages sent from a task pool back to a submitter (TpFull: queue at max-pending).
%% -type taskpoolreply(R) :: {tpresult, integer(), R} | {tperror, integer()} | {tpfull, integer()}.

%% Command messages accepted by a task-pool worker actor.
%% -type tpworkercmd(A, R) :: {tpruntask, integer(), pid(), A} | {tpworkerstop}.

%% Command messages accepted by a task-pool dispatcher actor.
%% -type taskpoolcmd(A, R) :: {tpsubmit, integer(), pid(), A, integer()} | {tpdone, integer(), pid(), R, pid()} | {tppoolstop}.

%% Message protocol accepted by pub-sub subscribers: published events or control tags.
%% -type pubsubsubmsg(Q) :: {psevent, atom(), Q} | {psctrl, atom()}.

%% Reply messages sent by a pub-sub actor back to callers.
%% -type pubsubreply() :: {pubsubstopped, integer()}.

%% Command messages accepted by a pub-sub actor.
%% -type pubsubcmd(Q) :: {pssubscribe, atom(), pid()} | {psunsubscribe, atom(), pid()} | {pspublish, atom(), Q} | {psstop, integer(), pid()}.

% module acr_otp

%% Non-inlinable hook stub rewritten by acr-pass to (call.rt (sym rt_acr_demonitor) ref).
% local
% !caps: !actors
% -spec a___acr_rt_demonitor(integer()) -> boolean().
a___acr_rt_demonitor(Ref) ->
    _S = self(),
    case is_pid(_S) of
        true -> (Ref >= 0);
        false -> nil
    end.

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

%% Cancel an active remote monitor by reference to avoid stale down messages.
% local
% !caps: !actors
% -spec otp_demonitor(integer()) -> boolean().
otp_demonitor(Ref) ->
    a___acr_rt_demonitor(Ref).

%% Allocate a process-wide unique correlation reference (falling back to clock only on stock runtime).
% local
% !caps: (!io !actors)
% -spec otp_fresh_ref() -> integer().
otp_fresh_ref() ->
    R = acr_ref:acr_make_ref(),
    case (R =:= nil orelse R =:= []) of
        true -> sys_time_ns();
        false -> R
    end.

%% Clamp a non-negative millisecond duration to 1_000_000_000 ms so ns scaling and grace additions never wrap i64.
% local
% -spec otp_clamp_ms(integer()) -> integer().
otp_clamp_ms(Ms) ->
    case (Ms =< 0) of
        true -> 0;
        false -> case (Ms > 1000000000) of
            true -> 1000000000;
            false -> Ms
        end
    end.

%% Emit a recv-match blocking forever when neg-expr < 0 or timing out after after-expr with default-expr.
% @macro
recv_match_opt(NegExpr, AfterExpr, DefaultExpr, Clauses) ->
    [
        'if',
        ['fx<', NegExpr, 0],
        al_cons('recv-match', Clauses),
        al_cons('recv-match', (Clauses ++ [[[':after', AfterExpr], DefaultExpr]]))
    ].

%% Main gen-server recv-match TCO loop dispatching calls, casts, and stop requests.
% local
% !caps: (!actors !ec !ek)
% -spec gen_srv_loop(S, fun((S, Q) -> {S, R}), fun((S, K) -> S)) -> atom().
gen_srv_loop(State, HandleCall, HandleCast) ->
    receive
        {gencall, Ref, From, Req} -> Result = HandleCall(State, Req),
        NewState = al_car(Result),
        Reply = al_cdr(Result),
        (From ! {gencallreply, Ref, Reply}),
        gen_srv_loop(NewState, HandleCall, HandleCast);
        {gencast, Msg} -> NewState_1 = HandleCast(State, Msg),
        gen_srv_loop(NewState_1, HandleCall, HandleCast);
        {genstop, Ref_1, From_1} -> (From_1 ! {genstopped, Ref_1}),
        stopped;
        _ -> gen_srv_loop(State, HandleCall, HandleCast)
    end.

%% Spawn a typed gen-server actor with initial state and synchronous call / async cast handlers.
% !caps: (!actors !ec !ek)
% -spec gen_start(S, fun((S, Q) -> {S, R}), fun((S, K) -> S)) -> pid().
gen_start(InitState, HandleCall, HandleCast) ->
    spawn(fun() -> al_apply(fun() -> gen_srv_loop(InitState, HandleCall, HandleCast) end, nil) end).

%% Discard gen-server replies left over from earlier timed-out calls (calls are synchronous).
% local
% !caps: !actors
% -spec gen_flush_stale() -> boolean().
gen_flush_stale() ->
    receive
        {gencallreply, _, _} -> gen_flush_stale();
        {gencallfailed, _} -> gen_flush_stale();
        {genstopped, _} -> gen_flush_stale()
    after 0 ->
        true
    end.

%% Consume a one-shot proxy's terminal DOWN so completed calls leave zero stale mail.
% local
% !caps: !actors
% -spec otp_await_down(pid()) -> boolean().
otp_await_down(P) ->
    receive
        [down, From, _] when (From =:= P) -> true
    after 1000 ->
        nil
    end.

%% Wait in a call proxy for the reply, the server's exit (link or remote monitor), or the timeout.
% local
% !caps: (!io !actors)
% -spec gen_proxy_wait(pid(), integer(), integer(), integer()) -> {boolean(), R} | nil.
gen_proxy_wait(Srv, Ref, Mref, TimeoutMs) ->
    recv_match_opt(
        TimeoutMs,
        TimeoutMs,
        nil,
        [({gencallreply, r2, reply})(':when', (r2 =:= Ref), al_cons(true, reply)), ([exit, p, '_'])(':when', (p =:= Srv), nil), ([':down', mr, '_', '_'])(':when', ((Mref > 0) andalso (mr =:= Mref)), nil)]
    ).

%% One-shot call proxy: sends the request before linking srv (so a send failure such as full
%% mailbox or unserializable payload can never propagate an abnormal exit signal into srv),
%% then watches srv through a removable link (or cancellable remote monitor) and forwards one outcome.
% local
% !caps: (!io !actors)
% -spec gen_call_proxy(pid(), Q, integer(), pid(), integer()) -> atom().
gen_call_proxy(Srv, Req, Ref, Caller, TimeoutMs) ->
    acr_supervisor:trap_exit(true),
    Me = self(),
    case (not al_truthy(a___acr_rt_pid_alive(Srv))) of
        true ->
            (Caller ! {gencallfailed, Ref}),
            noproc;
        false ->
            (Srv ! {gencall, Ref, Me, Req}),
            acr_supervisor:link(Srv),
            Early = receive
                {gencallreply, R2, Reply} when (R2 =:= Ref) -> al_cons(true, Reply)
            after 0 ->
                nil
            end,
            case (not (Early =:= nil orelse Early =:= [])) of
                true ->
                    acr_supervisor:unlink(Srv),
                    (Caller ! {gencallreply, Ref, al_cdr(Early)}),
                    done;
                false ->
                    Mref = receive
                        [exit, P, Why] when ((P =:= Srv) andalso (Why =:= noproc)) -> M = erlang:monitor(process, Srv),
                        case is_number(M) of
                            true -> al_wrap((M + 0));
                            false -> -1
                        end
                    after 0 ->
                        0
                    end,
                    case (Mref < 0) of
                        true ->
                            Late = receive
                                {gencallreply, R2_1, Reply_1} when (R2_1 =:= Ref) -> al_cons(true, Reply_1)
                            after 0 ->
                                nil
                            end,
                            case (Late =:= nil orelse Late =:= []) of
                                true -> (Caller ! {gencallfailed, Ref});
                                false -> (Caller ! {gencallreply, Ref, al_cdr(Late)})
                            end,
                            noproc;
                        false ->
                            Got = gen_proxy_wait(Srv, Ref, Mref, TimeoutMs),
                            case (Mref > 0) of
                                true -> otp_demonitor(Mref);
                                false -> acr_supervisor:unlink(Srv)
                            end,
                            case (Got =:= nil orelse Got =:= []) of
                                true -> (Caller ! {gencallfailed, Ref});
                                false -> (Caller ! {gencallreply, Ref, al_cdr(Got)})
                            end,
                            done
                    end
            end
    end.

%% Synchronous call with crash fast-fail and timeout; a monitored one-shot proxy keeps the server's
%% monitor list bounded, absorbs late replies, and fast-fails if sending the request fails.
% !caps: (!io !actors)
% -spec gen_call(pid(), Q, integer()) -> R | nil.
gen_call(Srv, Req, TimeoutMs) ->
    case (not al_truthy(a___acr_rt_pid_alive(Srv))) of
        true -> nil;
        false ->
            gen_flush_stale(),
            Me = self(),
            Ref = otp_fresh_ref(),
            Tms = case (TimeoutMs < 0) of
                true -> -1;
                false -> otp_clamp_ms(TimeoutMs)
            end,
            Proxy = spawn(fun() -> al_apply(fun() -> gen_call_proxy(Srv, Req, Ref, Me, Tms) end, nil) end),
            erlang:monitor(process, Proxy),
            recv_match_opt(
                Tms,
                al_wrap((Tms + 2000)),
                nil,
                [({gencallreply, r2, reply})(':when', (r2 =:= Ref), otp_await_down(Proxy), reply), ({gencallfailed, r2})(':when', (r2 =:= Ref), otp_await_down(Proxy), nil), ([down, p, '_'])(':when', (p =:= Proxy), nil)]
            )
    end.

%% Asynchronous fire-and-forget cast to a gen-server.
% !caps: !actors
% -spec gen_cast(pid(), K) -> boolean().
gen_cast(Srv, Msg) ->
    (Srv ! {gencast, Msg}).

%% Cleanly stop a gen-server, returning t on stop or already-down and nil on timeout.
%% The single monitor it installs is released when the server exits.
% !caps: (!io !actors)
% -spec gen_stop(pid(), integer()) -> boolean().
gen_stop(Srv, TimeoutMs) ->
    gen_flush_stale(),
    Me = self(),
    Ref = otp_fresh_ref(),
    Tms = otp_clamp_ms(TimeoutMs),
    Mref = erlang:monitor(process, Srv),
    (Srv ! {genstop, Ref, Me}),
    How = receive
        {genstopped, R2} when (R2 =:= Ref) -> stopped;
        [down, P, _] when (is_pid(P) andalso (P =:= Srv)) -> down;
        [':down', Mr, _, _] when (is_number(Mref) andalso (Mr =:= Mref)) -> down
    after Tms ->
        nil
    end,
    case is_number(Mref) of
        true -> otp_demonitor(al_wrap((Mref + 0)));
        false -> nil
    end,
    case (How =:= nil orelse How =:= []) of
        true -> nil;
        false -> case ((How =:= stopped) andalso (not is_number(Mref))) of
            true -> receive
                [down, P_1, _] when (is_pid(P_1) andalso (P_1 =:= Srv)) -> true
            after 1000 ->
                true
            end;
            false -> true
        end
    end.

make_dsupstate(Children, Zombies, RestartTs, MaxRestarts, MaxSeconds) -> #dsupstate{children = Children, zombies = Zombies, restart_ts = RestartTs, max_restarts = MaxRestarts, max_seconds = MaxSeconds}.
dsupstate_p(X) -> is_record(X, dsupstate).
dsupstate_children(#dsupstate{children = Val}) -> Val.
dsupstate_with_children(Rec, Val) -> Rec#dsupstate{children = Val}.
dsupstate_zombies(#dsupstate{zombies = Val}) -> Val.
dsupstate_with_zombies(Rec, Val) -> Rec#dsupstate{zombies = Val}.
dsupstate_restart_ts(#dsupstate{restart_ts = Val}) -> Val.
dsupstate_with_restart_ts(Rec, Val) -> Rec#dsupstate{restart_ts = Val}.
dsupstate_max_restarts(#dsupstate{max_restarts = Val}) -> Val.
dsupstate_with_max_restarts(Rec, Val) -> Rec#dsupstate{max_restarts = Val}.
dsupstate_max_seconds(#dsupstate{max_seconds = Val}) -> Val.
dsupstate_with_max_seconds(Rec, Val) -> Rec#dsupstate{max_seconds = Val}.

%% Prune restart timestamps strictly older than window-ns relative to now (overflow-proof age check).
% local
% -spec dsup_prune_ts(list(integer()), integer(), integer(), list(integer())) -> list(integer()).
dsup_prune_ts(Ts, Now, WindowNs, Acc) ->
    case (Ts =:= nil orelse Ts =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_wrap((Now - al_car(Ts))) =< WindowNs) of
            true -> dsup_prune_ts(al_cdr(Ts), Now, WindowNs, al_cons(al_car(Ts), Acc));
            false -> dsup_prune_ts(al_cdr(Ts), Now, WindowNs, Acc)
        end
    end.

%% Spawn a child that links itself to the supervisor and confirms the link before running its body,
%% preventing both spurious noproc reports on fast normal exit and unlinked ghost children if killed
%% immediately after dyn-sup-start-child returns.
% local
% !caps: (!actors !ef)
% -spec dsup_spawn_child(pid(), fun((atom()) -> R), atom()) -> pid().
dsup_spawn_child(SupSelf, Body, Cid) ->
    C = spawn(fun() -> al_apply(fun() -> acr_supervisor:link(SupSelf),
    begin
        Me = self(),
        (SupSelf ! {dynsupchildlinked, Me})
    end,
    Body(Cid) end, nil) end),
    receive
        {dynsupchildlinked, P} when (P =:= C) -> C
    after 5000 ->
        C
    end.

%% Await 'down for every pid in the map until the shared deadline; returns the pids still alive.
% local
% !caps: (!io !actors)
% -spec dsup_await_downs(#{pid() => boolean()}, integer()) -> #{pid() => boolean()}.
dsup_await_downs(Waiting, DeadlineNs) ->
    case (al_len(Waiting) =:= 0) of
        true -> Waiting;
        false ->
            Rem = al_wrap((DeadlineNs - sys_time_ns())),
            case (Rem =< 0) of
                true -> Waiting;
                false ->
                    RemMs = al_wrap((1 + al_wrap(al_div(al_wrap((Rem - 1)), 1000000)))),
                    receive
                        [down, P, _] ->
                            case (is_pid(P) andalso maps:is_key(P, Waiting)) of
                                true -> dsup_await_downs(maps:remove(P, Waiting), DeadlineNs);
                                false -> error(invalid_message)
                            end
                    after RemMs ->
                        Waiting
                    end
            end
    end.

%% Monitor and kill every child pid without waiting, collecting the pids that owe a 'down.
% local
% !caps: !actors
% -spec dsup_kill_pids(list(pid()), #{pid() => boolean()}) -> #{pid() => boolean()}.
dsup_kill_pids(Pids, Acc) ->
    case (Pids =:= nil orelse Pids =:= []) of
        true -> Acc;
        false ->
            P = al_car(Pids),
            erlang:monitor(process, P),
            acr_supervisor:exit_actor(P, kill),
            dsup_kill_pids(al_cdr(Pids), al_put(Acc, P, true))
    end.

%% Collect the pid values of a children map.
% local
% -spec dsup_pids_of(list(atom()), #{atom() => pid()}, list(pid())) -> list(pid()).
dsup_pids_of(Ks, Ch, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false -> dsup_pids_of(al_cdr(Ks), Ch, al_cons(maps:get(al_car(Ks), Ch, nil), Acc))
    end.

%% Kill all children concurrently and wait for them under one shared deadline; t when all died.
% local
% !caps: (!io !actors)
% -spec dsup_kill_all(#{atom() => pid()}, integer()) -> boolean().
dsup_kill_all(Ch, TimeoutMs) ->
    Tms = otp_clamp_ms(TimeoutMs),
    Waiting = dsup_kill_pids(dsup_pids_of(maps:keys(Ch), Ch, nil), #{}),
    Left = dsup_await_downs(Waiting, al_wrap((sys_time_ns() + al_wrap((Tms * 1000000))))),
    (al_len(Left) =:= 0).

%% Kill both live children and unreaped zombies concurrently under one shared deadline.
% local
% !caps: (!io !actors)
% -spec dsup_kill_both(#{atom() => pid()}, #{atom() => pid()}, integer()) -> boolean().
dsup_kill_both(Ch, Zs, TimeoutMs) ->
    Tms = otp_clamp_ms(TimeoutMs),
    AllPids = dsup_pids_of(maps:keys(Zs), Zs, dsup_pids_of(maps:keys(Ch), Ch, nil)),
    Waiting = dsup_kill_pids(AllPids, #{}),
    Left = dsup_await_downs(Waiting, al_wrap((sys_time_ns() + al_wrap((Tms * 1000000))))),
    (al_len(Left) =:= 0).

%% Collect (pair id pid) entries from the children map tail-recursively.
% local
% -spec dsup_children_list(list(atom()), #{atom() => pid()}, list({atom(), pid()})) -> list({atom(), pid()}).
dsup_children_list(Ks, Ch, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> lists:reverse(Acc);
        false ->
            K = al_car(Ks),
            dsup_children_list(al_cdr(Ks), Ch, al_cons(al_cons(K, maps:get(K, Ch, nil)), Acc))
    end.

%% Find the child id whose pid matches dead-pid, or nil.
% local
% -spec dsup_find_id_by_pid(list(atom()), #{atom() => pid()}, pid()) -> atom() | nil.
dsup_find_id_by_pid(Ks, Ch, DeadPid) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> nil;
        false -> case (maps:get(al_car(Ks), Ch, nil) =:= DeadPid) of
            true -> al_car(Ks);
            false -> dsup_find_id_by_pid(al_cdr(Ks), Ch, DeadPid)
        end
    end.

%% Copy a supervisor state with new children and zombie maps.
% local
% -spec dsup_with(dsupstate(M), #{atom() => pid()}, #{atom() => pid()}) -> dsupstate(M).
dsup_with(St, Ch, Zs) ->
    make_dsupstate(
        Ch,
        Zs,
        dsupstate_restart_ts(St),
        dsupstate_max_restarts(St),
        dsupstate_max_seconds(St)
    ).

%% Forget a zombie child once its exit or down notice proves it is gone.
% local
% -spec dsup_reap_zombie(dsupstate(M), pid()) -> dsupstate(M).
dsup_reap_zombie(St, Dead) ->
    Zs = dsupstate_zombies(St),
    Zid = dsup_find_id_by_pid(maps:keys(Zs), Zs, Dead),
    case (Zid =:= nil orelse Zid =:= []) of
        true -> St;
        false -> dsup_with(St, dsupstate_children(St), maps:remove(Zid, Zs))
    end.

%% Dynamic supervisor loop with captured child body closure for child (re)spawning.
% local
% !caps: (!io !actors !ef)
% -spec dsup_loop(fun((atom()) -> R), dsupstate(M)) -> atom().
dsup_loop(Body, St) ->
    Me = self(),
    Children = dsupstate_children(St),
    Zombies = dsupstate_zombies(St),
    receive
        {dynsupstartchild, Ref, From, Cid} -> case (maps:is_key(Cid, Children) orelse maps:is_key(Cid, Zombies)) of
            true ->
                (From ! {dynsupstarted, Ref, nil}),
                dsup_loop(Body, St);
            false ->
                Cpid = dsup_spawn_child(Me, Body, Cid),
                (From ! {dynsupstarted, Ref, Cpid}),
                dsup_loop(Body, dsup_with(St, al_put(Children, Cid, Cpid), Zombies))
        end;
        {dynsuptermchild, Ref_1, From_1, Cid_1} -> case (not maps:is_key(Cid_1, Children)) of
            true ->
                (From_1 ! {dynsuptermed, Ref_1, nil}),
                dsup_loop(Body, St);
            false ->
                Cpid_1 = maps:get(Cid_1, Children, nil),
                Dead = dsup_kill_all(al_put(#{}, Cid_1, Cpid_1), 5000),
                (From_1 ! {dynsuptermed, Ref_1, Dead}),
                dsup_loop(
                    Body,
                    dsup_with(
                        St,
                        maps:remove(Cid_1, Children),
                        case al_truthy(Dead) of
                            true -> Zombies;
                            false -> al_put(Zombies, Cid_1, Cpid_1)
                        end
                    )
                )
        end;
        {dynsupwhichchildren, Ref_2, From_2} -> (From_2 ! {dynsupchildren, Ref_2, dsup_children_list(maps:keys(Children), Children, nil)}),
        dsup_loop(Body, St);
        {dynsupstop, Ref_3, From_3} -> dsup_kill_both(Children, Zombies, 5000),
        (From_3 ! {dynsupstopped, Ref_3}),
        stopped;
        [down, DeadPid, _] -> dsup_loop(
            Body,
            case is_pid(DeadPid) of
                true -> dsup_reap_zombie(St, DeadPid);
                false -> St
            end
        );
        [exit, DeadPid_1, Reason] -> Cid_2 = case is_pid(DeadPid_1) of
            true -> dsup_find_id_by_pid(maps:keys(Children), Children, DeadPid_1);
            false -> nil
        end,
        case (Cid_2 =:= nil orelse Cid_2 =:= []) of
            true -> dsup_loop(
                Body,
                case is_pid(DeadPid_1) of
                    true -> dsup_reap_zombie(St, DeadPid_1);
                    false -> St
                end
            );
            false -> case (Reason =:= normal) of
                true -> dsup_loop(Body, dsup_with(St, maps:remove(Cid_2, Children), Zombies));
                false -> Now = sys_time_ns(),
                WinSec = begin
                    S0 = dsupstate_max_seconds(St),
                    case (S0 < 1) of
                        true -> 1;
                        false -> case (S0 > 1000000000) of
                            true -> 1000000000;
                            false -> S0
                        end
                    end
                end,
                WindowNs = al_wrap((WinSec * 1000000000)),
                Recent = al_cons(Now, dsup_prune_ts(dsupstate_restart_ts(St), Now, WindowNs, nil)),
                case (al_len(Recent) > dsupstate_max_restarts(St)) of
                    true ->
                        dsup_kill_both(maps:remove(Cid_2, Children), Zombies, 5000),
                        'max-restarts';
                    false ->
                        NewPid = dsup_spawn_child(Me, Body, Cid_2),
                        dsup_loop(
                            Body,
                            make_dsupstate(
                                al_put(Children, Cid_2, NewPid),
                                Zombies,
                                Recent,
                                dsupstate_max_restarts(St),
                                dsupstate_max_seconds(St)
                            )
                        )
                end
            end
        end;
        _ -> dsup_loop(Body, St)
    end.

%% Spawn a dynamic supervisor whose children run child-body (given the child id) under a sliding
%% restart-intensity window; each child is linked to the supervisor before its body starts.
% !caps: (!io !actors !ef)
% -spec dyn_sup_start(integer(), integer(), fun((atom()) -> R)) -> pid().
dyn_sup_start(MaxRestarts, MaxSeconds, ChildBody) ->
    case (MaxRestarts < 0) of
        true -> error(("dyn-sup: max-restarts must be >= 0, got: " ++ al_str(MaxRestarts)));
        false -> case (MaxSeconds < 1) of
            true -> error(("dyn-sup: max-seconds must be >= 1, got: " ++ al_str(MaxSeconds)));
            false -> Wsec = case (MaxSeconds > 1000000000) of
                true -> 1000000000;
                false -> MaxSeconds
            end,
            spawn(fun() -> al_apply(fun() -> acr_supervisor:trap_exit(true),
    dsup_loop(ChildBody, make_dsupstate(#{}, #{}, nil, MaxRestarts, Wsec)) end, nil) end)
        end
    end.

%% Discard dynamic-supervisor replies left over from earlier timed-out calls.
% local
% !caps: !actors
% -spec dsup_flush_stale() -> boolean().
dsup_flush_stale() ->
    receive
        {dynsupstarted, _, _} -> dsup_flush_stale();
        {dynsuptermed, _, _} -> dsup_flush_stale();
        {dynsupchildren, _, _} -> dsup_flush_stale();
        {dynsupstopped, _} -> dsup_flush_stale()
    after 0 ->
        true
    end.

%% Emit a synchronous dynamic-supervisor RPC: fast-fail if dead, flush stale replies, match on fresh ref.
% @macro
dsup_rpc(SupPid, MsgCtor, MsgArgs, ReplyCtor, HasVal) ->
    ReplyPat = case al_truthy(HasVal) of
        true -> [ReplyCtor, r2, val];
        false -> [ReplyCtor, r2]
    end,
    ReplyRes = case al_truthy(HasVal) of
        true -> val;
        false -> true
    end,
    [
        'if',
        ['not', ['__acr_rt_pid_alive', SupPid]],
        nil,
        [
            progn,
            ['dsup-flush-stale'],
            [
                'let*',
                [[[me, [pid, [dynsupreply, m]]], [self]], [ref, ['otp-fresh-ref']]],
                [send, SupPid, [MsgCtor | [ref | al_cons(me, MsgArgs)]]],
                ['recv-match', [ReplyPat, ':when', ['fx=', r2, ref], ReplyRes], [[':after', 10000], nil]]
            ]
        ]
    ].

%% Request the dynamic supervisor to start a new child by id; nil if the id is taken or still dying.
% !caps: (!io !actors)
% -spec dyn_sup_start_child(pid(), atom()) -> pid() | nil.
dyn_sup_start_child(SupPid, Id) ->
    dsup_rpc(SupPid, dynsupstartchild, Id(), dynsupstarted, true).

%% Terminate a child by id; t only when its death was confirmed, nil if unknown or not yet dead.
% !caps: (!io !actors)
% -spec dyn_sup_terminate_child(pid(), atom()) -> boolean().
dyn_sup_terminate_child(SupPid, Id) ->
    dsup_rpc(SupPid, dynsuptermchild, Id(), dynsuptermed, true).

%% Query the dynamic supervisor for the current list of children as (list (pair sym pid)).
% !caps: (!io !actors)
% -spec dyn_sup_which_children(pid()) -> list({atom(), pid()}).
dyn_sup_which_children(SupPid) ->
    dsup_rpc(SupPid, dynsupwhichchildren, nil, dynsupchildren, true).

%% Cleanly stop the dynamic supervisor, killing all children concurrently (5 s shared deadline).
% !caps: (!io !actors)
% -spec dyn_sup_stop(pid()) -> boolean().
dyn_sup_stop(SupPid) ->
    dsup_rpc(SupPid, dynsupstop, nil, dynsupstopped, nil).

make_tppending(Ref, Caller, Arg, Deadline) -> #tppending{ref = Ref, caller = Caller, arg = Arg, deadline = Deadline}.
tppending_p(X) -> is_record(X, tppending).
tppending_ref(#tppending{ref = Val}) -> Val.
tppending_with_ref(Rec, Val) -> Rec#tppending{ref = Val}.
tppending_caller(#tppending{caller = Val}) -> Val.
tppending_with_caller(Rec, Val) -> Rec#tppending{caller = Val}.
tppending_arg(#tppending{arg = Val}) -> Val.
tppending_with_arg(Rec, Val) -> Rec#tppending{arg = Val}.
tppending_deadline(#tppending{deadline = Val}) -> Val.
tppending_with_deadline(Rec, Val) -> Rec#tppending{deadline = Val}.

make_tpinflight(Ref, Caller) -> #tpinflight{ref = Ref, caller = Caller}.
tpinflight_p(X) -> is_record(X, tpinflight).
tpinflight_ref(#tpinflight{ref = Val}) -> Val.
tpinflight_with_ref(Rec, Val) -> Rec#tpinflight{ref = Val}.
tpinflight_caller(#tpinflight{caller = Val}) -> Val.
tpinflight_with_caller(Rec, Val) -> Rec#tpinflight{caller = Val}.

make_tpstate(Idle, All, Busy, Front, Back, Npend, MaxPend) -> #tpstate{idle = Idle, all = All, busy = Busy, front = Front, back = Back, npend = Npend, max_pend = MaxPend}.
tpstate_p(X) -> is_record(X, tpstate).
tpstate_idle(#tpstate{idle = Val}) -> Val.
tpstate_with_idle(Rec, Val) -> Rec#tpstate{idle = Val}.
tpstate_all(#tpstate{all = Val}) -> Val.
tpstate_with_all(Rec, Val) -> Rec#tpstate{all = Val}.
tpstate_busy(#tpstate{busy = Val}) -> Val.
tpstate_with_busy(Rec, Val) -> Rec#tpstate{busy = Val}.
tpstate_front(#tpstate{front = Val}) -> Val.
tpstate_with_front(Rec, Val) -> Rec#tpstate{front = Val}.
tpstate_back(#tpstate{back = Val}) -> Val.
tpstate_with_back(Rec, Val) -> Rec#tpstate{back = Val}.
tpstate_npend(#tpstate{npend = Val}) -> Val.
tpstate_with_npend(Rec, Val) -> Rec#tpstate{npend = Val}.
tpstate_max_pend(#tpstate{max_pend = Val}) -> Val.
tpstate_with_max_pend(Rec, Val) -> Rec#tpstate{max_pend = Val}.

%% Emit a make-tpstate expression replacing only the specified (:field expr) pairs on st.
% @macro
upd_tpstate(St, Updates) ->
    Sv = case is_atom(St) of
        true -> St;
        false -> '__tp_st'
    end,
    Fields = [
        al_cons(':idle', 'tpstate-idle'),
        al_cons(':all', 'tpstate-all'),
        al_cons(':busy', 'tpstate-busy'),
        al_cons(':front', 'tpstate-front'),
        al_cons(':back', 'tpstate-back'),
        al_cons(':npend', 'tpstate-npend'),
        al_cons(':max-pend', 'tpstate-max-pend')
    ],
    FindUpd = fun(Self, F, AccFn, Us) -> case (Us =:= nil orelse Us =:= []) of
            true -> [AccFn, Sv];
            false -> case (al_car(al_car(Us)) =:= F) of
                true -> al_car(al_cdr(al_car(Us)));
                false -> Self(Self, F, AccFn, al_cdr(Us))
            end
        end end,
    Args = fun(Self_1, Fs, Acc) -> case (Fs =:= nil orelse Fs =:= []) of
            true -> lists:reverse(Acc);
            false -> Self_1(Self_1, al_cdr(Fs), al_cons(FindUpd(FindUpd, al_car(al_car(Fs)), al_cdr(al_car(Fs)), Updates), Acc))
        end end,
    Form = al_cons('make-tpstate', Args(Args, Fields, nil)),
    case is_atom(St) of
        true -> Form;
        false -> ['let', [[Sv, St]], Form]
    end.

%% Worker actor loop: executes captured worker-fn on submitted args and reports results to the pool.
% local
% !caps: (!actors !e)
% -spec tp_worker_loop(pid(), fun((A) -> R)) -> atom().
tp_worker_loop(Pool, WorkerFn) ->
    Me = self(),
    receive
        {tpruntask, Ref, Caller, Arg} -> begin
            Result = WorkerFn(Arg),
            (Pool ! {tpdone, Ref, Caller, Result, Me})
        end,
        tp_worker_loop(Pool, WorkerFn);
        {tpworkerstop} -> stopped;
        _ -> tp_worker_loop(Pool, WorkerFn)
    end.

%% Send stop signal to all workers.
% local
% !caps: !actors
% -spec tp_stop_workers(list(pid())) -> boolean().
tp_stop_workers(Ws) ->
    case (Ws =:= nil orelse Ws =:= []) of
        true -> true;
        false ->
            (al_car(Ws) ! {tpworkerstop}),
            tp_stop_workers(al_cdr(Ws))
    end.

%% Remove a specific worker pid from a worker list.
% local
% -spec tp_remove_worker(list(pid()), pid(), list(pid())) -> list(pid()).
tp_remove_worker(Ws, Target, Acc) ->
    case (Ws =:= nil orelse Ws =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_car(Ws) =:= Target) of
            true -> tp_remove_worker(al_cdr(Ws), Target, Acc);
            false -> tp_remove_worker(al_cdr(Ws), Target, al_cons(al_car(Ws), Acc))
        end
    end.

%% True when pid is a member of the worker list.
% local
% -spec tp_member(list(pid()), pid()) -> boolean().
tp_member(Ws, Target) ->
    case (Ws =:= nil orelse Ws =:= []) of
        true -> nil;
        false -> case (al_car(Ws) =:= Target) of
            true -> true;
            false -> tp_member(al_cdr(Ws), Target)
        end
    end.

%% Spawn one worker linked to the (exit-trapping) pool, so worker death reaches the pool as an
%% exit message and pool death takes its workers down; links leave no residue on the pool.
% local
% !caps: (!actors !e)
% -spec tp_spawn_worker(pid(), fun((A) -> R)) -> pid().
tp_spawn_worker(Pool, WorkerFn) ->
    W = spawn(fun() -> al_apply(fun() -> tp_worker_loop(Pool, WorkerFn) end, nil) end),
    acr_supervisor:link(W),
    W.

%% Spawn n linked worker actors, collecting their typed pids.
% local
% !caps: (!actors !e)
% -spec tp_spawn_workers(pid(), fun((A) -> R), integer(), list(pid())) -> list(pid()).
tp_spawn_workers(Pool, WorkerFn, N, Acc) ->
    case (N =< 0) of
        true -> Acc;
        false -> tp_spawn_workers(Pool, WorkerFn, al_wrap((N - 1)), al_cons(tp_spawn_worker(Pool, WorkerFn), Acc))
    end.

%% Keep only non-expired pending tasks in FIFO order, counting how many survive.
% local
% -spec tp_filter_live(list(tppending(A, R)), integer(), list(tppending(A, R)), integer()) -> {list(tppending(A, R)), integer()}.
tp_filter_live(Xs, Now, Acc, N) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons(lists:reverse(Acc), N);
        false ->
            Task = al_car(Xs),
            Dl = tppending_deadline(Task),
            case ((Dl > 0) andalso (Now > Dl)) of
                true -> tp_filter_live(al_cdr(Xs), Now, Acc, N);
                false -> tp_filter_live(al_cdr(Xs), Now, al_cons(Task, Acc), al_wrap((N + 1)))
            end
    end.

%% Purge expired entries from both pending lists before enforcing max-pend so dead tasks cannot cause TpFull.
% local
% -spec tp_purge_expired(tpstate(A, R), integer()) -> tpstate(A, R).
tp_purge_expired(St, Now) ->
    All = (tpstate_front(St) ++ lists:reverse(tpstate_back(St))),
    Kept = tp_filter_live(All, Now, nil, 0),
    upd_tpstate(St, [a__front(al_car(Kept)), a__back(nil), a__npend(al_cdr(Kept))]).

%% Pop the next pending task whose caller has not given up, dropping expired ones; returns
%% (pair task-or-nil state).
% local
% !caps: !io
% -spec tp_pop_live(tpstate(A, R)) -> {tppending(A, R) | nil, tpstate(A, R)}.
tp_pop_live(St) ->
    Front = tpstate_front(St),
    Back = tpstate_back(St),
    case ((Front =:= nil orelse Front =:= []) andalso (Back =:= nil orelse Back =:= [])) of
        true -> al_cons(nil, St);
        false -> case (Front =:= nil orelse Front =:= []) of
            true -> tp_pop_live(upd_tpstate(St, [a__front(lists:reverse(Back)), a__back(nil)]));
            false -> Task = al_car(Front),
            Dl = tppending_deadline(Task),
            St1 = upd_tpstate(St, [a__front(al_cdr(Front)), a__npend(al_wrap((tpstate_npend(St) - 1)))]),
            case ((Dl > 0) andalso (sys_time_ns() > Dl)) of
                true -> tp_pop_live(St1);
                false -> al_cons(Task, St1)
            end
        end
    end.

%% Give worker w the next live pending task, or return it to the idle list when the queue is empty.
% local
% !caps: (!io !actors)
% -spec tp_assign(tpstate(A, R), pid()) -> tpstate(A, R).
tp_assign(St, W) ->
    Popped = tp_pop_live(St),
    Task = al_car(Popped),
    St1 = al_cdr(Popped),
    case (Task =:= nil orelse Task =:= []) of
        true -> upd_tpstate(St1, [a__idle(al_cons(W, tpstate_idle(St1)))]);
        false ->
            (W ! {tpruntask, tppending_ref(Task), tppending_caller(Task), tppending_arg(Task)}),
            upd_tpstate(
                St1,
                [a__busy(al_put(tpstate_busy(St1), W, make_tpinflight(tppending_ref(Task), tppending_caller(Task))))]
            )
    end.

%% Reply TpError to every queued caller.
% local
% !caps: !actors
% -spec tp_fail_pending(list(tppending(A, R))) -> boolean().
tp_fail_pending(Ps) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false ->
            (tppending_caller(al_car(Ps)) ! {tperror, tppending_ref(al_car(Ps))}),
            tp_fail_pending(al_cdr(Ps))
    end.

%% Reply TpError to every caller with a task in flight.
% local
% !caps: !actors
% -spec tp_fail_busy(list(pid()), #{pid() => tpinflight(R)}) -> boolean().
tp_fail_busy(Ks, Busy) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> true;
        false ->
            Inf = maps:get(al_car(Ks), Busy, nil),
            (tpinflight_caller(Inf) ! {tperror, tpinflight_ref(Inf)}),
            tp_fail_busy(al_cdr(Ks), Busy)
    end.

%% Pool dispatcher recv-match TCO loop: bounded admission, validated completions, and replacement
%% of any dead worker (busy or idle) so capacity is never lost.
% local
% !caps: (!io !actors !e)
% -spec tp_pool_loop(pid(), fun((A) -> R), tpstate(A, R)) -> atom().
tp_pool_loop(PoolSelf, WorkerFn, St) ->
    Idle = tpstate_idle(St),
    Busy = tpstate_busy(St),
    receive
        {tpsubmit, Ref, Caller, Arg, Dl} -> Now = sys_time_ns(),
        case ((Dl > 0) andalso (Now > Dl)) of
            true -> tp_pool_loop(PoolSelf, WorkerFn, St);
            false -> case (not (Idle =:= nil orelse Idle =:= [])) of
                true -> W = al_car(Idle),
                (W ! {tpruntask, Ref, Caller, Arg}),
                tp_pool_loop(
                    PoolSelf,
                    WorkerFn,
                    upd_tpstate(St, [a__idle(al_cdr(Idle)), a__busy(al_put(Busy, W, make_tpinflight(Ref, Caller)))])
                );
                false -> St1 = case (tpstate_npend(St) >= tpstate_max_pend(St)) of
                    true -> tp_purge_expired(St, Now);
                    false -> St
                end,
                case (tpstate_npend(St1) >= tpstate_max_pend(St1)) of
                    true ->
                        (Caller ! {tpfull, Ref}),
                        tp_pool_loop(PoolSelf, WorkerFn, St1);
                    false ->
                        tp_pool_loop(
                            PoolSelf,
                            WorkerFn,
                            upd_tpstate(
                                St1,
                                [a__back(al_cons(make_tppending(Ref, Caller, Arg, Dl), tpstate_back(St1))), a__npend(al_wrap((tpstate_npend(St1) + 1)))]
                            )
                        )
                end
            end
        end;
        {tpdone, Ref_1, Caller_1, Result, WorkerPid} -> case (maps:is_key(WorkerPid, Busy) andalso
            (tpinflight_ref(maps:get(WorkerPid, Busy, nil)) =:= Ref_1) andalso
            (tpinflight_caller(maps:get(WorkerPid, Busy, nil)) =:= Caller_1)) of
            true ->
                (Caller_1 ! {tpresult, Ref_1, Result}),
                tp_pool_loop(
                    PoolSelf,
                    WorkerFn,
                    tp_assign(upd_tpstate(St, [a__busy(maps:remove(WorkerPid, Busy))]), WorkerPid)
                );
            false -> tp_pool_loop(PoolSelf, WorkerFn, St)
        end;
        [exit, DeadW, _] -> case (is_pid(DeadW) andalso al_truthy(tp_member(tpstate_all(St), DeadW))) of
            true ->
                Busy1 = case maps:is_key(DeadW, Busy) of
                    true ->
                        Inf = maps:get(DeadW, Busy, nil),
                        (tpinflight_caller(Inf) ! {tperror, tpinflight_ref(Inf)}),
                        maps:remove(DeadW, Busy);
                    false -> Busy
                end,
                Idle1 = tp_remove_worker(Idle, DeadW, nil),
                All1 = tp_remove_worker(tpstate_all(St), DeadW, nil),
                NewW = tp_spawn_worker(PoolSelf, WorkerFn),
                tp_pool_loop(
                    PoolSelf,
                    WorkerFn,
                    tp_assign(upd_tpstate(St, [a__idle(Idle1), a__all(al_cons(NewW, All1)), a__busy(Busy1)]), NewW)
                );
            false -> tp_pool_loop(PoolSelf, WorkerFn, St)
        end;
        {tppoolstop} -> tp_fail_busy(maps:keys(Busy), Busy),
        tp_fail_pending(tpstate_front(St)),
        tp_fail_pending(lists:reverse(tpstate_back(St))),
        tp_stop_workers(tpstate_all(St)),
        stopped;
        _ -> tp_pool_loop(PoolSelf, WorkerFn, St)
    end.

%% Start a task pool with at least 1 worker and at most max-pending queued tasks (>= 1);
%% submissions beyond the bound are rejected immediately instead of growing the queue.
% !caps: (!io !actors !e)
% -spec task_pool_start_opts(integer(), integer(), fun((A) -> R)) -> pid().
task_pool_start_opts(Workers, MaxPending, WorkerFn) ->
    N = case (Workers < 1) of
        true -> 1;
        false -> Workers
    end,
    Cap = case (MaxPending < 1) of
        true -> 1;
        false -> MaxPending
    end,
    spawn(fun() -> al_apply(fun() -> acr_supervisor:trap_exit(true),
    Me = self(),
    Ws = tp_spawn_workers(Me, WorkerFn, N, nil),
    tp_pool_loop(Me, WorkerFn, make_tpstate(Ws, Ws, #{}, nil, nil, 0, Cap)) end, nil) end).

%% Start a task pool with at least 1 worker green actor and the default 1024-task queue bound.
% !caps: (!io !actors !e)
% -spec task_pool_start(integer(), fun((A) -> R)) -> pid().
task_pool_start(Workers, WorkerFn) ->
    task_pool_start_opts(Workers, 1024, WorkerFn).

%% Discard task-pool replies left over from earlier timed-out submissions (submits are synchronous).
% local
% !caps: !actors
% -spec tp_flush_stale() -> boolean().
tp_flush_stale() ->
    receive
        {tpresult, _, _} -> tp_flush_stale();
        {tperror, _} -> tp_flush_stale();
        {tpfull, _} -> tp_flush_stale()
    after 0 ->
        true
    end.

%% Wait in a task-pool submit proxy for the pool reply, pool exit (link/monitor), or timeout.
% local
% !caps: (!io !actors)
% -spec tp_proxy_wait(pid(), integer(), integer(), integer()) -> taskpoolreply(R).
tp_proxy_wait(Pool, Ref, Mref, TimeoutMs) ->
    recv_match_opt(
        TimeoutMs,
        TimeoutMs,
        {tperror, Ref},
        [({tpresult, r2, result})(':when', (r2 =:= Ref), {tpresult, Ref, result}), ({tperror, r2})(':when', (r2 =:= Ref), {tperror, Ref}), ({tpfull, r2})(':when', (r2 =:= Ref), {tpfull, Ref}), ([exit, p, '_'])(':when', (p =:= Pool), {tperror, Ref}), ([':down', mr, '_', '_'])(':when', ((Mref > 0) andalso (mr =:= Mref)), {tperror, Ref})]
    ).

%% One-shot submit proxy: sends TpSubmit before linking pool (so a send failure cannot propagate an
%% abnormal exit into pool), then watches pool via a removable link or remote monitor.
% local
% !caps: (!io !actors)
% -spec tp_submit_proxy(pid(), A, integer(), integer(), pid(), integer()) -> atom().
tp_submit_proxy(Pool, Arg, Ref, Dl, Caller, TimeoutMs) ->
    acr_supervisor:trap_exit(true),
    Me = self(),
    case (not al_truthy(a___acr_rt_pid_alive(Pool))) of
        true ->
            (Caller ! {tperror, Ref}),
            noproc;
        false ->
            (Pool ! {tpsubmit, Ref, Me, Arg, Dl}),
            acr_supervisor:link(Pool),
            Early = receive
                {tpresult, R2, Result} when (R2 =:= Ref) -> {tpresult, Ref, Result};
                {tperror, R2_1} when (R2_1 =:= Ref) -> {tperror, Ref};
                {tpfull, R2_2} when (R2_2 =:= Ref) -> {tpfull, Ref}
            after 0 ->
                nil
            end,
            case (not (Early =:= nil orelse Early =:= [])) of
                true ->
                    acr_supervisor:unlink(Pool),
                    (Caller ! Early),
                    done;
                false ->
                    Mref = receive
                        [exit, P, Why] when ((P =:= Pool) andalso (Why =:= noproc)) -> M = erlang:monitor(process, Pool),
                        case is_number(M) of
                            true -> al_wrap((M + 0));
                            false -> -1
                        end
                    after 0 ->
                        0
                    end,
                    case (Mref < 0) of
                        true ->
                            Late = receive
                                {tpresult, R2_3, Result_1} when (R2_3 =:= Ref) -> {tpresult, Ref, Result_1};
                                {tperror, R2_4} when (R2_4 =:= Ref) -> {tperror, Ref};
                                {tpfull, R2_5} when (R2_5 =:= Ref) -> {tpfull, Ref}
                            after 0 ->
                                {tperror, Ref}
                            end,
                            (Caller ! Late),
                            noproc;
                        false ->
                            Rep = tp_proxy_wait(Pool, Ref, Mref, TimeoutMs),
                            case (Mref > 0) of
                                true -> otp_demonitor(Mref);
                                false -> acr_supervisor:unlink(Pool)
                            end,
                            (Caller ! Rep),
                            done
                    end
            end
    end.

%% Submit a serializable argument and block until result, worker/pool crash, full queue, or timeout
%% (nil for all failures); a task still queued at its deadline is dropped unexecuted.
% !caps: (!io !actors)
% -spec task_pool_submit(pid(), A, integer()) -> R | nil.
task_pool_submit(Pool, Arg, TimeoutMs) ->
    case (not al_truthy(a___acr_rt_pid_alive(Pool))) of
        true -> nil;
        false ->
            tp_flush_stale(),
            Me = self(),
            Ref = otp_fresh_ref(),
            Tms = case (TimeoutMs < 0) of
                true -> -1;
                false -> otp_clamp_ms(TimeoutMs)
            end,
            Dl = case (Tms < 0) of
                true -> 0;
                false -> al_wrap((sys_time_ns() + al_wrap((Tms * 1000000))))
            end,
            Proxy = spawn(fun() -> al_apply(fun() -> tp_submit_proxy(Pool, Arg, Ref, Dl, Me, Tms) end, nil) end),
            erlang:monitor(process, Proxy),
            recv_match_opt(
                Tms,
                al_wrap((Tms + 2000)),
                nil,
                [({tpresult, r2, result})(':when', (r2 =:= Ref), otp_await_down(Proxy), result), ({tperror, r2})(':when', (r2 =:= Ref), otp_await_down(Proxy), nil), ({tpfull, r2})(':when', (r2 =:= Ref), otp_await_down(Proxy), nil), ([down, p, '_'])(':when', (p =:= Proxy), nil)]
            )
    end.

%% Stop the task pool: queued and in-flight callers get TpError, then all workers stop.
% !caps: !actors
% -spec task_pool_stop(pid()) -> boolean().
task_pool_stop(Pool) ->
    (Pool ! {tppoolstop}).

%% Remove a subscriber pid from all topics in the topic map.
% local
% -spec ps_evict_from_all(#{atom() => #{P => boolean()}}, list(atom()), P) -> #{atom() => #{P => boolean()}}.
ps_evict_from_all(Topics, Ks, Dead) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Topics;
        false ->
            K = al_car(Ks),
            Subs = maps:get(K, Topics, nil),
            Subs1 = case maps:is_key(Dead, Subs) of
                true -> maps:remove(Dead, Subs);
                false -> Subs
            end,
            Topics1 = case (al_len(Subs1) =:= 0) of
                true -> maps:remove(K, Topics);
                false -> al_put(Topics, K, Subs1)
            end,
            ps_evict_from_all(Topics1, al_cdr(Ks), Dead)
    end.

%% True when pid is still subscribed to any topic.
% local
% -spec ps_subscribed_p(#{atom() => #{P => boolean()}}, list(atom()), P) -> boolean().
ps_subscribed_p(Topics, Ks, Who) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> nil;
        false -> case maps:is_key(Who, maps:get(al_car(Ks), Topics, nil)) of
            true -> true;
            false -> ps_subscribed_p(Topics, al_cdr(Ks), Who)
        end
    end.

%% Deliver one event, dropping it for a subscriber whose mailbox is full: a send that raises
%% (ALIEN_ACR_MAX_MBOX back-pressure) must never crash the broker shared by every subscriber.
% local
% !caps: (!actors !try)
% -spec ps_try_send(pid(), pubsubsubmsg(Q)) -> boolean().
ps_try_send(Sub, Msg) ->
    R = al_try(fun() -> (Sub ! Msg),
    true end),
    ((is_tuple(R) andalso element(1, R) =:= al_vec) andalso (al_at(R, 0) =:= ok)).

%% Send a message to each subscriber pid for a topic (lossy only for overloaded subscribers).
% local
% !caps: (!actors !try)
% -spec ps_fanout(list(pid()), atom(), Q) -> boolean().
ps_fanout(Ks, Topic, Payload) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> true;
        false ->
            ps_try_send(al_car(Ks), {psevent, Topic, Payload}),
            ps_fanout(al_cdr(Ks), Topic, Payload)
    end.

%% Cancel and forget the remote monitor of a subscriber that left its last topic. A local monitor (ref 0)
%% cannot be cancelled, so its entry stays until the subscriber's 'down and a re-subscribe reuses it
%% instead of stacking one more uncancellable monitor per subscribe/unsubscribe cycle.
% local
% !caps: !actors
% -spec ps_prune(#{atom() => #{pid() => boolean()}}, #{pid() => integer()}, pid()) -> #{pid() => integer()}.
ps_prune(Topics, Monitored, Who) ->
    case (maps:is_key(Who, Monitored) andalso
        (maps:get(Who, Monitored, nil) > 0) andalso
        (not al_truthy(ps_subscribed_p(Topics, maps:keys(Topics), Who)))) of
        true ->
            otp_demonitor(maps:get(Who, Monitored, nil)),
            maps:remove(Who, Monitored);
        false -> Monitored
    end.

%% Give a stopping caller time to drain its mailbox before dropping an undeliverable acknowledgment.
% local
% !caps: (!actors !try)
% -spec ps_ack_stop(pid(), pubsubreply(), integer()) -> boolean().
ps_ack_stop(To, Reply, Retries) ->
    R = al_try(fun() -> (To ! Reply) end),
    case (al_at(R, 0) =:= ok) of
        true -> true;
        false -> case (Retries =< 0) of
            true -> nil;
            false -> receive
            after 10 ->
                ps_ack_stop(To, Reply, al_wrap((Retries - 1)))
            end
        end
    end.

%% Pub-sub monitor bookkeeping without spawning an actor: a local subscriber (monitor ref 0) stays in the
%% monitored set after leaving its last topic, since its runtime monitor cannot be cancelled and a new one
%% per re-subscribe would leak, and a subscriber still in another topic keeps its local or remote entry.
% !caps: !actors
% -spec acr_otp_self_check() -> boolean().
acr_otp_self_check() ->
    Who = self(),
    Topics = al_put(#{}, other, al_put(#{}, Who, true)),
    Local = al_put(#{}, Who, 0),
    Remote = al_put(#{}, Who, 7),
    (maps:is_key(Who, ps_prune(#{}, Local, Who)) andalso
        maps:is_key(Who, ps_prune(Topics, Local, Who)) andalso
        maps:is_key(Who, ps_prune(Topics, Remote, Who))).

%% Pub-sub actor main recv-match TCO loop managing topics, subscribers, and monitors; monitored maps each
%% watched subscriber to its remote monitor ref (pruned on its last unsubscribe) or 0 for a local monitor
%% (kept until its 'down, since the runtime cannot cancel it).
%%   Runtime monitor delivery is best effort when the broker mailbox fills;
%%   an explicit unsubscribe does not depend on a monitor notice.
% local
% !caps: (!actors !try)
% -spec ps_loop(#{atom() => #{pid() => boolean()}}, #{pid() => integer()}) -> atom().
ps_loop(Topics, Monitored) ->
    receive
        {pssubscribe, Topic, Subscriber} -> Subs = case maps:is_key(Topic, Topics) of
            true -> maps:get(Topic, Topics, nil);
            false -> #{}
        end,
        Subs1 = al_put(Subs, Subscriber, true),
        Topics1 = al_put(Topics, Topic, Subs1),
        Monitored1 = case maps:is_key(Subscriber, Monitored) of
            true -> Monitored;
            false ->
                Mr = erlang:monitor(process, Subscriber),
                al_put(Monitored, Subscriber, case is_number(Mr) of
    true -> al_wrap((Mr + 0));
    false -> 0
end)
        end,
        ps_loop(Topics1, Monitored1);
        {psunsubscribe, Topic_1, Subscriber_1} -> case maps:is_key(Topic_1, Topics) of
            true ->
                Subs_1 = maps:get(Topic_1, Topics, nil),
                Subs1_1 = case maps:is_key(Subscriber_1, Subs_1) of
                    true -> maps:remove(Subscriber_1, Subs_1);
                    false -> Subs_1
                end,
                Topics1_1 = case (al_len(Subs1_1) =:= 0) of
                    true -> maps:remove(Topic_1, Topics);
                    false -> al_put(Topics, Topic_1, Subs1_1)
                end,
                ps_loop(Topics1_1, ps_prune(Topics1_1, Monitored, Subscriber_1));
            false -> ps_loop(Topics, Monitored)
        end;
        {pspublish, Topic_2, Payload} -> case maps:is_key(Topic_2, Topics) of
            true ->
                Subs_2 = maps:get(Topic_2, Topics, nil),
                ps_fanout(maps:keys(Subs_2), Topic_2, Payload),
                ps_loop(Topics, Monitored);
            false -> ps_loop(Topics, Monitored)
        end;
        [down, DeadPid, _] -> case (is_pid(DeadPid) andalso maps:is_key(DeadPid, Monitored)) of
            true -> ps_loop(ps_evict_from_all(Topics, maps:keys(Topics), DeadPid), maps:remove(DeadPid, Monitored));
            false -> ps_loop(Topics, Monitored)
        end;
        [':down', Mr_1, DeadPid_1, _] -> case (is_pid(DeadPid_1) andalso
            maps:is_key(DeadPid_1, Monitored) andalso
            (maps:get(DeadPid_1, Monitored, nil) =:= Mr_1)) of
            true -> ps_loop(ps_evict_from_all(Topics, maps:keys(Topics), DeadPid_1), maps:remove(DeadPid_1, Monitored));
            false -> ps_loop(Topics, Monitored)
        end;
        {psstop, Ref, From} -> ps_ack_stop(From, {pubsubstopped, Ref}, 50),
        stopped;
        _ -> ps_loop(Topics, Monitored)
    end.

%% Start a pub-sub actor managing topic subscriptions with automatic dead-subscriber eviction; it needs
%% !try because fanout drops (rather than crashes on) events for subscribers whose mailbox is full.
% !caps: (!actors !try)
% -spec pubsub_start() -> pid().
pubsub_start() ->
    spawn(fun() -> al_apply(fun() -> ps_loop(#{}, #{}) end, nil) end).

%% Subscribe a pid to a topic on the pub-sub actor.
% !caps: !actors
% -spec pubsub_subscribe(pid(), atom(), pid()) -> boolean().
pubsub_subscribe(Ps, Topic, Subscriber) ->
    (Ps ! {pssubscribe, Topic, Subscriber}).

%% Unsubscribe a pid from a topic on the pub-sub actor.
% !caps: !actors
% -spec pubsub_unsubscribe(pid(), atom(), pid()) -> boolean().
pubsub_unsubscribe(Ps, Topic, Subscriber) ->
    (Ps ! {psunsubscribe, Topic, Subscriber}).

%% Publish a message to all subscribers of a topic.
% !caps: !actors
% -spec pubsub_publish(pid(), atom(), Q) -> boolean().
pubsub_publish(Ps, Topic, Msg) ->
    (Ps ! {pspublish, Topic, Msg}).

%% Discard pub-sub stop replies left over from earlier timed-out calls.
% local
% !caps: !actors
% -spec ps_flush_stale() -> boolean().
ps_flush_stale() ->
    receive
        {pubsubstopped, _} -> ps_flush_stale()
    after 0 ->
        true
    end.

%% Request broker shutdown and wait for its acknowledgment, preserving unrelated caller messages.
% !caps: (!io !actors)
% -spec pubsub_stop(pid()) -> boolean().
pubsub_stop(Ps) ->
    case (not al_truthy(a___acr_rt_pid_alive(Ps))) of
        true -> nil;
        false ->
            ps_flush_stale(),
            Me = self(),
            Ref = otp_fresh_ref(),
            (Ps ! {psstop, Ref, Me}),
            receive
                {pubsubstopped, R2} when (R2 =:= Ref) -> true
            after 5000 ->
                nil
            end
    end.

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

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

