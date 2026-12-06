% [Alien pure view (erlang) | 40 fns, 1 structs | 27 effectful]
% effects: spawn=2
-module(acr_supervisor).
-export([link_2/1, unlink_2/1, trap_exit/1, exit_actor/2, acr_child_spec/2, start_supervisor_typed_opts/4, start_supervisor_typed/3, start_supervisor_opts/4, start_supervisor/3]).
-export_type([suppid/0, childid/0, childsummaryitem/0, supnotice/0, supctl/0]).

%% Statically typed supervised child: an id plus the nullary entry thunk the supervisor starts and
%% restarts. The !e parameter publishes that thunk's capabilities, so starting it needs no dynamic call.
-record(childspec, {id, start}).

%% Closed set of restart strategies; sup-check-strategy narrows a caller's sym into it, so the
%% supervisor loop dispatches with an exhaustive case and an unknown strategy never reaches it.
%% -type supstrategy() :: one_for_one | one_for_all | rest_for_one.

%% Validated restart budget: max-restarts in the intensity window is never negative.
% refine n: (>= n 0)
%% -type suprestarts() :: integer().

%% Validated intensity window length in seconds (or nanoseconds once scaled): always at least 1.
% refine n: (>= n 1)
%% -type supwindow() :: integer().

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

%% Split result around a crashed child: #(reversed-prefix-entries crashed-entry suffix-entries).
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

%% Return t iff child id cid already appears in seen (by structural equality).
% local
% -spec sup_id_mem_p(A, list(A)) -> boolean().
sup_id_mem_p(Cid, Seen) ->
    case (Seen =:= nil orelse Seen =:= []) of
        true -> nil;
        false -> case (Cid =:= al_car(Seen)) of
            true -> true;
            false -> sup_id_mem_p(Cid, al_cdr(Seen))
        end
    end.

%% Validate every legacy child spec synchronously before spawning: proper spec list, exact
%% (list id fn args) shape, callable fn, proper args list, and unique child ids across the supervisor.
% local
% -spec sup_validate_specs(list(E), list(E)) -> boolean().
sup_validate_specs(Specs, Seen) ->
    case (Specs =:= nil orelse Specs =:= []) of
        true -> true;
        false -> case (not (is_list(Specs) andalso Specs =/= [])) of
            true -> error("supervisor: child-specs must be a proper list");
            false -> Sp0 = al_car(Specs),
            Sp = case (0 =:= 1) of
                true -> spec;
                false -> Sp0
            end,
            case (not ((is_list(Sp) andalso Sp =/= []) andalso
                al_pairp(al_cdr(Sp)) andalso
                al_pairp(al_cdr(al_cdr(Sp))) andalso
                al_null(al_cdr(al_cdr(al_cdr(Sp)))))) of
                true -> error("supervisor: child spec must be (list id fn args)");
                false -> case (not al_truthy(functionp(al_nth(1, Sp)))) of
                    true -> error(("supervisor: child fn must be callable for id: " ++ al_str(al_nth(0, Sp))));
                    false -> case (not al_truthy(sup_proper_list_p(al_nth(2, Sp)))) of
                        true -> error(("supervisor: child args must be a proper list for id: " ++ al_str(al_nth(0, Sp))));
                        false -> case al_truthy(sup_id_mem_p(al_nth(0, Sp), Seen)) of
                            true -> error(("supervisor: duplicate child id: " ++ al_str(al_nth(0, Sp))));
                            false -> sup_validate_specs(al_cdr(Specs), al_cons(al_nth(0, Sp), Seen))
                        end
                    end
                end
            end
        end
    end.

%% Reject duplicate child ids among typed child specs (by structural equality) before spawning anything.
% local
% !caps: !e
% -spec sup_check_typed_ids(list(childspec(I, R)), list(I)) -> boolean().
sup_check_typed_ids(Specs, Seen) ->
    case (Specs =:= nil orelse Specs =:= []) of
        true -> true;
        false -> case al_truthy(sup_id_mem_p(childspec_id(al_car(Specs)), Seen)) of
            true -> error(("supervisor: duplicate child id: " ++ al_str(childspec_id(al_car(Specs)))));
            false -> sup_check_typed_ids(al_cdr(Specs), al_cons(childspec_id(al_car(Specs)), Seen))
        end
    end.

%% Validate restart-intensity bounds: max-restarts >= 0 and max-seconds >= 1.
% local
% -spec sup_check_intensity(integer(), integer()) -> boolean().
sup_check_intensity(MaxRestarts, MaxSeconds) ->
    case (MaxRestarts < 0) of
        true -> error(("supervisor: max-restarts must be >= 0, got: " ++ al_str(MaxRestarts)));
        false -> case (MaxSeconds < 1) of
            true -> error(("supervisor: max-seconds must be >= 1, got: " ++ al_str(MaxSeconds)));
            false -> true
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

%% Reverse child entry list xs onto acc without allocating an intermediate reversed list.
% local
% !caps: !e
% -spec sup_rev_append(list(childentry(I, R)), list(childentry(I, R))) -> list(childentry(I, R)).
sup_rev_append(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> sup_rev_append(al_cdr(Xs), al_cons(al_car(Xs), Acc))
    end.

%% Block until a 'down notice arrives for cpid, re-sending untrappable 'kill every 250ms,
%% then drain any stale (exit cpid _) signal already queued in the supervisor mailbox.
% local
% !caps: !actors
% -spec sup_await_down(suppid()) -> boolean().
sup_await_down(Cpid) ->
    Done = receive
        [down, P, _] when (P =:= Cpid) -> true
    after 250 ->
        nil
    end,
    case al_truthy(Done) of
        true ->
            receive
                [exit, P_1, _] when (P_1 =:= Cpid) -> true
            after 0 ->
                nil
            end,
            true;
        false ->
            exit_actor(Cpid, kill),
            sup_await_down(Cpid)
    end.

%% Terminate children sequentially in list order (callers pass reversed spec order): monitor, unlink,
%% send untrappable 'kill, and await 'down for each child before stopping the next, so old children are
%% dead before replacements spawn or stop confirmation is sent.
% local
% !caps: !actors
% -spec sup_kill_all(list(childentry(I, R))) -> boolean().
sup_kill_all(Children) ->
    case (Children =:= nil orelse Children =:= []) of
        true -> true;
        false ->
            Cpid = al_at(al_car(Children), 0),
            erlang:monitor(process, Cpid),
            unlink_2(Cpid),
            exit_actor(Cpid, kill),
            sup_await_down(Cpid),
            sup_kill_all(al_cdr(Children))
    end.

%% Split children around target-pid into #(prefix-rev entry suffix) in a single pass, or nil if absent.
% local
% !caps: !e
% -spec sup_split_at(list(childentry(I, R)), suppid(), list(childentry(I, R))) -> childsplit(I, R) | nil.
sup_split_at(Children, TargetPid, PrefixRev) ->
    case (Children =:= nil orelse Children =:= []) of
        true -> nil;
        false -> case (al_at(al_car(Children), 0) =:= TargetPid) of
            true -> al_vec([PrefixRev, al_car(Children), al_cdr(Children)]);
            false -> sup_split_at(al_cdr(Children), TargetPid, al_cons(al_car(Children), PrefixRev))
        end
    end.

%% Prune newest-first restart timestamps strictly older than window-ns relative to now,
%% using overflow-proof age comparison (now - t0 <= window-ns) and stopping at the first expired entry.
% local
% -spec sup_prune_ts(list(integer()), integer(), integer(), list(integer())) -> list(integer()).
sup_prune_ts(TsList, Now, WindowNs, Acc) ->
    case (TsList =:= nil orelse TsList =:= []) of
        true -> lists:reverse(Acc);
        false ->
            T0 = al_car(TsList),
            case (al_wrap((Now - T0)) =< WindowNs) of
                true -> sup_prune_ts(al_cdr(TsList), Now, WindowNs, al_cons(T0, Acc));
                false -> lists:reverse(Acc)
            end
    end.

%% Narrow a caller-supplied strategy symbol into SupStrategy, aborting on unsupported strategy names.
% local
% -spec sup_check_strategy(atom()) -> supstrategy().
sup_check_strategy(Strategy) ->
    case Strategy of
        'one-for-one' -> 'one-for-one';
        'one-for-all' -> 'one-for-all';
        'rest-for-one' -> 'rest-for-one';
        _ -> error(("supervisor: unsupported strategy: " ++ al_str(Strategy)))
    end.

%% Build a typed parent notice as cons cells, preserving the wire order without a runtime builder.
% @macro
sup_send_notice(Parent, Tag, Fields) ->
    Cells = fun(Loop, Xs, Acc) -> case (Xs =:= nil orelse Xs =:= []) of
            true -> Acc;
            false -> Loop(Loop, al_cdr(Xs), [cons, al_car(Xs), Acc])
        end end,
    [send, Parent, [cons, Tag, Cells(Cells, lists:reverse(Fields), nil)]].

%% one-for-one: respawn only the crashed entry in place and report child-restarted to the parent.
% local
% !caps: (!actors !e)
% -spec sup_restart_one(pid(), childentry(I, R), list(childentry(I, R)), list(childentry(I, R)), integer()) -> list(childentry(I, R)).
sup_restart_one(Parent, Entry, PrefixRev, Suffix, RecentCount) ->
    Spec = al_at(Entry, 2),
    NewPid = sup_spawn_child(Spec),
    NextChildren = sup_rev_append(PrefixRev, al_cons(al_vec([NewPid, al_at(Entry, 1), Spec]), Suffix)),
    sup_send_notice(Parent, 'child-restarted', [al_at(Entry, 1), al_at(Entry, 0), NewPid, RecentCount]),
    NextChildren.

%% one-for-all: kill every surviving sibling (newest first), respawn all children in spec order,
%% and report children-restarted with the fresh child summary.
% local
% !caps: (!actors !e)
% -spec sup_restart_all(pid(), list(childentry(I, R)), childentry(I, R), list(childentry(I, R)), list(childentry(I, R)), integer()) -> list(childentry(I, R)).
sup_restart_all(Parent, Children, Entry, PrefixRev, Suffix, RecentCount) ->
    sup_kill_all(sup_rev_append(Suffix, PrefixRev)),
    NextChildren = sup_respawn_all(Children, nil),
    sup_send_notice(
        Parent,
        'children-restarted',
        ['one-for-all', al_at(Entry, 1), al_at(Entry, 0), sup_child_summary(NextChildren, nil), RecentCount]
    ),
    NextChildren.

%% rest-for-one: kill the siblings started after the crashed child (newest first), respawn the crashed
%% child and those siblings in spec order, and report children-restarted with the fresh child summary.
% local
% !caps: (!actors !e)
% -spec sup_restart_rest(pid(), childentry(I, R), list(childentry(I, R)), list(childentry(I, R)), integer()) -> list(childentry(I, R)).
sup_restart_rest(Parent, Entry, PrefixRev, Suffix, RecentCount) ->
    sup_kill_all(lists:reverse(Suffix)),
    NextChildren = sup_rev_append(PrefixRev, sup_respawn_all(al_cons(Entry, Suffix), nil)),
    sup_send_notice(
        Parent,
        'children-restarted',
        ['rest-for-one', al_at(Entry, 1), al_at(Entry, 0), sup_child_summary(NextChildren, nil), RecentCount]
    ),
    NextChildren.

%% Main supervisor event loop supporting one-for-one, one-for-all, rest-for-one, and sliding restart intensity.
%% Parent notices are consed so every element checks against the typed SupNotice handle protocol.
% local
% !caps: (!io !actors !e)
% -spec sup_loop(pid(), supstrategy(), list(childentry(I, R)), list(integer()), suprestarts(), supwindow()) -> atom().
sup_loop(Parent, Strategy, Children, RestartTs, MaxRestarts, WindowNs) ->
    Msg = receive AlMsg_1 -> AlMsg_1 end,
    case (Msg =:= stop) of
        true -> sup_kill_all(lists:reverse(Children)),
        sup_send_notice(Parent, 'sup-stopped', [self()]),
        stopped;
        false -> case (not (is_list(Msg) andalso Msg =/= [])) of
            true -> sup_loop(Parent, Strategy, Children, RestartTs, MaxRestarts, WindowNs);
            false -> Tag = al_car(Msg),
            Rest1 = al_cdr(Msg),
            case ((Tag =:= exit) andalso (is_list(Rest1) andalso Rest1 =/= []) andalso al_pairp(al_cdr(Rest1))) of
                true -> DeadPid = al_car(Rest1),
                Reason = al_car(al_cdr(Rest1)),
                case (not is_pid(DeadPid)) of
                    true -> sup_loop(Parent, Strategy, Children, RestartTs, MaxRestarts, WindowNs);
                    false -> case (DeadPid =:= Parent) of
                        true -> sup_kill_all(lists:reverse(Children)),
                        case (Reason =:= normal) of
                            true -> 'parent-exit';
                            false -> error(("supervisor: parent exited: " ++ al_str(Reason)))
                        end;
                        false -> Sp = sup_split_at(Children, DeadPid, nil),
                        case (Sp =:= nil orelse Sp =:= []) of
                            true -> sup_loop(Parent, Strategy, Children, RestartTs, MaxRestarts, WindowNs);
                            false ->
                                PrefixRev = al_at(Sp, 0),
                                Entry = al_at(Sp, 1),
                                Suffix = al_at(Sp, 2),
                                ChildPid = al_at(Entry, 0),
                                Cid = al_at(Entry, 1),
                                case (Reason =:= normal) of
                                    true ->
                                        sup_send_notice(Parent, 'child-done', [Cid, ChildPid]),
                                        sup_loop(Parent, Strategy, sup_rev_append(PrefixRev, Suffix), RestartTs, MaxRestarts, WindowNs);
                                    false ->
                                        Now = sys_time_ns(),
                                        Recent = al_cons(Now, sup_prune_ts(RestartTs, Now, WindowNs, nil)),
                                        RecentCount = al_len(Recent),
                                        case (RecentCount > MaxRestarts) of
                                            true -> sup_kill_all(sup_rev_append(Suffix, PrefixRev)),
                                            sup_send_notice(Parent, 'sup-max-restarts', [Cid, ChildPid, al_wrap((RecentCount - 1))]),
                                            'max-restarts';
                                            false -> sup_loop(
                                                Parent,
                                                Strategy,
                                                case Strategy of
                                                    'one-for-one' -> sup_restart_one(Parent, Entry, PrefixRev, Suffix, RecentCount);
                                                    'one-for-all' -> sup_restart_all(Parent, Children, Entry, PrefixRev, Suffix, RecentCount);
                                                    'rest-for-one' -> sup_restart_rest(Parent, Entry, PrefixRev, Suffix, RecentCount);
                                                    _ -> nil
                                                end,
                                                Recent,
                                                MaxRestarts,
                                                WindowNs
                                            )
                                        end
                                end
                        end
                    end
                end;
                false -> case ((Tag =:= 'which-children') andalso (is_list(Rest1) andalso Rest1 =/= [])) of
                    true -> begin
                        ReplyTo = al_car(Rest1),
                        case is_pid(ReplyTo) of
                            true -> (ReplyTo ! [children, sup_child_summary(Children, nil)]);
                            false -> nil
                        end
                    end,
                    sup_loop(Parent, Strategy, Children, RestartTs, MaxRestarts, WindowNs);
                    false -> case ((Tag =:= stop) andalso (is_list(Rest1) andalso Rest1 =/= [])) of
                        true -> sup_kill_all(lists:reverse(Children)),
                        begin
                            ReplyTo_1 = al_car(Rest1),
                            case is_pid(ReplyTo_1) of
                                true -> (ReplyTo_1 ! ['sup-stopped', self()]);
                                false -> sup_send_notice(Parent, 'sup-stopped', [self()])
                            end
                        end,
                        stopped;
                        false -> sup_loop(Parent, Strategy, Children, RestartTs, MaxRestarts, WindowNs)
                    end
                end
            end
        end
    end.

%% Supervisor actor entry: enables trap-exit, precomputes the clamped restart window, spawns/links
%% children, notifies parent, and loops.
% local
% !caps: (!io !actors !e)
% -spec sup_entry(pid(), supstrategy(), list(childspec(I, R)), suprestarts(), supwindow()) -> atom().
sup_entry(Parent, Strategy, ChildSpecs, MaxRestarts, MaxSeconds) ->
    trap_exit(true),
    WinSec = case (MaxSeconds < 1) of
        true -> 1;
        false -> case (MaxSeconds > 1000000000) of
            true -> 1000000000;
            false -> MaxSeconds
        end
    end,
    WindowNs = al_wrap((WinSec * 1000000000)),
    Children = sup_spawn_all(ChildSpecs, nil),
    sup_send_notice(Parent, 'sup-ready', [self(), sup_child_summary(Children, nil)]),
    sup_loop(Parent, Strategy, Children, nil, MaxRestarts, WindowNs).

%% Spawn the supervisor actor itself, which owns starting and restarting the given specs.
% local
% !caps: (!io !actors !e)
% -spec sup_start(pid(), supstrategy(), list(childspec(I, R)), suprestarts(), supwindow()) -> pid().
sup_start(Parent, Strategy, ChildSpecs, MaxRestarts, MaxSeconds) ->
    spawn(fun() -> al_apply(fun() -> sup_entry(Parent, Strategy, ChildSpecs, MaxRestarts, MaxSeconds) end, nil) end).

%% Verify that a dynamically supplied typed child spec is a ChildSpec built by acr-child-spec.
%% make-ChildSpec is module-private and acr-child-spec guards its start thunk as a function.
% local
% -spec sup_typed_spec_p(A) -> boolean().
sup_typed_spec_p(Spec0) ->
    Spec = case (0 =:= 1) of
        true -> spec;
        false -> Spec0
    end,
    childspec_p(Spec).

%% Walk a typed child-spec list dynamically so malformed elements or dotted tails fail synchronously.
% local
% -spec sup_check_typed_specs_loop(A) -> boolean().
sup_check_typed_specs_loop(Specs0) ->
    Specs = case (0 =:= 1) of
        true -> specs;
        false -> Specs0
    end,
    case (Specs =:= nil orelse Specs =:= []) of
        true -> true;
        false -> case (not (is_list(Specs) andalso Specs =/= [])) of
            true -> error("supervisor: typed child specs must be a proper list");
            false -> case al_truthy(sup_typed_spec_p(al_car(Specs))) of
                true -> sup_check_typed_specs_loop(al_cdr(Specs));
                false -> error("supervisor: typed child spec must be a ChildSpec created by acr-child-spec")
            end
        end
    end.

%% Reject a malformed typed child-spec list in the caller before spawning the supervisor or children.
% local
% !caps: !e
% -spec sup_check_typed_specs(list(childspec(I, R))) -> boolean().
sup_check_typed_specs(Specs) ->
    sup_check_typed_specs_loop(Specs).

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
    sup_check_intensity(MaxRestarts, MaxSeconds),
    sup_check_typed_specs(ChildSpecs),
    sup_check_typed_ids(ChildSpecs, nil),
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

%% Validate restart limits and the complete legacy child list in the caller, then start the supervisor on
%% typed specs.
% local
% !caps: (!io !actors !dyn)
% -spec sup_start_legacy(pid(), supstrategy(), list(E), integer(), integer()) -> pid().
sup_start_legacy(Parent, Strategy, ChildSpecs, MaxRestarts, MaxSeconds) ->
    sup_check_intensity(MaxRestarts, MaxSeconds),
    sup_validate_specs(ChildSpecs, nil),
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

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

