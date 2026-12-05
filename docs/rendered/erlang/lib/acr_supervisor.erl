% [Alien pure view (erlang) | 36 fns, 1 structs | 26 effectful]
% effects: spawn=2
-module(acr_supervisor).
-export([link_2/1, unlink_2/1, trap_exit/1, exit_actor/2, acr_child_spec/2, start_supervisor_typed_opts/4, start_supervisor_typed/3, start_supervisor_opts/4, start_supervisor/3]).
-export_type([suppid/0, childid/0, childsummaryitem/0, supnotice/0, supctl/0]).

%% Statically typed supervised child: an id plus the nullary entry thunk the supervisor starts and
%% restarts. The !e parameter publishes that thunk's capabilities, so starting it needs no dynamic call.
-record(childspec, {id, start}).

%% Supervised child handle: the supervisor itself only ever sends the 'start gate symbol to a child
%% (links, monitors, and exit signals carry no mailbox message), so children are (pid sym) handles.
-type suppid() :: pid().

%% Child id as carried in specs, notices, and summaries: the symbol of the documented
%% (list id fn args) child-spec convention (ids of other types still flow through the gradual lookup).
-type childid() :: atom().

%% Running supervised child record carrying live pid, child id, and the spec that (re)starts it.
%% -type childentry(I, R) :: {suppid(), childid(), childspec(I, R)}.

%% Child summary pair (list id pid) sent in sup-ready, children, and children-restarted notices.
-type childsummaryitem() :: {childid(), list(suppid())}.

%% Split result around a crashed child: #(prefix-entries crashed-entry suffix-entries).
%% -type childsplit(I, R) :: {list(childentry(I, R)), childentry(I, R), list(childentry(I, R))}.

%% Parent notice protocol: the (list tag ...) notices a supervisor sends to the actor that started it
%% (sup-ready, children, child-done, child-restarted, children-restarted, sup-max-restarts, sup-stopped),
%% whose elements are tags and ids, pids, restart counts, and child summaries.
-type supnotice() :: list(atom() | integer() | suppid() | list(childsummaryitem())).

%% Supervisor control protocol: bare 'stop or list-shaped requests ((list 'stop reply-to),
%% (list 'which-children reply-to)) carrying a (pid SupNotice) reply handle.
-type supctl() :: atom() | list(atom() | pid()).

%% Child spec built from a legacy untyped (list id fn args) entry: its callable publishes no effects,
%% so only this adapter is instantiated at !dyn and pays for dynamic application.
%% -type legacyspec(I, R) :: childspec(I, R).

% module acr_supervisor

make_childspec(Id, Start) -> #childspec{id = Id, start = Start}.
childspec_p(X) -> is_record(X, childspec).
childspec_id(#childspec{id = Val}) -> Val.
childspec_with_id(Rec, Val) -> Rec#childspec{id = Val}.
childspec_start(#childspec{start = Val}) -> Val.
childspec_with_start(Rec, Val) -> Rec#childspec{start = Val}.

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_link) p).
%% Calls (self) so stock -O2 leaf inlining never eliminates the direct call site.
% local
% !caps: !actors
% -spec a___acr_rt_link(pid()) -> boolean().
a___acr_rt_link(P) ->
    _S = self(),
    (P =:= _S).

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_unlink) p).
% local
% !caps: !actors
% -spec a___acr_rt_unlink(pid()) -> boolean().
a___acr_rt_unlink(P) ->
    _S = self(),
    (P =:= _S).

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_trap_exit) flag).
% local
% !caps: !actors
% -spec a___acr_rt_trap_exit(boolean()) -> boolean().
a___acr_rt_trap_exit(Flag) ->
    _S = self(),
    case al_truthy(Flag) of
        true -> true;
        false -> nil
    end.

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_exit_signal) p reason).
% local
% !caps: !actors
% -spec a___acr_rt_exit_signal(pid(), A) -> boolean().
a___acr_rt_exit_signal(P, Reason) ->
    _S = self(),
    case (P =:= _S) of
        true -> (not (Reason =:= nil orelse Reason =:= []));
        false -> true
    end.

%% Establish a bidirectional supervision link between the current actor and target pid p,
%% whose message protocol m stays opaque to the link.
% !caps: !actors
% -spec link_2(pid()) -> boolean().
link_2(P) ->
    a___acr_rt_link(P).

%% Remove a bidirectional supervision link between the current actor and target pid p.
% !caps: !actors
% -spec unlink_2(pid()) -> boolean().
unlink_2(P) ->
    a___acr_rt_unlink(P).

%% Enable or disable exit trapping on the current actor, returning the previous boolean state.
% !caps: !actors
% -spec trap_exit(boolean()) -> boolean().
trap_exit(Flag) ->
    a___acr_rt_trap_exit(Flag).

%% Send a supervision exit signal with reason to target pid p (an exit signal is not a mailbox
%% message, so p's own protocol m is unconstrained).
% !caps: !actors
% -spec exit_actor(pid(), A) -> boolean().
exit_actor(P, Reason) ->
    a___acr_rt_exit_signal(P, Reason).

%% Gate the child until its link is installed, even if its body exits immediately.
%% The spec's !e instantiation keeps the entry call statically checked instead of dynamic.
% local
% !caps: (!actors !e)
% -spec sup_spawn_child(childspec(I, R)) -> suppid().
sup_spawn_child(Spec) ->
    P = spawn(fun() -> al_apply(fun() -> receive AlMsg_1 -> AlMsg_1 end,
    (childspec_start(Spec))() end, nil) end),
    link_2(P),
    (P ! start),
    P.

%% Check that apply can consume the argument list before starting any actors.
% local
% -spec sup_proper_list_p(A) -> boolean().
sup_proper_list_p(Xs0) ->
    Xs = case (0 =:= 1) of
        true -> xs;
        false -> Xs0
    end,
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> sup_proper_list_p(al_cdr(Xs));
            false -> nil
        end
    end.

%% A child spec is exactly three fields, with a callable and proper argument list.
% local
% -spec sup_child_spec_p(A) -> boolean().
sup_child_spec_p(Spec0) ->
    Spec = case (0 =:= 1) of
        true -> spec;
        false -> Spec0
    end,
    case Spec of
        [_, Fn, Args] -> case al_truthy(functionp(Fn)) of true -> sup_proper_list_p(Args); false -> nil end;
        _ -> nil
    end.

%% Reject a malformed child spec before starting the supervisor or any of its children.
% local
% -spec sup_check_child_specs(list(E)) -> boolean().
sup_check_child_specs(Specs) ->
    case (Specs =:= nil orelse Specs =:= []) of
        true -> true;
        false -> case al_truthy(sup_child_spec_p(al_car(Specs))) of
            true -> sup_check_child_specs(al_cdr(Specs));
            false -> error("supervisor: child spec must be (list id fn args)")
        end
    end.

%% Spawn and link every validated child spec, preserving declaration order.
% local
% !caps: (!actors !e)
% -spec sup_spawn_all(list(childspec(I, R)), list(childentry(I, R))) -> list(childentry(I, R)).
sup_spawn_all(Specs, Acc) ->
    case (Specs =:= nil orelse Specs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Sp = al_car(Specs),
            Cpid = sup_spawn_child(Sp),
            sup_spawn_all(al_cdr(Specs), al_cons(al_vec([Cpid, al_nth(0, [childspec_id(Sp), id]), Sp]), Acc))
    end.

%% Respawn and link every child from existing ChildEntry tuples, preserving spec order.
% local
% !caps: (!actors !e)
% -spec sup_respawn_all(list(childentry(I, R)), list(childentry(I, R))) -> list(childentry(I, R)).
sup_respawn_all(Entries, Acc) ->
    case (Entries =:= nil orelse Entries =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ent = al_car(Entries),
            Sp = al_at(Ent, 2),
            Cpid = sup_spawn_child(Sp),
            sup_respawn_all(al_cdr(Entries), al_cons(al_vec([Cpid, al_at(Ent, 1), Sp]), Acc))
    end.

%% Collect (list id pid) pairs for all currently supervised children.
% local
% !caps: !e
% -spec sup_child_summary(list(childentry(I, R)), list(childsummaryitem())) -> list(childsummaryitem()).
sup_child_summary(Children, Acc) ->
    case (Children =:= nil orelse Children =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ent = al_car(Children),
            sup_child_summary(al_cdr(Children), al_cons([al_at(Ent, 1) | [al_at(Ent, 0)]], Acc))
    end.

%% Look up a child entry by pid, or return nil.
% local
% !caps: !e
% -spec sup_find_child(list(childentry(I, R)), suppid()) -> childentry(I, R) | nil.
sup_find_child(Children, TargetPid) ->
    case (Children =:= nil orelse Children =:= []) of
        true -> nil;
        false -> case (al_at(al_car(Children), 0) =:= TargetPid) of
            true -> al_car(Children);
            false -> sup_find_child(al_cdr(Children), TargetPid)
        end
    end.

%% Remove the child entry matching dead-pid from children.
% local
% !caps: !e
% -spec sup_remove_child(list(childentry(I, R)), suppid(), list(childentry(I, R))) -> list(childentry(I, R)).
sup_remove_child(Children, DeadPid, Acc) ->
    case (Children =:= nil orelse Children =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ent = al_car(Children),
            case (al_at(Ent, 0) =:= DeadPid) of
                true -> sup_remove_child(al_cdr(Children), DeadPid, Acc);
                false -> sup_remove_child(al_cdr(Children), DeadPid, al_cons(Ent, Acc))
            end
    end.

%% Replace the pid of the child entry matching dead-pid with new-pid.
% local
% !caps: !e
% -spec sup_replace_child(list(childentry(I, R)), suppid(), suppid(), list(childentry(I, R))) -> list(childentry(I, R)).
sup_replace_child(Children, DeadPid, NewPid, Acc) ->
    case (Children =:= nil orelse Children =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ent = al_car(Children),
            case (al_at(Ent, 0) =:= DeadPid) of
                true ->
                    sup_replace_child(
                        al_cdr(Children),
                        DeadPid,
                        NewPid,
                        al_cons(al_vec([NewPid, al_at(Ent, 1), al_at(Ent, 2)]), Acc)
                    );
                false -> sup_replace_child(al_cdr(Children), DeadPid, NewPid, al_cons(Ent, Acc))
            end
    end.

%% Monitor, unlink, and send untrappable 'kill to every child in children order before awaiting exits.
% local
% !caps: !actors
% -spec sup_send_kills(list(childentry(I, R))) -> boolean().
sup_send_kills(Children) ->
    case (Children =:= nil orelse Children =:= []) of
        true -> true;
        false ->
            Cpid = al_at(al_car(Children), 0),
            erlang:monitor(process, Cpid),
            unlink_2(Cpid),
            exit_actor(Cpid, kill),
            sup_send_kills(al_cdr(Children))
    end.

%% Block until a 'down notice arrives for cpid, re-sending 'kill every 5s until it terminates.
% local
% !caps: !actors
% -spec sup_await_down(suppid()) -> boolean().
sup_await_down(Cpid) ->
    Done = receive
        [down, P, _] when (P =:= Cpid) -> true
    after 5000 ->
        nil
    end,
    case al_truthy(Done) of
        true -> true;
        false ->
            exit_actor(Cpid, kill),
            sup_await_down(Cpid)
    end.

%% Wait for every child in children to deliver its 'down notice.
% local
% !caps: !actors
% -spec sup_await_all(list(childentry(I, R))) -> boolean().
sup_await_all(Children) ->
    case (Children =:= nil orelse Children =:= []) of
        true -> true;
        false ->
            sup_await_down(al_at(al_car(Children), 0)),
            sup_await_all(al_cdr(Children))
    end.

%% Monitor, unlink, and send untrappable 'kill to all children first, then await every 'down
%% notice so old children are dead before replacements spawn or stop confirmation is sent.
% local
% !caps: !actors
% -spec sup_kill_all(list(childentry(I, R))) -> boolean().
sup_kill_all(Children) ->
    sup_send_kills(Children),
    sup_await_all(Children).

%% Split children around target-pid into #(prefix entry suffix) preserving spec order, or nil if absent.
% local
% !caps: !e
% -spec sup_split_at(list(childentry(I, R)), suppid(), list(childentry(I, R))) -> childsplit(I, R) | nil.
sup_split_at(Children, TargetPid, PrefixRev) ->
    case (Children =:= nil orelse Children =:= []) of
        true -> nil;
        false -> case (al_at(al_car(Children), 0) =:= TargetPid) of
            true -> al_vec([lists:reverse(PrefixRev), al_car(Children), al_cdr(Children)]);
            false -> sup_split_at(al_cdr(Children), TargetPid, al_cons(al_car(Children), PrefixRev))
        end
    end.

%% Prune restart timestamps strictly older than cutoff (now - window_ns).
% local
% -spec sup_prune_ts(list(integer()), integer(), list(integer())) -> list(integer()).
sup_prune_ts(TsList, Cutoff, Acc) ->
    case (TsList =:= nil orelse TsList =:= []) of
        true -> lists:reverse(Acc);
        false ->
            T0 = al_car(TsList),
            case (T0 >= Cutoff) of
                true -> sup_prune_ts(al_cdr(TsList), Cutoff, al_cons(T0, Acc));
                false -> sup_prune_ts(al_cdr(TsList), Cutoff, Acc)
            end
    end.

%% Validate supervision restart strategy symbol, aborting on unsupported strategy names.
% local
% -spec sup_check_strategy(atom()) -> atom().
sup_check_strategy(Strategy) ->
    case ((Strategy =:= 'one-for-one') orelse
        (Strategy =:= 'one-for-all') orelse
        (Strategy =:= 'rest-for-one')) of
        true -> Strategy;
        false -> error(("supervisor: unsupported strategy: " ++ al_str(Strategy)))
    end.

%% Main supervisor event loop supporting one-for-one, one-for-all, rest-for-one, and sliding restart intensity.
%% Parent notices are consed so every element checks against the typed SupNotice handle protocol.
% local
% !caps: (!io !actors !e)
% -spec sup_loop(pid(), atom(), list(childentry(I, R)), list(integer()), integer(), integer()) -> atom().
sup_loop(Parent, Strategy, Children, RestartTs, MaxRestarts, MaxSeconds) ->
    Msg = receive AlMsg_1 -> AlMsg_1 end,
    case (Msg =:= stop) of
        true -> sup_kill_all(lists:reverse(Children)),
        (Parent ! ['sup-stopped' | [self()]]),
        stopped;
        false -> case ((is_list(Msg) andalso Msg =/= []) andalso (al_car(Msg) =:= stop) andalso al_pairp(al_cdr(Msg))) of
            true -> sup_kill_all(lists:reverse(Children)),
            begin
                ReplyTo = al_nth(1, Msg),
                case is_pid(ReplyTo) of
                    true -> (ReplyTo ! ['sup-stopped', self()]);
                    false -> (Parent ! ['sup-stopped' | [self()]])
                end
            end,
            stopped;
            false -> case ((is_list(Msg) andalso Msg =/= []) andalso
                (al_car(Msg) =:= 'which-children') andalso
                al_pairp(al_cdr(Msg))) of
                true -> begin
                    ReplyTo_1 = al_nth(1, Msg),
                    case is_pid(ReplyTo_1) of
                        true -> (ReplyTo_1 ! [children, sup_child_summary(Children, nil)]);
                        false -> nil
                    end
                end,
                sup_loop(Parent, Strategy, Children, RestartTs, MaxRestarts, MaxSeconds);
                false -> case ((is_list(Msg) andalso Msg =/= []) andalso
                    (al_car(Msg) =:= exit) andalso
                    al_pairp(al_cdr(Msg)) andalso
                    al_pairp(al_cdr(al_cdr(Msg)))) of
                    true -> DeadPid = al_nth(1, Msg),
                    Reason = al_nth(2, Msg),
                    Entry = case is_pid(DeadPid) of
                        true -> sup_find_child(Children, DeadPid);
                        false -> nil
                    end,
                    case (is_pid(DeadPid) andalso (DeadPid =:= Parent)) of
                        true -> sup_kill_all(lists:reverse(Children)),
                        case (Reason =:= normal) of
                            true -> 'parent-exit';
                            false -> error(("supervisor: parent exited: " ++ al_str(Reason)))
                        end;
                        false -> case ((Entry =:= nil orelse Entry =:= []) orelse (not is_pid(DeadPid))) of
                            true -> sup_loop(Parent, Strategy, Children, RestartTs, MaxRestarts, MaxSeconds);
                            false -> case (Reason =:= normal) of
                                true -> (Parent ! ['child-done' | [al_at(Entry, 1) | [DeadPid]]]),
                                sup_loop(
                                    Parent,
                                    Strategy,
                                    sup_remove_child(Children, DeadPid, nil),
                                    RestartTs,
                                    MaxRestarts,
                                    MaxSeconds
                                );
                                false -> Now = sys_time_ns(),
                                WinSec = case (MaxSeconds < 1) of
                                    true -> 1;
                                    false -> case (MaxSeconds > 1000000000) of
                                        true -> 1000000000;
                                        false -> MaxSeconds
                                    end
                                end,
                                WindowNs = (WinSec * 1000000000),
                                Cutoff = (Now - WindowNs),
                                Recent = al_cons(Now, sup_prune_ts(RestartTs, Cutoff, nil)),
                                RecentCount = al_len(Recent),
                                Cid = al_at(Entry, 1),
                                case (RecentCount > MaxRestarts) of
                                    true -> sup_kill_all(lists:reverse(sup_remove_child(Children, DeadPid, nil))),
                                    (Parent ! ['sup-max-restarts' | [Cid | [DeadPid | [al_wrap((RecentCount - 1))]]]]),
                                    'max-restarts';
                                    false -> case (Strategy =:= 'one-for-all') of
                                        true -> Others = sup_remove_child(Children, DeadPid, nil),
                                        _Kill = sup_kill_all(lists:reverse(Others)),
                                        NextChildren = sup_respawn_all(Children, nil),
                                        (Parent ! ['children-restarted' | [Strategy | [Cid | [DeadPid | [sup_child_summary(NextChildren, nil) | [RecentCount]]]]]]),
                                        sup_loop(Parent, Strategy, NextChildren, Recent, MaxRestarts, MaxSeconds);
                                        false -> case (Strategy =:= 'rest-for-one') of
                                            true -> Sp = sup_split_at(Children, DeadPid, nil),
                                            case (Sp =:= nil orelse Sp =:= []) of
                                                true -> sup_loop(Parent, Strategy, Children, Recent, MaxRestarts, MaxSeconds);
                                                false ->
                                                    Prefix = al_at(Sp, 0),
                                                    Crashed = al_at(Sp, 1),
                                                    Suffix = al_at(Sp, 2),
                                                    _Kill_1 = sup_kill_all(lists:reverse(Suffix)),
                                                    Restarted = sup_respawn_all(al_cons(Crashed, Suffix), nil),
                                                    NextChildren_1 = (Prefix ++ Restarted),
                                                    (Parent ! ['children-restarted' | [Strategy | [Cid | [DeadPid | [sup_child_summary(NextChildren_1, nil) | [RecentCount]]]]]]),
                                                    sup_loop(Parent, Strategy, NextChildren_1, Recent, MaxRestarts, MaxSeconds)
                                            end;
                                            false -> Sp_1 = al_at(Entry, 2),
                                            NewPid = sup_spawn_child(Sp_1),
                                            NextChildren_2 = sup_replace_child(Children, DeadPid, NewPid, nil),
                                            (Parent ! ['child-restarted' | [Cid | [DeadPid | [NewPid | [RecentCount]]]]]),
                                            sup_loop(Parent, Strategy, NextChildren_2, Recent, MaxRestarts, MaxSeconds)
                                        end
                                    end
                                end
                            end
                        end
                    end;
                    false -> sup_loop(Parent, Strategy, Children, RestartTs, MaxRestarts, MaxSeconds)
                end
            end
        end
    end.

%% Supervisor actor entry: enables trap-exit, spawns/links children, notifies parent, and loops.
% local
% !caps: (!io !actors !e)
% -spec sup_entry(pid(), atom(), list(childspec(I, R)), integer(), integer()) -> atom().
sup_entry(Parent, Strategy, ChildSpecs, MaxRestarts, MaxSeconds) ->
    trap_exit(true),
    Children = sup_spawn_all(ChildSpecs, nil),
    (Parent ! ['sup-ready' | [self() | [sup_child_summary(Children, nil)]]]),
    sup_loop(Parent, Strategy, Children, nil, MaxRestarts, MaxSeconds).

%% Spawn the supervisor actor itself, which owns starting and restarting the given specs.
% local
% !caps: (!io !actors !e)
% -spec sup_start(pid(), atom(), list(childspec(I, R)), integer(), integer()) -> pid().
sup_start(Parent, Strategy, ChildSpecs, MaxRestarts, MaxSeconds) ->
    spawn(fun() -> al_apply(fun() -> sup_entry(Parent, Strategy, ChildSpecs, MaxRestarts, MaxSeconds) end, nil) end).

%% Build a typed child spec for start-supervisor-typed from an id and a nullary entry thunk.
%% Taking !e here is what stops a pure caller from smuggling in an effectful child.
% !caps: !e
% -spec acr_child_spec(I, fun(() -> R)) -> childspec(I, R).
acr_child_spec(Id, Start) ->
    make_childspec(Id, Start).

%% Start a supervisor over typed child specs with an explicit sliding intensity window
%% (max-restarts in max-seconds). Every child start is checked through !e, so nothing here is dynamic.
% !caps: (!io !actors !e)
% -spec start_supervisor_typed_opts(atom(), list(childspec(I, R)), integer(), integer()) -> pid().
start_supervisor_typed_opts(Strategy, ChildSpecs, MaxRestarts, MaxSeconds) ->
    sup_start(self(), sup_check_strategy(Strategy), ChildSpecs, MaxRestarts, MaxSeconds).

%% Start a supervisor over typed child specs with the default 60-second restart-intensity window.
% !caps: (!io !actors !e)
% -spec start_supervisor_typed(atom(), list(childspec(I, R)), integer()) -> pid().
start_supervisor_typed(Strategy, ChildSpecs, MaxRestarts) ->
    start_supervisor_typed_opts(Strategy, ChildSpecs, MaxRestarts, 60).

%% Convert one validated legacy child spec into a ChildSpec whose thunk applies fn to args.
% local
% !caps: !dyn
% -spec legacy_child_spec(E) -> legacyspec(I, R).
legacy_child_spec(Spec0) ->
    Spec = al_nth(0, [Spec0, spec]),
    Cfn = al_nth(1, Spec),
    Cargs = al_nth(2, Spec),
    make_childspec(al_nth(0, Spec), fun() -> al_apply(Cfn, Cargs) end).

%% Convert a validated legacy child-spec list into typed specs, preserving declaration order.
% local
% !caps: !dyn
% -spec legacy_child_specs(list(E), list(legacyspec(I, R))) -> list(legacyspec(I, R)).
legacy_child_specs(Specs, Acc) ->
    case (Specs =:= nil orelse Specs =:= []) of
        true -> lists:reverse(Acc);
        false -> legacy_child_specs(al_cdr(Specs), al_cons(legacy_child_spec(al_car(Specs)), Acc))
    end.

%% Validate the complete legacy child list in the caller, then start the supervisor on typed specs.
% local
% !caps: (!io !actors !dyn)
% -spec sup_start_legacy(pid(), atom(), list(E), integer(), integer()) -> pid().
sup_start_legacy(Parent, Strategy, ChildSpecs, MaxRestarts, MaxSeconds) ->
    sup_check_child_specs(ChildSpecs),
    sup_start(Parent, Strategy, legacy_child_specs(ChildSpecs, nil), MaxRestarts, MaxSeconds).

%% Start a supervisor actor with strategy ('one-for-one, 'one-for-all, or 'rest-for-one),
%% child-specs (list of (list id fn args)), and sliding intensity window (max-restarts in max-seconds).
% !caps: (!io !actors !dyn)
% -spec start_supervisor_opts(atom(), list(E), integer(), integer()) -> pid().
start_supervisor_opts(Strategy, ChildSpecs, MaxRestarts, MaxSeconds) ->
    sup_start_legacy(self(), sup_check_strategy(Strategy), ChildSpecs, MaxRestarts, MaxSeconds).

%% Start a supervisor actor with a default 60-second sliding restart-intensity window.
%% Accepts (strategy specs max-restarts) or legacy (parent-pid specs max-restarts) as one-for-one.
% !caps: (!io !actors !dyn)
% -spec start_supervisor(S, list(E), integer()) -> pid().
start_supervisor(StrategyOrParent, ChildSpecs, MaxRestarts) ->
    case is_pid(StrategyOrParent) of
        true -> Parent = al_nth(0, [StrategyOrParent, pid]),
        sup_start_legacy(Parent, 'one-for-one', ChildSpecs, MaxRestarts, 60);
        false -> case is_atom(StrategyOrParent) of
            true -> sup_start_legacy(
                self(),
                sup_check_strategy(al_sym(al_str(StrategyOrParent))),
                ChildSpecs,
                MaxRestarts,
                60
            );
            false -> error(("supervisor: expected strategy symbol or parent pid, got: " ++ al_str(StrategyOrParent)))
        end
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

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

al_sym(S) when is_list(S) -> list_to_atom(S);
al_sym(A) when is_atom(A) -> A.

al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

