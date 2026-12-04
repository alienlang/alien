% [Alien pure view (erlang) | 23 fns, 0 structs | 15 effectful]
% effects: spawn=3
-module(acr_supervisor).
-export([link_2/1, unlink_2/1, trap_exit/1, exit_actor/2, start_supervisor_opts/4, start_supervisor/3]).

% module acr_supervisor

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_link) p).
%% Calls (self) so stock -O2 leaf inlining never eliminates the direct call site.
% local
% !caps: (!actors)
% -spec a___acr_rt_link(pid()) -> any().
a___acr_rt_link(P) ->
    _S = self(),
    (P =:= _S).

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_unlink) p).
% local
% !caps: (!actors)
% -spec a___acr_rt_unlink(pid()) -> any().
a___acr_rt_unlink(P) ->
    _S = self(),
    (P =:= _S).

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_trap_exit) flag).
% local
% !caps: (!actors)
a___acr_rt_trap_exit(Flag) ->
    _S = self(),
    case al_truthy(Flag) of
        true -> true;
        false -> nil
    end.

%% Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_exit_signal) p reason).
% local
% !caps: (!actors)
% -spec a___acr_rt_exit_signal(pid(), any()) -> any().
a___acr_rt_exit_signal(P, Reason) ->
    _S = self(),
    case (P =:= _S) of
        true -> (not (Reason =:= nil orelse Reason =:= []));
        false -> true
    end.

%% Establish a bidirectional supervision link between the current actor and target pid p.
% !caps: (!actors)
% -spec link_2(pid()) -> any().
link_2(P) ->
    a___acr_rt_link(P).

%% Remove a bidirectional supervision link between the current actor and target pid p.
% !caps: (!actors)
% -spec unlink_2(pid()) -> any().
unlink_2(P) ->
    a___acr_rt_unlink(P).

%% Enable or disable exit trapping on the current actor, returning the previous boolean state.
% !caps: (!actors)
trap_exit(Flag) ->
    a___acr_rt_trap_exit(Flag).

%% Send an supervision exit signal with reason to target pid p.
% !caps: (!actors)
% -spec exit_actor(pid(), any()) -> any().
exit_actor(P, Reason) ->
    a___acr_rt_exit_signal(P, Reason).

%% Gate the child until its link is installed, even if its body exits immediately.
% local
% !caps: (!actors !dyn)
% -spec sup_spawn_child(any(), any()) -> pid().
sup_spawn_child(Fn, Args) ->
    P = spawn(fun() -> al_apply(fun() -> receive AlMsg_1 -> AlMsg_1 end,
    al_apply(Fn, Args) end, nil) end),
    link_2(P),
    (P ! start),
    P.

%% Spawn and link every child spec (list id fn args), returning list of (list pid id fn args).
% local
% !caps: (!actors !dyn)
sup_spawn_all(Specs, Acc) ->
    case (Specs =:= nil orelse Specs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Sp = al_car(Specs),
            Cid = al_nth(0, Sp),
            Cfn = al_nth(1, Sp),
            Cargs = al_nth(2, Sp),
            Cpid = sup_spawn_child(Cfn, Cargs),
            sup_spawn_all(al_cdr(Specs), al_cons([Cpid, Cid, Cfn, Cargs], Acc))
    end.

%% Collect (list id pid) pairs for all currently supervised children.
% local
sup_child_summary(Children, Acc) ->
    case (Children =:= nil orelse Children =:= []) of
        true -> lists:reverse(Acc);
        false ->
            E = al_car(Children),
            sup_child_summary(al_cdr(Children), al_cons([al_nth(1, E), al_nth(0, E)], Acc))
    end.

%% Look up a child entry (list pid id fn args) by pid, or return nil.
% local
sup_find_child(Children, TargetPid) ->
    case (Children =:= nil orelse Children =:= []) of
        true -> nil;
        false -> case (al_nth(0, al_car(Children)) =:= TargetPid) of
            true -> al_car(Children);
            false -> sup_find_child(al_cdr(Children), TargetPid)
        end
    end.

%% Remove the child entry matching dead-pid from children.
% local
sup_remove_child(Children, DeadPid, Acc) ->
    case (Children =:= nil orelse Children =:= []) of
        true -> lists:reverse(Acc);
        false ->
            E = al_car(Children),
            case (al_nth(0, E) =:= DeadPid) of
                true -> sup_remove_child(al_cdr(Children), DeadPid, Acc);
                false -> sup_remove_child(al_cdr(Children), DeadPid, al_cons(E, Acc))
            end
    end.

%% Replace the pid of the child entry matching dead-pid with new-pid.
% local
sup_replace_child(Children, DeadPid, NewPid, Acc) ->
    case (Children =:= nil orelse Children =:= []) of
        true -> lists:reverse(Acc);
        false ->
            E = al_car(Children),
            case (al_nth(0, E) =:= DeadPid) of
                true ->
                    sup_replace_child(
                        al_cdr(Children),
                        DeadPid,
                        NewPid,
                        al_cons([NewPid, al_nth(1, E), al_nth(2, E), al_nth(3, E)], Acc)
                    );
                false -> sup_replace_child(al_cdr(Children), DeadPid, NewPid, al_cons(E, Acc))
            end
    end.

%% Unlink and forcefully terminate all remaining supervised children.
% local
% !caps: (!actors)
sup_kill_all(Children) ->
    case (Children =:= nil orelse Children =:= []) of
        true -> true;
        false ->
            Cpid = al_nth(0, al_car(Children)),
            unlink_2(Cpid),
            exit_actor(Cpid, kill),
            sup_kill_all(al_cdr(Children))
    end.

%% Convert a list of running child entries (list pid id fn args) back into child specs (list id fn args).
% local
sup_entries_to_specs(Children, Acc) ->
    case (Children =:= nil orelse Children =:= []) of
        true -> lists:reverse(Acc);
        false ->
            E = al_car(Children),
            sup_entries_to_specs(al_cdr(Children), al_cons([al_nth(1, E), al_nth(2, E), al_nth(3, E)], Acc))
    end.

%% Split children around target-pid into (list prefix entry suffix) preserving spec order, or nil if absent.
% local
sup_split_at(Children, TargetPid, PrefixRev) ->
    case (Children =:= nil orelse Children =:= []) of
        true -> nil;
        false -> case (al_nth(0, al_car(Children)) =:= TargetPid) of
            true -> [lists:reverse(PrefixRev), al_car(Children), al_cdr(Children)];
            false -> sup_split_at(al_cdr(Children), TargetPid, al_cons(al_car(Children), PrefixRev))
        end
    end.

%% Prune restart timestamps strictly older than cutoff (now - window_ns).
% local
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
sup_check_strategy(Strategy) ->
    case ((Strategy =:= 'one-for-one') orelse
        (Strategy =:= 'one-for-all') orelse
        (Strategy =:= 'rest-for-one')) of
        true -> Strategy;
        false -> error(("supervisor: unsupported strategy: " ++ al_str(Strategy)))
    end.

%% Main supervisor event loop supporting one-for-one, one-for-all, rest-for-one, and sliding restart intensity.
% local
% !caps: (!io !actors !dyn)
% -spec sup_loop(pid(), any(), any(), any(), integer(), integer()) -> any().
sup_loop(Parent, Strategy, Children, RestartTs, MaxRestarts, MaxSeconds) ->
    Msg = receive AlMsg_1 -> AlMsg_1 end,
    case (Msg =:= stop) of
        true -> sup_kill_all(lists:reverse(Children)),
        (Parent ! ['sup-stopped', self()]),
        stopped;
        false -> case ((is_list(Msg) andalso Msg =/= []) andalso
            (al_car(Msg) =:= 'which-children') andalso
            al_pairp(al_cdr(Msg))) of
            true -> (al_nth(1, Msg) ! [children, sup_child_summary(Children, nil)]),
            sup_loop(Parent, Strategy, Children, RestartTs, MaxRestarts, MaxSeconds);
            false -> case ((is_list(Msg) andalso Msg =/= []) andalso
                (al_car(Msg) =:= exit) andalso
                al_pairp(al_cdr(Msg)) andalso
                al_pairp(al_cdr(al_cdr(Msg)))) of
                true -> DeadPid = al_nth(1, Msg),
                Reason = al_nth(2, Msg),
                Entry = sup_find_child(Children, DeadPid),
                case (Entry =:= nil orelse Entry =:= []) of
                    true -> sup_loop(Parent, Strategy, Children, RestartTs, MaxRestarts, MaxSeconds);
                    false -> case (Reason =:= normal) of
                        true -> (Parent ! ['child-done', al_nth(1, Entry), DeadPid]),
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
                        Cid = al_nth(1, Entry),
                        case (RecentCount > MaxRestarts) of
                            true -> sup_kill_all(lists:reverse(sup_remove_child(Children, DeadPid, nil))),
                            (Parent ! ['sup-max-restarts', Cid, DeadPid, al_wrap((RecentCount - 1))]),
                            'max-restarts';
                            false -> case (Strategy =:= 'one-for-all') of
                                true -> Others = sup_remove_child(Children, DeadPid, nil),
                                _Kill = sup_kill_all(lists:reverse(Others)),
                                AllSpecs = sup_entries_to_specs(Children, nil),
                                NextChildren = sup_spawn_all(AllSpecs, nil),
                                (Parent ! ['children-restarted', Strategy, Cid, DeadPid, sup_child_summary(NextChildren, nil), RecentCount]),
                                sup_loop(Parent, Strategy, NextChildren, Recent, MaxRestarts, MaxSeconds);
                                false -> case (Strategy =:= 'rest-for-one') of
                                    true -> Sp = sup_split_at(Children, DeadPid, nil),
                                    Prefix = al_nth(0, Sp),
                                    Crashed = al_nth(1, Sp),
                                    Suffix = al_nth(2, Sp),
                                    _Kill_1 = sup_kill_all(lists:reverse(Suffix)),
                                    RestSpecs = sup_entries_to_specs(al_cons(Crashed, Suffix), nil),
                                    Restarted = sup_spawn_all(RestSpecs, nil),
                                    NextChildren_1 = (Prefix ++ Restarted),
                                    (Parent ! ['children-restarted', Strategy, Cid, DeadPid, sup_child_summary(NextChildren_1, nil), RecentCount]),
                                    sup_loop(Parent, Strategy, NextChildren_1, Recent, MaxRestarts, MaxSeconds);
                                    false -> Cfn = al_nth(2, Entry),
                                    Cargs = al_nth(3, Entry),
                                    NewPid = sup_spawn_child(Cfn, Cargs),
                                    NextChildren_2 = sup_replace_child(Children, DeadPid, NewPid, nil),
                                    (Parent ! ['child-restarted', Cid, DeadPid, NewPid, RecentCount]),
                                    sup_loop(Parent, Strategy, NextChildren_2, Recent, MaxRestarts, MaxSeconds)
                                end
                            end
                        end
                    end
                end;
                false -> sup_loop(Parent, Strategy, Children, RestartTs, MaxRestarts, MaxSeconds)
            end
        end
    end.

%% Supervisor actor entry: enables trap-exit, spawns/links children, notifies parent, and loops.
% local
% !caps: (!io !actors !dyn)
% -spec sup_entry(pid(), any(), any(), integer(), integer()) -> any().
sup_entry(Parent, Strategy, ChildSpecs, MaxRestarts, MaxSeconds) ->
    trap_exit(true),
    Children = sup_spawn_all(ChildSpecs, nil),
    (Parent ! ['sup-ready', self(), sup_child_summary(Children, nil)]),
    sup_loop(Parent, Strategy, Children, nil, MaxRestarts, MaxSeconds).

%% Start a supervisor actor with strategy ('one-for-one, 'one-for-all, or 'rest-for-one),
%% child-specs (list of (list id fn args)), and sliding intensity window (max-restarts in max-seconds).
% !caps: (!io !actors !dyn)
% -spec start_supervisor_opts(any(), any(), integer(), integer()) -> any().
start_supervisor_opts(Strategy, ChildSpecs, MaxRestarts, MaxSeconds) ->
    Strat = sup_check_strategy(Strategy),
    Parent = self(),
    spawn(fun() -> al_apply(fun() -> sup_entry(Parent, Strat, ChildSpecs, MaxRestarts, MaxSeconds) end, nil) end).

%% Start a supervisor actor with a default 60-second sliding restart-intensity window.
%% Accepts (strategy specs max-restarts) or legacy (parent-pid specs max-restarts) as one-for-one.
% !caps: (!io !actors !dyn)
% -spec start_supervisor(any(), any(), integer()) -> any().
start_supervisor(StrategyOrParent, ChildSpecs, MaxRestarts) ->
    case is_pid(StrategyOrParent) of
        true -> spawn(fun() -> al_apply(fun() -> sup_entry(StrategyOrParent, 'one-for-one', ChildSpecs, MaxRestarts, 60) end, nil) end);
        false -> start_supervisor_opts(StrategyOrParent, ChildSpecs, MaxRestarts, 60)
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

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

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

