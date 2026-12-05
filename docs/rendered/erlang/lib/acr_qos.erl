% [Alien pure view (erlang) | 178 fns, 22 structs | 96 effectful]
% effects: sys-exec=1, spawn=8
-module(acr_qos).
-export([qos_config_from_environ/2, qos_config_from_file/2, qos_config/0, qos_enabled_p/0, qos_parse_cpu_list/1, qos_format_cpu_list/1, qos_affinity_syscall_nr/2, qos_get_affinity/0, qos_thread_affinity/1, qos_cpu_count/0, qos_threads/0, qos_thread_cpu/1, qos_pin_tool/0, qos_set_thread_affinity/2, qos_pin_worker/2, qos_pin_workers/0, qos_lane_norm/1, qos_sched_start_capped/6, qos_sched_start_opts/5, qos_sched_start/2, qos_submit/3, qos_await/3, qos_call/4, qos_spawn_lane/3, qos_set_priority/3, qos_stats/1, qos_sched_stop/1, qos_charge/2, qos_release/2, qos_check_quota/2, qos_quota_stats/1, qos_spawn_quota/4, qos_chan_new/2, qos_chan_bind/1, qos_try_send/2, qos_send_backpressure/3, qos_recv/2, qos_chan_stats/1, qos_chan_close/1]).
-export_type([qosstats/0, qoschanstats/0]).

%% Effective rt-qos configuration: whether QoS enforcement defaults are on, why, and the knob values.
-record(qosconfig, {enabled, source, pin_workers, heap_quota_kb, mbox_watermark}).

%% One submitted unit of work: a scheduler-assigned id (strictly increasing per scheduler) and the
%% submitter's sys-time-ns stamp.
-record(qostask, {id, lane, arg, reply_to, submit_ns}).

%% Persistent two-list FIFO of queued tasks with its length.
-record(qosqueue, {front, back, n}).

%% Dispatcher state: per-lane queues, idle workers by class (:any or a dedicated lane), busy
%% assignments, worker classes, counters, the consecutive higher-lane streak, policy knobs, the
%% per-lane queue cap, the last assigned task id, and in-flight ids whose callers gave up.
-record(qosst, {hi, nm, lo, idle, busy, classes, ctr, streak, aging_ns, burst, cap, seq, abandoned}).

%% Allocation meter threaded through a quota-guarded actor: charges are checked against the quota
%% (invariant 0 <= used <= quota) and every change is reported to the guard.
-record(qosmeter, {guard, quota, used, peak, charges}).

%% Handle of a quota-guarded actor: id, the actor (typed by its own protocol), and its guard.
-record(qoshandle, {id, worker, guard}).

%% A blocked producer waiting for the depth to fall to the low watermark.
-record(qosparked, {ref, val, reply_to}).

%% The bound consumer's blocked take.
-record(qoswaiter, {ref, reply_to}).

%% Broker state: item FIFO, watermarks, hysteresis flag, parked producers (two-list FIFO), the
%% consumer's blocked take, the bound consumer, the death watcher, terminal flags, and counters.
-record(qoschanst, {front, back, depth, high, low, bp, pfront, pback, npark, waiter, consumer, watcher, dead, closed, ctr}).

%% Verdict sent by a one-shot liveness proxy.
%% -type qosprobemsg() :: {qosprobe, integer(), boolean()}.

%% Telemetry snapshot: counters keyed "submitted.<lane>", "done.<lane>", "queued.<lane>",
%% "dispatched.<lane>", "maxwait_us.<lane>", "failed", "aged", "burst", "reprioritized",
%% "reprio_rejected", "canceled", "abandoned", "workers", "idle", "pinned", "rejected", "cap".
-type qosstats() :: #{string() => integer()}.

%% Replies sent by the dispatcher. Every admitted task gets exactly one terminal QosDone or
%% QosFailed, unless its caller canceled it first (qos-call timeout). Task ids are only unique per
%% scheduler, so terminal replies carry the dispatcher's pid (sched) to keep schedulers apart.
%% -type qosreply(R) :: {qosdone, pid(), integer(), atom(), R, integer(), integer()} | {qosfailed, pid(), integer(), atom()} | {qossubmitted, integer(), integer(), boolean()} | {qosprioack, integer(), boolean()} | {qoscancelack, integer(), atom()} | {qosstatsack, integer(), qosstats()} | {qoslaneack, integer(), integer()} | {qosstopack, integer(), boolean()}.

%% Commands accepted by a lane worker actor.
%% -type qosworkercmd(A, R) :: {qosrun, qostask(A, R)}.

%% Commands accepted by the QoS dispatcher actor (workers report results through it, so the
%% dispatcher alone decides each task's terminal outcome).
%% -type qoscmd(A, R) :: {qossubmit, integer(), atom(), A, pid(), integer()} | {qosresult, pid(), integer(), R, integer(), integer()} | {qossetprio, integer(), integer(), atom(), pid()} | {qoscancel, integer(), integer(), pid()} | {qosaddlane, integer(), atom(), integer(), pid()} | {qosstatsreq, integer(), pid()} | {qosschedstop, integer(), pid()}.

%% Usage reports sent by a metered actor to its guard: absolute used and peak bytes after every change
%% (releases included), so the guard's final view is exact; over marks a refused overrun.
%% -type qosguardmsg() :: {qosusage, integer(), integer(), boolean()}.

%% Supervisor notice delivered exactly once when a quota-guarded actor terminates (reason :normal,
%% :error, :heap_quota_exceeded, :guard_down when its guard died first and the actor was killed, or
%% :unknown when only a liveness probe saw it die), with its final used and peak bytes and its quota.
%% -type qosnotice() :: {qosdown, atom(), atom(), integer(), integer(), integer()}.

%% Guard-to-notifier messages: the usage shadow after each report, then the final notice fields.
%% -type qosnotifymsg() :: {qosshadow, integer(), integer()} | {qosfinal, atom(), integer(), integer()}.

%% Start-up handoff from a freshly spawned quota-guarded actor to its creator.
%% -type qoshandoff(M) :: {qoshandoffmsg, integer(), pid(), pid()}.

%% Outcome of a send attempt.
%% -type qossendresult() :: {qosaccepted, integer()} | {qosfull, integer()} | {qostimedout} | {qosdeadconsumer} | {qosclosed}.

%% Outcome of a receive attempt (QosRecvDenied: another actor is the bound consumer).
%% -type qosrecvresult(V) :: {qosgot, V} | {qosempty} | {qosrecvtimedout} | {qosrecvclosed} | {qosrecvdenied}.

%% Channel telemetry: "depth", "max_depth", "high", "low", "backpressure" (0/1), "blocked",
%% "waiting" (0/1), "sent", "received", "full", "timeouts", "bp_episodes", "dead_wakes", "dropped",
%% "pruned", "denied", "bind_rejected", "dead", "closed".
-type qoschanstats() :: #{string() => integer()}.

%% Replies sent by a channel broker (QosRCancelAck canceled=nil means the decision was sent first).
%% QosRGot hands over an item at the same nesting depth its QosPut carried it, so any value a producer
%% could send can be delivered; QosRItem carries the other receive outcomes.
%% -type qoschanreply(V) :: {qosrsent, integer(), qossendresult()} | {qosrgot, integer(), V} | {qosrcancelack, integer(), boolean()} | {qosritem, integer(), qosrecvresult(V)} | {qosrstats, integer(), qoschanstats()} | {qosrbind, integer(), boolean()} | {qosrack, integer()}.

%% Commands accepted by a channel broker. Requests and cancels are matched on (ref, reply-to).
%% -type qoschancmd(V) :: {qosput, integer(), V, boolean(), pid()} | {qosputcancel, integer(), pid()} | {qostake, integer(), boolean(), pid()} | {qostakecancel, integer(), pid()} | {qosbind, integer(), pid()} | {qoscstats, integer(), pid()} | {qoscclose, integer(), pid()} | {qoswatchdown, pid()}.

%% Commands for a channel's death watcher (reference-counted links to parked producers and the consumer).
%% -type qoswatchcmd(V) :: {qoswatch, pid()} | {qosunwatch, pid()}.

% module acr_qos

%% Compile-time `--acr-rt-qos` stamp: the driver's rt-qos entries rewrite this exact form to t.
% local
% -spec qos_build_flag_p() -> boolean().
qos_build_flag_p() ->
    nil.

make_qosconfig(Enabled, Source, PinWorkers, HeapQuotaKb, MboxWatermark) -> #qosconfig{enabled = Enabled, source = Source, pin_workers = PinWorkers, heap_quota_kb = HeapQuotaKb, mbox_watermark = MboxWatermark}.
qosconfig_p(X) -> is_record(X, qosconfig).
qosconfig_enabled(#qosconfig{enabled = Val}) -> Val.
qosconfig_with_enabled(Rec, Val) -> Rec#qosconfig{enabled = Val}.
qosconfig_source(#qosconfig{source = Val}) -> Val.
qosconfig_with_source(Rec, Val) -> Rec#qosconfig{source = Val}.
qosconfig_pin_workers(#qosconfig{pin_workers = Val}) -> Val.
qosconfig_with_pin_workers(Rec, Val) -> Rec#qosconfig{pin_workers = Val}.
qosconfig_heap_quota_kb(#qosconfig{heap_quota_kb = Val}) -> Val.
qosconfig_with_heap_quota_kb(Rec, Val) -> Rec#qosconfig{heap_quota_kb = Val}.
qosconfig_mbox_watermark(#qosconfig{mbox_watermark = Val}) -> Val.
qosconfig_with_mbox_watermark(Rec, Val) -> Rec#qosconfig{mbox_watermark = Val}.

%% Parse a non-negative decimal integer at [i, n) of s, returning -1 on an empty, non-digit, or
%% oversized (> 12 digits) field; the bound is checked before multiplying, so it never wraps.
% local
% -spec qos_parse_uint_loop(string(), integer(), integer(), integer()) -> integer().
qos_parse_uint_loop(S, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false -> case ((al_at(S, I) >= 48) andalso (al_at(S, I) =< 57) andalso (Acc < 100000000000)) of
            true -> qos_parse_uint_loop(
                S,
                al_wrap((I + 1)),
                N,
                al_wrap((al_wrap((case (Acc < 0) of
                    true -> 0;
                    false -> Acc
                end * 10)) + al_wrap((al_at(S, I) - 48))))
            );
            false -> -1
        end
    end.

%% Parse a whole string as a non-negative decimal integer, or -1 when it is malformed or empty.
% local
% -spec qos_parse_uint(string() | nil) -> integer().
qos_parse_uint(S) ->
    case ((S =:= nil orelse S =:= []) orelse (al_len(S) =:= 0)) of
        true -> -1;
        false -> qos_parse_uint_loop(S, 0, al_len(S), -1)
    end.

%% Index of the first NUL byte at or after i in s, or n when none remains.
% local
% -spec qos_nul_at(string(), integer(), integer()) -> integer().
qos_nul_at(S, I, N) ->
    case (I >= N) of
        true -> N;
        false -> case (al_at(S, I) =:= 0) of
            true -> I;
            false -> qos_nul_at(S, al_wrap((I + 1)), N)
        end
    end.

%% Scan NUL-separated KEY=VALUE records from i for the exact prefix pfx.
% local
% -spec qos_environ_scan(string(), string(), integer(), integer()) -> string() | nil.
qos_environ_scan(Env, Pfx, I, N) ->
    case (I >= N) of
        true -> nil;
        false ->
            E = qos_nul_at(Env, I, N),
            case al_truthy(string_eq_at(Env, I, Pfx)) of
                true -> al_sub(Env, al_wrap((I + al_len(Pfx))), E);
                false -> qos_environ_scan(Env, Pfx, al_wrap((E + 1)), N)
            end
    end.

%% Look up one variable in a raw /proc/self/environ image (exact name match), or nil.
% local
% -spec qos_environ_get(string(), string()) -> string() | nil.
qos_environ_get(Env, Name) ->
    qos_environ_scan(Env, (Name ++ "="), 0, al_len(Env)).

%% Build the effective configuration from a raw environ image and the compile-time stamp; the
%% knobs are ignored unless rt-qos is enabled, so stray variables never change a non-QoS build.
% -spec qos_config_from_environ(string(), boolean()) -> qosconfig().
qos_config_from_environ(Env, BuildFlag) ->
    OnEnv = (qos_environ_get(Env, "ALIEN_ACR_RT_QOS") =:= "1"),
    Enabled = case BuildFlag of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> OnEnv end,
    Src = case al_truthy(BuildFlag) of
        true -> ':flag';
        false -> case al_truthy(OnEnv) of
            true -> ':env';
            false -> ':off'
        end
    end,
    Pin = case al_truthy(Enabled) of
        true ->
            (qos_environ_get(Env, "ALIEN_ACR_PIN_WORKERS") =:= "1");
        false -> nil
    end,
    Qkb = qos_parse_uint(qos_environ_get(Env, "ALIEN_ACR_HEAP_QUOTA_KB")),
    Wm = qos_parse_uint(qos_environ_get(Env, "ALIEN_ACR_MBOX_WATERMARK")),
    make_qosconfig(
        Enabled,
        Src,
        Pin,
        case (al_truthy(Enabled) andalso (Qkb > 0)) of
            true -> Qkb;
            false -> 0
        end,
        case (al_truthy(Enabled) andalso (Wm > 0)) of
            true -> Wm;
            false -> 0
        end
    ).

%% Configuration from a raw environ image file (as /proc/self/environ); a missing, unreadable or
%% non-regular path is trapped and reads as an empty environment instead of raising.
% !caps: (!fs-ro !try)
% -spec qos_config_from_file(string(), boolean()) -> qosconfig().
qos_config_from_file(Path, BuildFlag) ->
    Env = qos_read_proc(Path),
    qos_config_from_environ(
        case (Env =:= nil orelse Env =:= []) of
            true -> "";
            false -> Env
        end,
        BuildFlag
    ).

%% Effective rt-qos configuration of the running process.
% !caps: (!fs-ro !try)
% -spec qos_config() -> qosconfig().
qos_config() ->
    qos_config_from_file("/proc/self/environ", qos_build_flag_p()).

%% True when rt-qos was requested by `--acr-rt-qos` or ALIEN_ACR_RT_QOS=1.
% !caps: (!fs-ro !try)
% -spec qos_enabled_p() -> boolean().
qos_enabled_p() ->
    qosconfig_enabled(qos_config()).

%% Largest CPU id and largest CPU count a cpulist may name (Linux NR_CPUS tops out far below).
% local
% -spec qos_cpu_id_max() -> integer().
qos_cpu_id_max() ->
    65535.

%% Push lo..hi (inclusive, ascending) onto a reversed accumulator.
% local
% -spec qos_add_range(integer(), integer(), list(integer())) -> list(integer()).
qos_add_range(Lo, Hi, Acc) ->
    case (Lo > Hi) of
        true -> Acc;
        false -> qos_add_range(al_wrap((Lo + 1)), Hi, al_cons(Lo, Acc))
    end.

%% Parse one decimal CPU id at [i, n) as (pair value end); value -1 when there is no digit or the id
%% exceeds qos-cpu-id-max (checked before each multiply, so accumulation never wraps).
% local
% -spec qos_cpu_num(string(), integer(), integer(), integer(), boolean()) -> {integer(), integer()}.
qos_cpu_num(S, I, N, Acc, Any) ->
    case ((I < N) andalso (al_at(S, I) >= 48) andalso (al_at(S, I) =< 57)) of
        true ->
            V = al_wrap((al_wrap((Acc * 10)) + al_wrap((al_at(S, I) - 48)))),
            case (V > qos_cpu_id_max()) of
                true -> al_cons(-1, I);
                false -> qos_cpu_num(S, al_wrap((I + 1)), N, V, true)
            end;
        false ->
            al_cons(case al_truthy(Any) of
    true -> Acc;
    false -> -1
end, I)
    end.

%% Parse comma-separated `a` / `a-b` tokens strictly from i; nil on any malformed token (signs,
%% stray bytes, empty fields, reversed ranges) or once more than qos-cpu-id-max + 1 ids accumulate.
% local
% -spec qos_cpu_tokens(string(), integer(), integer(), list(integer()), integer()) -> list(integer()) | nil.
qos_cpu_tokens(S, I, N, Acc, Cnt) ->
    A = qos_cpu_num(S, I, N, 0, nil),
    Lo = al_car(A),
    J = al_cdr(A),
    case (Lo < 0) of
        true -> nil;
        false ->
            Rng = ((J < N) andalso (al_at(S, J) =:= 45)),
            B = case al_truthy(Rng) of
                true -> qos_cpu_num(S, al_wrap((J + 1)), N, 0, nil);
                false -> al_cons(Lo, J)
            end,
            Hi = al_car(B),
            K = al_cdr(B),
            Cnt1 = al_wrap((Cnt + al_wrap((al_wrap((Hi - Lo)) + 1)))),
            case ((Hi < 0) orelse (Lo > Hi) orelse (Cnt1 > al_wrap((qos_cpu_id_max() + 1)))) of
                true -> nil;
                false -> case (K =:= N) of
                    true -> qos_add_range(Lo, Hi, Acc);
                    false -> case ((al_at(S, K) =:= 44) andalso (al_wrap((K + 1)) < N)) of
                        true -> qos_cpu_tokens(S, al_wrap((K + 1)), N, qos_add_range(Lo, Hi, Acc), Cnt1);
                        false -> nil
                    end
                end
            end
    end.

%% End of s with trailing newline, carriage return, space, and tab bytes trimmed.
% local
% -spec qos_trim_end(string(), integer()) -> integer().
qos_trim_end(S, N) ->
    case ((N > 0) andalso
        ((al_at(S, al_wrap((N - 1))) =:= 10) orelse
            (al_at(S, al_wrap((N - 1))) =:= 13) orelse
            (al_at(S, al_wrap((N - 1))) =:= 32) orelse
            (al_at(S, al_wrap((N - 1))) =:= 9))) of
        true -> qos_trim_end(S, al_wrap((N - 1)));
        false -> N
    end.

%% Merge two ascending id lists.
% local
% -spec qos_merge(list(integer()), list(integer()), list(integer())) -> list(integer()).
qos_merge(A, B, Acc) ->
    case (A =:= nil orelse A =:= []) of
        true -> (lists:reverse(Acc) ++ B);
        false -> case (B =:= nil orelse B =:= []) of
            true -> (lists:reverse(Acc) ++ A);
            false -> case (al_car(A) =< al_car(B)) of
                true -> qos_merge(al_cdr(A), B, al_cons(al_car(A), Acc));
                false -> qos_merge(A, al_cdr(B), al_cons(al_car(B), Acc))
            end
        end
    end.

%% Deal a list alternately into two halves.
% local
% -spec qos_split(list(integer()), list(integer()), list(integer())) -> {list(integer()), list(integer())}.
qos_split(Xs, A, B) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons(A, B);
        false -> qos_split(al_cdr(Xs), al_cons(al_car(Xs), B), A)
    end.

%% O(n log n) merge sort of an id list (recursion depth is log2 n).
% local
% -spec qos_msort(list(integer())) -> list(integer()).
qos_msort(Xs) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse al_null(al_cdr(Xs))) of
        true -> Xs;
        false ->
            P = qos_split(Xs, nil, nil),
            qos_merge(qos_msort(al_car(P)), qos_msort(al_cdr(P)), nil)
    end.

%% Drop adjacent duplicates of an ascending list.
% local
% -spec qos_dedup(list(integer()), list(integer())) -> list(integer()).
qos_dedup(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case ((not (Acc =:= nil orelse Acc =:= [])) andalso (al_car(Xs) =:= al_car(Acc))) of
            true -> qos_dedup(al_cdr(Xs), Acc);
            false -> qos_dedup(al_cdr(Xs), al_cons(al_car(Xs), Acc))
        end
    end.

%% Canonical CPU set: ascending with duplicates removed, so procfs readback compares exactly.
% local
% -spec qos_cpu_set(list(integer())) -> list(integer()).
qos_cpu_set(Xs) ->
    qos_dedup(qos_msort(Xs), nil).

%% Parse a Linux cpulist (`0-3,8,10-11`, trailing newline allowed) into an ascending, duplicate-free
%% CPU id list; a malformed list (`-1`, `2x3`, `1--4`, empty fields, reversed ranges) yields nil.
% -spec qos_parse_cpu_list(string()) -> list(integer()).
qos_parse_cpu_list(S) ->
    N = qos_trim_end(S, al_len(S)),
    case (N =:= 0) of
        true -> nil;
        false ->
            R = qos_cpu_tokens(S, 0, N, nil, 0),
            case (R =:= nil orelse R =:= []) of
                true -> nil;
                false -> qos_cpu_set(R)
            end
    end.

%% Render a CPU id list as a comma-separated cpulist accepted by taskset -c.
% -spec qos_format_cpu_list(list(integer())) -> string().
qos_format_cpu_list(Cpus) ->
    string_join(qos_cpu_strs(Cpus, nil), ",").

%% Convert CPU ids to decimal strings, preserving order.
% local
% -spec qos_cpu_strs(list(integer()), list(string())) -> list(string()).
qos_cpu_strs(Cpus, Acc) ->
    case (Cpus =:= nil orelse Cpus =:= []) of
        true -> lists:reverse(Acc);
        false -> qos_cpu_strs(al_cdr(Cpus), al_cons(al_str(al_car(Cpus)), Acc))
    end.

%% Verified Linux syscall numbers for affinity work: x86-64 203/204/309, AArch64 122/123/168
%% (asm-generic); -1 for unknown names or targets. Mirrors xa-acr-rt-qos-syscall-nr in the driver.
% -spec qos_affinity_syscall_nr(atom(), atom()) -> integer().
qos_affinity_syscall_nr(Target, Name) ->
    case (Target =:= ':x86-64') of
        true -> case (Name =:= ':sched_setaffinity') of
            true -> 203;
            false -> case (Name =:= ':sched_getaffinity') of
                true -> 204;
                false -> case (Name =:= ':getcpu') of
                    true -> 309;
                    false -> -1
                end
            end
        end;
        false -> case (Target =:= ':aarch64') of
            true -> case (Name =:= ':sched_setaffinity') of
                true -> 122;
                false -> case (Name =:= ':sched_getaffinity') of
                    true -> 123;
                    false -> case (Name =:= ':getcpu') of
                        true -> 168;
                        false -> -1
                    end
                end
            end;
            false -> -1
        end
    end.

%% Busy-wait until CLOCK_MONOTONIC has moved past t0 (a few nanoseconds).
% local
% !caps: !io
% -spec qos_tick_past(integer()) -> boolean().
qos_tick_past(T0) ->
    case (sys_time_ns() > T0) of
        true -> true;
        false -> qos_tick_past(T0)
    end.

%% Per-actor strictly increasing correlation ref: the CLOCK_MONOTONIC tick, returned only after the
%% clock has moved past it, so two calls in one actor never share a ref; requests pair it with the
%% requester pid, which makes (pid, ref) unique across actors too.
% local
% !caps: !io
% -spec qos_fresh_ref() -> integer().
qos_fresh_ref() ->
    T0 = sys_time_ns(),
    qos_tick_past(T0),
    T0.

%% Liveness proxy body: trap exits and link p (a reaped p reports `exit ... noproc` at once), then
%% unlink and report, so the caller's own links, monitors, and trap flag stay untouched.
% local
% !caps: !actors
% -spec qos_probe_body(pid(), pid(), integer()) -> boolean().
qos_probe_body(P, To, Ref) ->
    acr_supervisor:trap_exit(true),
    acr_supervisor:link(P),
    receive
        [exit, Q, _] when (Q =:= P) -> (To ! {qosprobe, Ref, nil}),
        true
    after 0 ->
        acr_supervisor:unlink(P),
        (To ! {qosprobe, Ref, true}),
        true
    end.

%% True unless p is a reaped local actor; spawns one short-lived proxy, used only on slow paths.
% local
% !caps: (!io !actors)
% -spec qos_alive_p(pid()) -> boolean().
qos_alive_p(P) ->
    Ref = qos_fresh_ref(),
    Me = self(),
    spawn(fun() -> al_apply(fun() -> qos_probe_body(P, Me, Ref) end, nil) end),
    receive
        {qosprobe, R2, Alive} when (R2 =:= Ref) -> Alive
    after 5000 ->
        true
    end.

%% Exponential liveness-probe backoff in ms: 25, 50, ... capped at 2000.
% local
% -spec qos_next_slice(integer()) -> integer().
qos_next_slice(S) ->
    case (S >= 1000) of
        true -> 2000;
        false -> al_wrap((S * 2))
    end.

%% Whole milliseconds left before deadline (sys-time-ns), rounded UP so a positive sub-millisecond
%% remainder still waits 1 ms instead of spinning on `:after 0`; 0 once the deadline has passed.
% local
% !caps: !io
% -spec qos_ms_left(integer()) -> integer().
qos_ms_left(Deadline) ->
    Rem = al_wrap((Deadline - sys_time_ns())),
    case (Rem =< 0) of
        true -> 0;
        false -> al_wrap((1 + al_wrap(al_div(al_wrap((Rem - 1)), 1000000))))
    end.

%% Quiet-slice wait before the next liveness probe: the slice, capped by the deadline (< 0: none).
% local
% !caps: !io
% -spec qos_slice_wait(integer(), integer()) -> integer().
qos_slice_wait(Slice, Deadline) ->
    case (Deadline < 0) of
        true -> Slice;
        false ->
            Left = qos_ms_left(Deadline),
            case (Left < Slice) of
                true -> Left;
                false -> Slice
            end
    end.

%% Send from a server actor, trapping a raised send failure (a message nested past the wire encoder's
%% depth limit, a full mailbox): t when the runtime took the message, nil when the send raised. A send to
%% a dead pid is taken and silently dropped, so dead peers are detected through links or probes instead.
% local
% !caps: (!actors !try)
% -spec qos_send(pid(), M) -> boolean().
qos_send(P, Msg) ->
    R = al_try(fun() -> (P ! Msg) end),
    ((is_tuple(R) andalso element(1, R) =:= al_vec) andalso (al_at(R, 0) =:= ok)).

%% Skip spaces and tabs from i.
% local
% -spec qos_skip_ws(string(), integer(), integer()) -> integer().
qos_skip_ws(S, I, N) ->
    case ((I < N) andalso ((al_at(S, I) =:= 32) orelse (al_at(S, I) =:= 9))) of
        true -> qos_skip_ws(S, al_wrap((I + 1)), N);
        false -> I
    end.

%% Value of a `Key:\tvalue` line in a /proc status image, or nil when the key is absent.
% local
% -spec qos_status_field(string(), string()) -> string() | nil.
qos_status_field(Text, Key) ->
    Pfx = (Key ++ ":"),
    P0 = case al_truthy(string_eq_at(Text, 0, Pfx)) of
        true -> 0;
        false -> string_find(Text, ("\n" ++ Pfx), 0)
    end,
    Start = case (P0 < 0) of
        true -> -1;
        false -> case (P0 =:= 0) of
            true -> al_len(Pfx);
            false -> al_wrap((P0 + al_wrap((1 + al_len(Pfx)))))
        end
    end,
    case (Start < 0) of
        true -> nil;
        false ->
            N = al_len(Text),
            V0 = qos_skip_ws(Text, Start, N),
            Nl = string_find(Text, "\n", V0),
            al_sub(Text, V0, case (Nl < 0) of
    true -> N;
    false -> Nl
end)
    end.

%% Read a procfs file, or nil when it is missing or vanishes between lookup and read (a thread that
%% exited, a missing mount): the read is trapped, so no I/O error escapes the Result API.
% local
% !caps: (!fs-ro !try)
% -spec qos_read_proc(string()) -> string() | nil.
qos_read_proc(Path) ->
    R = al_try(fun() -> read_file(Path) end),
    case ((is_tuple(R) andalso element(1, R) =:= al_vec) andalso
        (al_at(R, 0) =:= ok) andalso
        is_list(al_at(R, 1))) of
        true -> al_at(R, 1);
        false -> nil
    end.

%% Parse Cpus_allowed_list from a status image into an Ok CPU list, or Err :affinity_unavailable.
% local
% -spec qos_affinity_of(string() | nil) -> result:result(list(integer()), atom()).
qos_affinity_of(Text) ->
    V = case (Text =:= nil orelse Text =:= []) of
        true -> nil;
        false -> qos_status_field(Text, "Cpus_allowed_list")
    end,
    case (V =:= nil orelse V =:= []) of
        true -> result:err(':affinity_unavailable');
        false ->
            Cpus = qos_parse_cpu_list(V),
            case (Cpus =:= nil orelse Cpus =:= []) of
                true -> result:err(':affinity_unavailable');
                false -> result:ok(Cpus)
            end
    end.

%% CPUs this process may run on (sched_getaffinity view honoring cgroup cpusets).
% !caps: (!fs-ro !try)
% -spec qos_get_affinity() -> result:result(list(integer()), atom()).
qos_get_affinity() ->
    qos_affinity_of(qos_read_proc("/proc/self/status")).

%% CPUs one OS thread of this process may run on, or Err :no_such_thread.
% !caps: (!fs-ro !try)
% -spec qos_thread_affinity(integer()) -> result:result(list(integer()), atom()).
qos_thread_affinity(Tid) ->
    Text = qos_read_proc(("/proc/self/task/" ++ al_str(Tid) ++ "/status")),
    case (Text =:= nil orelse Text =:= []) of
        true -> result:err(':no_such_thread');
        false -> qos_affinity_of(Text)
    end.

%% Number of CPUs usable by this process (affinity mask, then sysfs online list, then 1).
% !caps: (!fs-ro !try)
% -spec qos_cpu_count() -> integer().
qos_cpu_count() ->
    case qos_get_affinity() of
        _ -> al_len(cpus);
        _ -> On = qos_read_proc("/sys/devices/system/cpu/online"),
        N = case (On =:= nil orelse On =:= []) of
            true -> 0;
            false -> al_len(qos_parse_cpu_list(On))
        end,
        case (N > 0) of
            true -> N;
            false -> 1
        end;
        _ -> nil
    end.

%% Parse decimal directory names into thread ids, ignoring anything else.
% local
% -spec qos_tids_of(list(string()), list(integer())) -> list(integer()).
qos_tids_of(Names, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> Acc;
        false ->
            V = qos_parse_uint(al_car(Names)),
            qos_tids_of(
                al_cdr(Names),
                case (V > 0) of
                    true -> al_cons(V, Acc);
                    false -> Acc
                end
            )
    end.

%% Ascending OS thread ids of this process (main thread, ACR workers, dirty I/O, reactor).
% !caps: (!fs-ro !try)
% -spec qos_threads() -> list(integer()).
qos_threads() ->
    R = al_try(fun() -> sys_readdir("/proc/self/task") end),
    case ((is_tuple(R) andalso element(1, R) =:= al_vec) andalso (al_at(R, 0) =:= ok)) of
        true -> qos_cpu_set(qos_tids_of(al_at(R, 1), nil));
        false -> nil
    end.

%% Index of the last ')' in s (end of the comm field of a stat line), or -1.
% local
% -spec qos_last_paren(string(), integer()) -> integer().
qos_last_paren(S, I) ->
    case (I < 0) of
        true -> -1;
        false -> case (al_at(S, I) =:= 41) of
            true -> I;
            false -> qos_last_paren(S, al_wrap((I - 1)))
        end
    end.

%% Return the k-th space-separated field of s starting at i, or nil.
% local
% -spec qos_nth_field(string(), integer(), integer(), integer()) -> string() | nil.
qos_nth_field(S, I, N, K) ->
    B = qos_skip_ws(S, I, N),
    E = string_find(S, " ", B),
    E1 = case (E < 0) of
        true -> N;
        false -> E
    end,
    case (B >= N) of
        true -> nil;
        false -> case (K =:= 0) of
            true -> al_sub(S, B, E1);
            false -> qos_nth_field(S, E1, N, al_wrap((K - 1)))
        end
    end.

%% CPU a thread last ran on (`/proc/self/task/<tid>/stat` field 39, the getcpu view), or -1.
% !caps: (!fs-ro !try)
% -spec qos_thread_cpu(integer()) -> integer().
qos_thread_cpu(Tid) ->
    St = qos_read_proc(("/proc/self/task/" ++ al_str(Tid) ++ "/stat")),
    case (St =:= nil orelse St =:= []) of
        true -> -1;
        false ->
            Rp = qos_last_paren(St, al_wrap((al_len(St) - 1))),
            case (Rp < 0) of
                true -> -1;
                false ->
                    F = qos_nth_field(St, al_wrap((Rp + 1)), al_len(St), 36),
                    qos_parse_uint(F)
            end
    end.

%% True when path is a regular file with at least one execute bit (directories never qualify).
% local
% !caps: (!fs-ro !try)
% -spec qos_exec_file_p(string()) -> boolean().
qos_exec_file_p(Path) ->
    R = al_try(fun() -> sys_stat(Path) end),
    case ((is_tuple(R) andalso element(1, R) =:= al_vec) andalso
        (al_at(R, 0) =:= ok) andalso
        al_pairp(al_at(R, 1))) of
        true ->
            Mode = al_nth(2, al_at(R, 1)),
            (is_number(Mode) andalso ((Mode band 61440) =:= 32768) andalso (not ((Mode band 73) =:= 0)));
        false -> nil
    end.

%% First executable regular taskset among the trusted system bin directories, or nil.
% !caps: (!fs-ro !try)
% -spec qos_pin_tool() -> string() | nil.
qos_pin_tool() ->
    case al_truthy(qos_exec_file_p("/usr/bin/taskset")) of
        true -> "/usr/bin/taskset";
        false -> case al_truthy(qos_exec_file_p("/bin/taskset")) of
            true -> "/bin/taskset";
            false -> case al_truthy(qos_exec_file_p("/usr/local/bin/taskset")) of
                true -> "/usr/local/bin/taskset";
                false -> nil
            end
        end
    end.

%% True when every element of xs is a member of allowed.
% local
% -spec qos_all_member(list(integer()), list(integer())) -> boolean().
qos_all_member(Xs, Allowed) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case al_null(member(al_car(Xs), Allowed)) of
            true -> nil;
            false -> qos_all_member(al_cdr(Xs), Allowed)
        end
    end.

%% Restrict one OS thread to cpus (sched_setaffinity via taskset), verifying the canonical (sorted,
%% deduplicated) set through procfs. Errors: :empty_cpu_set, :affinity_unavailable,
%% :cpu_not_allowed (outside the container cpuset), :no_such_thread, :pin_tool_missing,
%% :pin_denied, :pin_unverified.
% !caps: (!fs-ro !exec !try)
% -spec qos_set_thread_affinity(integer(), list(integer())) -> result:result(list(integer()), atom()).
qos_set_thread_affinity(Tid, Cpus0) ->
    Cpus = qos_cpu_set(Cpus0),
    case (Cpus =:= nil orelse Cpus =:= []) of
        true -> result:err(':empty_cpu_set');
        false ->
            case qos_get_affinity() of
                _ -> result:err(e);
                _ -> case (not al_truthy(qos_all_member(Cpus, allowed))) of
                    true -> result:err(':cpu_not_allowed');
                    false -> case al_truthy(result:err_p(qos_thread_affinity(Tid))) of
                        true -> result:err(':no_such_thread');
                        false -> Tool = qos_pin_tool(),
                        case (Tool =:= nil orelse Tool =:= []) of
                            true -> result:err(':pin_tool_missing');
                            false ->
                                Ex = sys_exec([Tool, "-p", "-c", qos_format_cpu_list(Cpus), al_str(Tid)], ""),
                                case (not (al_nth(0, Ex) =:= 0)) of
                                    true ->
                                        case al_truthy(result:err_p(qos_thread_affinity(Tid))) of
                                            true -> result:err(':no_such_thread');
                                            false -> result:err(':pin_denied')
                                        end;
                                    false ->
                                        case qos_thread_affinity(Tid) of
                                            _ -> case (now =:= Cpus) of
                                                true -> result:ok(now);
                                                false -> result:err(':pin_unverified')
                                            end;
                                            _ -> result:err(e);
                                            _ -> nil
                                        end
                                end
                        end
                    end
                end;
                _ -> nil
            end
    end.

%% Pin one OS thread (an ACR worker) to a single CPU.
% !caps: (!fs-ro !exec !try)
% -spec qos_pin_worker(integer(), integer()) -> result:result(integer(), atom()).
qos_pin_worker(Tid, Cpu) ->
    case qos_set_thread_affinity(Tid, [Cpu]) of
        _ -> result:ok(Cpu);
        _ -> result:err(e);
        _ -> nil
    end.

%% Best-effort restore of saved (tid . original-cpus) affinities after a partial pin failure.
% local
% !caps: (!fs-ro !exec !try)
% -spec qos_pin_rollback(list({integer(), list(integer())})) -> boolean().
qos_pin_rollback(Saved) ->
    case (Saved =:= nil orelse Saved =:= []) of
        true -> true;
        false ->
            qos_set_thread_affinity(al_car(al_car(Saved)), al_cdr(al_car(Saved))),
            qos_pin_rollback(al_cdr(Saved))
    end.

%% Pin each thread in tids round-robin over allowed CPUs. A thread that exits meanwhile is skipped;
%% any other error restores every thread already pinned to its original mask and is returned.
% local
% !caps: (!fs-ro !exec !try)
% -spec qos_pin_loop(list(integer()), list(integer()), list(integer()), list({integer(), integer()}), list({integer(), list(integer())})) -> result:result(list({integer(), integer()}), atom()).
qos_pin_loop(Tids, Cpus, All, Acc, Saved) ->
    case (Tids =:= nil orelse Tids =:= []) of
        true -> result:ok(lists:reverse(Acc));
        false ->
            Tid = al_car(Tids),
            Cpu = case (Cpus =:= nil orelse Cpus =:= []) of
                true -> al_car(All);
                false -> al_car(Cpus)
            end,
            Rest = case (Cpus =:= nil orelse Cpus =:= []) of
                true -> al_cdr(All);
                false -> al_cdr(Cpus)
            end,
            case qos_thread_affinity(Tid) of
                _ -> qos_pin_loop(al_cdr(Tids), Cpus, All, Acc, Saved);
                _ -> case qos_pin_worker(Tid, Cpu) of
                    _ -> qos_pin_loop(
                        al_cdr(Tids),
                        Rest,
                        All,
                        al_cons(al_cons(Tid, Cpu), Acc),
                        al_cons(al_cons(Tid, orig), Saved)
                    );
                    _ -> case (e =:= ':no_such_thread') of
                        true -> qos_pin_loop(al_cdr(Tids), Cpus, All, Acc, Saved);
                        false ->
                            qos_pin_rollback(al_cons(al_cons(Tid, orig), Saved)),
                            result:err(e)
                    end;
                    _ -> nil
                end;
                _ -> nil
            end
    end.

%% Remove one id from an ascending id list.
% local
% -spec qos_drop_id(list(integer()), integer(), list(integer())) -> list(integer()).
qos_drop_id(Xs, Id, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_car(Xs) =:= Id) of
            true -> qos_drop_id(al_cdr(Xs), Id, Acc);
            false -> qos_drop_id(al_cdr(Xs), Id, al_cons(al_car(Xs), Acc))
        end
    end.

%% Pin every non-main OS thread (ACR scheduler workers plus I/O helpers) to its own allowed CPU,
%% returning (tid . cpu) pairs; a failure leaves no thread partially pinned (see qos-pin-loop).
% !caps: (!fs-ro !exec !try)
% -spec qos_pin_workers() -> result:result(list({integer(), integer()}), atom()).
qos_pin_workers() ->
    case qos_get_affinity() of
        _ -> result:err(e);
        _ -> SelfLink = sys_readlink("/proc/self"),
        MainTid = case (SelfLink =:= nil orelse SelfLink =:= []) of
            true -> -1;
            false -> qos_parse_uint(SelfLink)
        end,
        All = qos_threads(),
        Tids = case (MainTid > 0) of
            true -> qos_drop_id(All, MainTid, nil);
            false -> case (All =:= nil orelse All =:= []) of
                true -> nil;
                false -> al_cdr(All)
            end
        end,
        case (All =:= nil orelse All =:= []) of
            true -> result:err(':no_such_thread');
            false -> qos_pin_loop(Tids, allowed, allowed, nil, nil)
        end;
        _ -> nil
    end.

%% Map any lane symbol onto :high, :normal, or :low (unknown lanes run as :normal).
% -spec qos_lane_norm(atom()) -> atom().
qos_lane_norm(Lane) ->
    case (Lane =:= ':high') of
        true -> ':high';
        false -> case (Lane =:= ':low') of
            true -> ':low';
            false -> ':normal'
        end
    end.

make_qostask(Id, Lane, Arg, ReplyTo, SubmitNs) -> #qostask{id = Id, lane = Lane, arg = Arg, reply_to = ReplyTo, submit_ns = SubmitNs}.
qostask_p(X) -> is_record(X, qostask).
qostask_id(#qostask{id = Val}) -> Val.
qostask_with_id(Rec, Val) -> Rec#qostask{id = Val}.
qostask_lane(#qostask{lane = Val}) -> Val.
qostask_with_lane(Rec, Val) -> Rec#qostask{lane = Val}.
qostask_arg(#qostask{arg = Val}) -> Val.
qostask_with_arg(Rec, Val) -> Rec#qostask{arg = Val}.
qostask_reply_to(#qostask{reply_to = Val}) -> Val.
qostask_with_reply_to(Rec, Val) -> Rec#qostask{reply_to = Val}.
qostask_submit_ns(#qostask{submit_ns = Val}) -> Val.
qostask_with_submit_ns(Rec, Val) -> Rec#qostask{submit_ns = Val}.

make_qosqueue(Front, Back, N) -> #qosqueue{front = Front, back = Back, n = N}.
qosqueue_p(X) -> is_record(X, qosqueue).
qosqueue_front(#qosqueue{front = Val}) -> Val.
qosqueue_with_front(Rec, Val) -> Rec#qosqueue{front = Val}.
qosqueue_back(#qosqueue{back = Val}) -> Val.
qosqueue_with_back(Rec, Val) -> Rec#qosqueue{back = Val}.
qosqueue_n(#qosqueue{n = Val}) -> Val.
qosqueue_with_n(Rec, Val) -> Rec#qosqueue{n = Val}.

make_qosst(Hi, Nm, Lo, Idle, Busy, Classes, Ctr, Streak, AgingNs, Burst, Cap, Seq, Abandoned) -> #qosst{hi = Hi, nm = Nm, lo = Lo, idle = Idle, busy = Busy, classes = Classes, ctr = Ctr, streak = Streak, aging_ns = AgingNs, burst = Burst, cap = Cap, seq = Seq, abandoned = Abandoned}.
qosst_p(X) -> is_record(X, qosst).
qosst_hi(#qosst{hi = Val}) -> Val.
qosst_with_hi(Rec, Val) -> Rec#qosst{hi = Val}.
qosst_nm(#qosst{nm = Val}) -> Val.
qosst_with_nm(Rec, Val) -> Rec#qosst{nm = Val}.
qosst_lo(#qosst{lo = Val}) -> Val.
qosst_with_lo(Rec, Val) -> Rec#qosst{lo = Val}.
qosst_idle(#qosst{idle = Val}) -> Val.
qosst_with_idle(Rec, Val) -> Rec#qosst{idle = Val}.
qosst_busy(#qosst{busy = Val}) -> Val.
qosst_with_busy(Rec, Val) -> Rec#qosst{busy = Val}.
qosst_classes(#qosst{classes = Val}) -> Val.
qosst_with_classes(Rec, Val) -> Rec#qosst{classes = Val}.
qosst_ctr(#qosst{ctr = Val}) -> Val.
qosst_with_ctr(Rec, Val) -> Rec#qosst{ctr = Val}.
qosst_streak(#qosst{streak = Val}) -> Val.
qosst_with_streak(Rec, Val) -> Rec#qosst{streak = Val}.
qosst_aging_ns(#qosst{aging_ns = Val}) -> Val.
qosst_with_aging_ns(Rec, Val) -> Rec#qosst{aging_ns = Val}.
qosst_burst(#qosst{burst = Val}) -> Val.
qosst_with_burst(Rec, Val) -> Rec#qosst{burst = Val}.
qosst_cap(#qosst{cap = Val}) -> Val.
qosst_with_cap(Rec, Val) -> Rec#qosst{cap = Val}.
qosst_seq(#qosst{seq = Val}) -> Val.
qosst_with_seq(Rec, Val) -> Rec#qosst{seq = Val}.
qosst_abandoned(#qosst{abandoned = Val}) -> Val.
qosst_with_abandoned(Rec, Val) -> Rec#qosst{abandoned = Val}.

%% Empty task queue.
% local
% -spec qos_q_empty() -> qosqueue(A, R).
qos_q_empty() ->
    make_qosqueue(nil, nil, 0).

%% Append a task at the back of a queue.
% local
% -spec qos_q_push(qosqueue(A, R), qostask(A, R)) -> qosqueue(A, R).
qos_q_push(Q, T0) ->
    make_qosqueue(qosqueue_front(Q), al_cons(T0, qosqueue_back(Q)), al_wrap((qosqueue_n(Q) + 1))).

%% Normalize a queue so a non-empty queue always has a non-empty front.
% local
% -spec qos_q_norm(qosqueue(A, R)) -> qosqueue(A, R).
qos_q_norm(Q) ->
    case (al_null(qosqueue_front(Q)) andalso (not al_null(qosqueue_back(Q)))) of
        true -> make_qosqueue(lists:reverse(qosqueue_back(Q)), nil, qosqueue_n(Q));
        false -> Q
    end.

%% Oldest queued task of a normalized queue, or nil (never reverses: callers persist qos-q-norm).
% local
% -spec qos_q_head(qosqueue(A, R)) -> qostask(A, R) | nil.
qos_q_head(Q) ->
    case al_null(qosqueue_front(Q)) of
        true -> nil;
        false -> al_car(qosqueue_front(Q))
    end.

%% Normalized queue without its oldest task.
% local
% -spec qos_q_pop(qosqueue(A, R)) -> qosqueue(A, R).
qos_q_pop(Q) ->
    Q1 = qos_q_norm(Q),
    case al_null(qosqueue_front(Q1)) of
        true -> Q1;
        false -> qos_q_norm(make_qosqueue(al_cdr(qosqueue_front(Q1)), qosqueue_back(Q1), al_wrap((qosqueue_n(Q1) - 1))))
    end.

%% Remove the first task with id from a list, returning (pair found-task remaining-list).
%% Clamp millisecond durations so multiplying by 1_000_000 ns never wraps i64.
% local
% -spec qos_bounded_ms(integer()) -> integer().
qos_bounded_ms(Ms) ->
    case (Ms =< 0) of
        true -> 0;
        false -> case (Ms > 1000000000) of
            true -> 1000000000;
            false -> Ms
        end
    end.

%% Remove the task with id owned by owner (when owner is non-nil) from xs.
% local
% -spec qos_take_id_for(list(qostask(A, R)), integer(), pid() | nil, list(qostask(A, R))) -> {qostask(A, R) | nil, list(qostask(A, R))}.
qos_take_id_for(Xs, Id, Owner, Pre) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons(nil, lists:reverse(Pre));
        false -> case ((qostask_id(al_car(Xs)) =:= Id) andalso
            ((Owner =:= nil orelse Owner =:= []) orelse (qostask_reply_to(al_car(Xs)) =:= Owner))) of
            true -> al_cons(al_car(Xs), (lists:reverse(Pre) ++ al_cdr(Xs)));
            false -> qos_take_id_for(al_cdr(Xs), Id, Owner, al_cons(al_car(Xs), Pre))
        end
    end.

%% Remove the task with id owned by owner (when non-nil) from a queue, returning (pair found-task new-queue).
% local
% -spec qos_q_remove_for(qosqueue(A, R), integer(), pid() | nil) -> {qostask(A, R) | nil, qosqueue(A, R)}.
qos_q_remove_for(Q, Id, Owner) ->
    All = (qosqueue_front(Q) ++ lists:reverse(qosqueue_back(Q))),
    Hit = qos_take_id_for(All, Id, Owner, nil),
    case al_null(al_car(Hit)) of
        true -> al_cons(nil, Q);
        false -> al_cons(al_car(Hit), make_qosqueue(al_cdr(Hit), nil, al_wrap((qosqueue_n(Q) - 1))))
    end.

%% Add delta to one named counter.
% local
% -spec qos_bump(#{string() => integer()}, string(), integer()) -> #{string() => integer()}.
qos_bump(Ctr, K, Delta) ->
    al_put(Ctr, K, al_wrap((al_map_get_or(Ctr, K, 0) + Delta))).

%% Raise one named counter to at least v.
% local
% -spec qos_raise(#{string() => integer()}, string(), integer()) -> #{string() => integer()}.
qos_raise(Ctr, K, V) ->
    case (V > al_map_get_or(Ctr, K, 0)) of
        true -> al_put(Ctr, K, V);
        false -> Ctr
    end.

%% Short lane label used in counter keys.
% local
% -spec qos_lane_key(atom()) -> string().
qos_lane_key(Lane) ->
    case (Lane =:= ':high') of
        true -> "high";
        false -> case (Lane =:= ':low') of
            true -> "low";
            false -> "normal"
        end
    end.

%% Queue of one lane.
% local
% -spec qos_st_queue(qosst(A, R), atom()) -> qosqueue(A, R).
qos_st_queue(St, Lane) ->
    case (Lane =:= ':high') of
        true -> qosst_hi(St);
        false -> case (Lane =:= ':low') of
            true -> qosst_lo(St);
            false -> qosst_nm(St)
        end
    end.

%% Replace all three lane queues.
% local
% -spec qos_st_set_queues(qosst(A, R), qosqueue(A, R), qosqueue(A, R), qosqueue(A, R)) -> qosst(A, R).
qos_st_set_queues(St, Hi, Nm, Lo) ->
    make_qosst(
        Hi,
        Nm,
        Lo,
        qosst_idle(St),
        qosst_busy(St),
        qosst_classes(St),
        qosst_ctr(St),
        qosst_streak(St),
        qosst_aging_ns(St),
        qosst_burst(St),
        qosst_cap(St),
        qosst_seq(St),
        qosst_abandoned(St)
    ).

%% Replace the queue of one lane.
% local
% -spec qos_st_set_queue(qosst(A, R), atom(), qosqueue(A, R)) -> qosst(A, R).
qos_st_set_queue(St, Lane, Q) ->
    qos_st_set_queues(
        St,
        case (Lane =:= ':high') of
            true -> Q;
            false -> qosst_hi(St)
        end,
        case (Lane =:= ':normal') of
            true -> Q;
            false -> qosst_nm(St)
        end,
        case (Lane =:= ':low') of
            true -> Q;
            false -> qosst_lo(St)
        end
    ).

%% Persist normalized lane queues, so peeking a head never re-reverses a backlog (amortized O(1)).
% local
% -spec qos_st_norm(qosst(A, R)) -> qosst(A, R).
qos_st_norm(St) ->
    qos_st_set_queues(St, qos_q_norm(qosst_hi(St)), qos_q_norm(qosst_nm(St)), qos_q_norm(qosst_lo(St))).

%% Replace the worker bookkeeping maps.
% local
% -spec qos_st_set_workers(qosst(A, R), #{atom() => list(pid())}, #{pid() => qostask(A, R)}, #{pid() => atom()}) -> qosst(A, R).
qos_st_set_workers(St, Idle, Busy, Classes) ->
    make_qosst(
        qosst_hi(St),
        qosst_nm(St),
        qosst_lo(St),
        Idle,
        Busy,
        Classes,
        qosst_ctr(St),
        qosst_streak(St),
        qosst_aging_ns(St),
        qosst_burst(St),
        qosst_cap(St),
        qosst_seq(St),
        qosst_abandoned(St)
    ).

%% Replace the counters and streak.
% local
% -spec qos_st_set_ctr(qosst(A, R), #{string() => integer()}, integer()) -> qosst(A, R).
qos_st_set_ctr(St, Ctr, Streak) ->
    make_qosst(
        qosst_hi(St),
        qosst_nm(St),
        qosst_lo(St),
        qosst_idle(St),
        qosst_busy(St),
        qosst_classes(St),
        Ctr,
        Streak,
        qosst_aging_ns(St),
        qosst_burst(St),
        qosst_cap(St),
        qosst_seq(St),
        qosst_abandoned(St)
    ).

%% Replace the last assigned id and the abandoned set.
% local
% -spec qos_st_set_ids(qosst(A, R), integer(), #{integer() => boolean()}) -> qosst(A, R).
qos_st_set_ids(St, Seq, Abandoned) ->
    make_qosst(
        qosst_hi(St),
        qosst_nm(St),
        qosst_lo(St),
        qosst_idle(St),
        qosst_busy(St),
        qosst_classes(St),
        qosst_ctr(St),
        qosst_streak(St),
        qosst_aging_ns(St),
        qosst_burst(St),
        qosst_cap(St),
        Seq,
        Abandoned
    ).

%% Bump one counter, keeping the streak.
% local
% -spec qos_st_bump(qosst(A, R), string()) -> qosst(A, R).
qos_st_bump(St, K) ->
    qos_st_set_ctr(St, qos_bump(qosst_ctr(St), K, 1), qosst_streak(St)).

%% Idle worker list of one class.
% local
% -spec qos_idle_of(qosst(A, R), atom()) -> list(pid()).
qos_idle_of(St, Cls) ->
    al_map_get_or(qosst_idle(St), Cls, nil).

%% Wait of a normalized queue head at now (clamped at 0, so a stamp ahead of the dispatcher's clock
%% never reads as empty), or -1 strictly for an empty queue.
% local
% -spec qos_head_wait(qosqueue(A, R), integer()) -> integer().
qos_head_wait(Q, Now) ->
    H = qos_q_head(Q),
    case (H =:= nil orelse H =:= []) of
        true -> -1;
        false ->
            W = al_wrap((Now - qostask_submit_ns(H))),
            case (W < 0) of
                true -> 0;
                false -> W
            end
    end.

%% The dispatcher's own pid, stamped on terminal replies (only ever called inside the dispatcher).
% local
% !caps: !actors
% -spec qos_me() -> pid().
qos_me() ->
    self().

%% Terminal failure reply for task tk.
% local
% !caps: (!actors !try)
% -spec qos_send_failed(qostask(A, R)) -> boolean().
qos_send_failed(Tk) ->
    qos_send(qostask_reply_to(Tk), {qosfailed, qos_me(), qostask_id(Tk), qostask_lane(Tk)}).

%% Choose the lane a general worker serves next (weighted round-robin with aging) from a state
%% whose queues are normalized. While :high work waits it wins, except that after `burst`
%% consecutive higher-lane picks with lower work waiting the oldest lower head is served (:burst),
%% so :high keeps its latency yet :normal/:low get at least 1/(burst+1) of dispatches. Without :high
%% work, :normal wins over :low unless the :low head has waited aging-ns (then they alternate 1:1,
%% :aged) or the burst share is due. Returns (pair lane reason) with reason :aged, :burst, or
%% :strict, or a nil lane when every queue is empty.
% local
% -spec qos_pick_lane(qosst(A, R), integer()) -> {atom() | nil, atom()}.
qos_pick_lane(St, Now) ->
    Wh = qos_head_wait(qosst_hi(St), Now),
    Wn = qos_head_wait(qosst_nm(St), Now),
    Wl = qos_head_wait(qosst_lo(St), Now),
    Share = (qosst_streak(St) >= qosst_burst(St)),
    Lower = case ((Wl >= 0) andalso (Wl >= Wn)) of
        true -> ':low';
        false -> case (Wn >= 0) of
            true -> ':normal';
            false -> nil
        end
    end,
    case (Wh >= 0) of
        true -> case (al_truthy(Share) andalso (not (Lower =:= nil orelse Lower =:= []))) of
            true -> al_cons(Lower, ':burst');
            false -> al_cons(':high', ':strict')
        end;
        false -> case ((Wn >= 0) andalso (Wl >= 0)) of
            true -> case ((Wl >= qosst_aging_ns(St)) andalso (qosst_streak(St) >= 1)) of
                true -> al_cons(':low', ':aged');
                false -> case al_truthy(Share) of
                    true -> al_cons(':low', ':burst');
                    false -> al_cons(':normal', ':strict')
                end
            end;
            false -> case (Wn >= 0) of
                true -> al_cons(':normal', ':strict');
                false -> case (Wl >= 0) of
                    true -> al_cons(':low', ':strict');
                    false -> al_cons(nil, ':strict')
                end
            end
        end
    end.

%% Hand task to worker w, recording it busy and updating wait counters. A task the runtime cannot
%% forward (its argument nested past the wire depth limit) fails alone with QosFailed (counter
%% "undeliverable") and w is offered the next task, so the dispatcher itself never dies of it.
% local
% !caps: (!io !actors !try)
% -spec qos_dispatch(qosst(A, R), pid(), qostask(A, R), integer()) -> qosst(A, R).
qos_dispatch(St, W, Task, Now) ->
    case (not al_truthy(qos_send(W, {qosrun, Task}))) of
        true ->
            qos_send_failed(Task),
            qos_assign(qos_st_bump(St, "undeliverable"), W, al_map_get_or(qosst_classes(St), W, ':any'));
        false ->
            Lane = qostask_lane(Task),
            K = qos_lane_key(Lane),
            Ctr = qos_raise(
                qos_bump(qosst_ctr(St), ("dispatched." ++ K), 1),
                ("maxwait_us." ++ K),
                al_wrap(al_div(al_wrap((Now - qostask_submit_ns(Task))), 1000))
            ),
            qos_st_set_workers(
                qos_st_set_ctr(St, Ctr, qosst_streak(St)),
                qosst_idle(St),
                al_put(qosst_busy(St), W, Task),
                qosst_classes(St)
            )
    end.

%% Park an idle worker of class cls on its idle list.
% local
% -spec qos_park_idle(qosst(A, R), pid(), atom()) -> qosst(A, R).
qos_park_idle(St, W, Cls) ->
    Idle = qosst_idle(St),
    qos_st_set_workers(
        St,
        al_put(Idle, Cls, al_cons(W, al_map_get_or(Idle, Cls, nil))),
        maps:remove(W, qosst_busy(St)),
        qosst_classes(St)
    ).

%% Give an idle worker of class cls its next task, or park it on the idle list for its class.
% local
% !caps: (!io !actors !try)
% -spec qos_assign(qosst(A, R), pid(), atom()) -> qosst(A, R).
qos_assign(St0, W, Cls) ->
    St = qos_st_norm(St0),
    Now = sys_time_ns(),
    Pick = case (Cls =:= ':any') of
        true -> qos_pick_lane(St, Now);
        false -> al_cons(Cls, ':strict')
    end,
    Lane0 = al_car(Pick),
    case (Lane0 =:= nil orelse Lane0 =:= []) of
        true -> qos_park_idle(St, W, Cls);
        false ->
            Lane = qos_lane_norm(Lane0),
            Q = qos_st_queue(St, Lane),
            Task = qos_q_head(Q),
            case (Task =:= nil orelse Task =:= []) of
                true -> qos_park_idle(St, W, Cls);
                false ->
                    St1 = qos_st_set_queue(St, Lane, qos_q_pop(Q)),
                    Others = case (Lane =:= ':high') of
                        true -> al_wrap((qosqueue_n(qosst_nm(St1)) + qosqueue_n(qosst_lo(St1))));
                        false -> case (Lane =:= ':normal') of
                            true -> qosqueue_n(qosst_lo(St1));
                            false -> 0
                        end
                    end,
                    Reason = al_cdr(Pick),
                    Streak = case (not (Cls =:= ':any')) of
                        true -> qosst_streak(St1);
                        false -> case ((Reason =:= ':strict') andalso (Others > 0)) of
                            true -> al_wrap((qosst_streak(St1) + 1));
                            false -> 0
                        end
                    end,
                    Ctr0 = qosst_ctr(St1),
                    Ctr = case (Reason =:= ':aged') of
                        true -> qos_bump(Ctr0, "aged", 1);
                        false -> case (Reason =:= ':burst') of
                            true -> qos_bump(Ctr0, "burst", 1);
                            false -> Ctr0
                        end
                    end,
                    qos_dispatch(qos_st_set_ctr(St1, Ctr, Streak), W, Task, Now)
            end
    end.

%% Re-offer queued work to each worker in ws (each is parked again when nothing suits it).
% local
% !caps: (!io !actors !try)
% -spec qos_assign_all(qosst(A, R), list(pid()), atom()) -> qosst(A, R).
qos_assign_all(St, Ws, Cls) ->
    case (Ws =:= nil orelse Ws =:= []) of
        true -> St;
        false -> qos_assign_all(qos_assign(St, al_car(Ws), Cls), al_cdr(Ws), Cls)
    end.

%% Re-offer queued work to every idle worker of the given classes, in order.
% local
% !caps: (!io !actors !try)
% -spec qos_pump_classes(qosst(A, R), list(atom())) -> qosst(A, R).
qos_pump_classes(St, Cs) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> St;
        false ->
            Cls = al_car(Cs),
            Ws = qos_idle_of(St, Cls),
            St1 = qos_st_set_workers(St, al_put(qosst_idle(St), Cls, nil), qosst_busy(St), qosst_classes(St)),
            qos_pump_classes(qos_assign_all(St1, Ws, Cls), al_cdr(Cs))
    end.

%% Dispatch queued work onto idle eligible workers (dedicated lanes first, then general workers);
%% run after a task changes lane so an idle reserved worker picks it up at once.
% local
% !caps: (!io !actors !try)
% -spec qos_pump(qosst(A, R)) -> qosst(A, R).
qos_pump(St) ->
    qos_pump_classes(St, [':high', ':normal', ':low', ':any']).

%% Lane worker loop: run worker-fn on each task and report the result (and the observed wait) to
%% the dispatcher, which relays the single terminal reply to the submitter.
% local
% !caps: (!io !actors !e)
% -spec qos_worker_loop(pid(), fun((A) -> R)) -> atom().
qos_worker_loop(Sched, WorkerFn) ->
    Me = self(),
    receive
        {qosrun, Task} -> T0 = sys_time_ns(),
        V = WorkerFn(qostask_arg(Task)),
        T1 = sys_time_ns(),
        (Sched ! {qosresult, Me, qostask_id(Task), V, al_wrap((T0 - qostask_submit_ns(Task))), al_wrap((T1 - T0))}),
        qos_worker_loop(Sched, WorkerFn);
        _ -> qos_worker_loop(Sched, WorkerFn)
    end.

%% Spawn one worker linked to the exit-trapping dispatcher.
% local
% !caps: (!io !actors !e)
% -spec qos_spawn_worker(pid(), fun((A) -> R)) -> pid().
qos_spawn_worker(Sched, WorkerFn) ->
    W = spawn(fun() -> al_apply(fun() -> qos_worker_loop(Sched, WorkerFn) end, nil) end),
    acr_supervisor:link(W),
    W.

%% Spawn n workers of class cls, registering each and offering it queued work.
% local
% !caps: (!io !actors !try !e)
% -spec qos_add_workers(qosst(A, R), pid(), fun((A) -> R), atom(), integer()) -> qosst(A, R).
qos_add_workers(St, Sched, WorkerFn, Cls, N) ->
    case (N =< 0) of
        true -> St;
        false ->
            W = qos_spawn_worker(Sched, WorkerFn),
            St1 = qos_st_set_workers(St, qosst_idle(St), qosst_busy(St), al_put(qosst_classes(St), W, Cls)),
            qos_add_workers(qos_assign(St1, W, Cls), Sched, WorkerFn, Cls, al_wrap((N - 1)))
    end.

%% Pick an idle worker able to run a task of lane: a dedicated lane worker first, then a general one.
%% Returns (pair class-or-nil worker-list).
% local
% -spec qos_find_idle(qosst(A, R), atom()) -> {atom() | nil, list(pid())}.
qos_find_idle(St, Lane) ->
    Ded = qos_idle_of(St, Lane),
    case (not (Ded =:= nil orelse Ded =:= [])) of
        true -> al_cons(Lane, Ded);
        false ->
            Gen = qos_idle_of(St, ':any'),
            case (Gen =:= nil orelse Gen =:= []) of
                true -> [nil];
                false -> al_cons(':any', Gen)
            end
    end.

%% Admit one submitted task under the next id: acknowledge the submitter (QosSubmitted), then
%% dispatch it to a suitable idle worker, append it to its lane queue, or reject it with QosFailed
%% (counter "rejected") when that queue already holds `cap` tasks. A submit stamp ahead of the
%% dispatcher's clock is clamped to now, so reported waits are never negative.
% local
% !caps: (!io !actors !try)
% -spec qos_admit(qosst(A, R), integer(), qostask(A, R)) -> qosst(A, R).
qos_admit(St0, Ref, Task0) ->
    Now = sys_time_ns(),
    Task = case (qostask_submit_ns(Task0) > Now) of
        true ->
            make_qostask(
                qostask_id(Task0),
                qostask_lane(Task0),
                qostask_arg(Task0),
                qostask_reply_to(Task0),
                Now
            );
        false -> Task0
    end,
    Lane = qostask_lane(Task),
    Id = qostask_id(Task),
    From = qostask_reply_to(Task),
    St = qos_st_set_ids(qos_st_bump(St0, ("submitted." ++ qos_lane_key(Lane))), Id, qosst_abandoned(St0)),
    Hit = qos_find_idle(St, Lane),
    Cls = al_car(Hit),
    case ((Cls =:= nil orelse Cls =:= []) andalso (qosqueue_n(qos_st_queue(St, Lane)) >= qosst_cap(St))) of
        true -> qos_send(From, {qossubmitted, Ref, Id, nil}),
        qos_send_failed(Task),
        qos_st_bump(St, "rejected");
        false -> case (Cls =:= nil orelse Cls =:= []) of
            true -> qos_send(From, {qossubmitted, Ref, Id, true}),
            qos_st_set_queue(St, Lane, qos_q_push(qos_st_queue(St, Lane), Task));
            false -> qos_send(From, {qossubmitted, Ref, Id, true}),
            Ws = al_cdr(Hit),
            St2 = qos_st_set_workers(St, al_put(qosst_idle(St), Cls, al_cdr(Ws)), qosst_busy(St), qosst_classes(St)),
            qos_dispatch(St2, al_car(Ws), Task, sys_time_ns())
        end
    end.

%% Remove a queued task by id owned by owner (when non-nil) from whichever lane holds it.
% local
% -spec qos_remove_any_for(qosst(A, R), integer(), pid() | nil) -> {qostask(A, R) | nil, qosst(A, R)}.
qos_remove_any_for(St, Id, Owner) ->
    H = qos_q_remove_for(qosst_hi(St), Id, Owner),
    case (not al_null(al_car(H))) of
        true -> al_cons(al_car(H), qos_st_set_queue(St, ':high', al_cdr(H)));
        false ->
            N = qos_q_remove_for(qosst_nm(St), Id, Owner),
            case (not al_null(al_car(N))) of
                true -> al_cons(al_car(N), qos_st_set_queue(St, ':normal', al_cdr(N)));
                false ->
                    L = qos_q_remove_for(qosst_lo(St), Id, Owner),
                    case (not al_null(al_car(L))) of
                        true -> al_cons(al_car(L), qos_st_set_queue(St, ':low', al_cdr(L)));
                        false -> al_cons(nil, St)
                    end
            end
    end.

%% Move a queued task owned by from (its submitter, like a cancel) to another lane, keeping its submit
%% stamp and honoring the target lane cap; (pair outcome new-state) with outcome :moved, :same,
%% :capped, or :missing (also for another actor's task, so ids cannot be hijacked).
% local
% -spec qos_reprio(qosst(A, R), integer(), atom(), pid()) -> {atom(), qosst(A, R)}.
qos_reprio(St, Id, Lane, From) ->
    Rm = qos_remove_any_for(St, Id, From),
    Found = al_car(Rm),
    case (Found =:= nil orelse Found =:= []) of
        true -> al_cons(':missing', St);
        false -> case (qostask_lane(Found) =:= Lane) of
            true -> al_cons(':same', St);
            false -> case (qosqueue_n(qos_st_queue(St, Lane)) >= qosst_cap(St)) of
                true -> al_cons(':capped', qos_st_bump(St, "reprio_rejected"));
                false -> St1 = qos_st_bump(al_cdr(Rm), "reprioritized"),
                Moved = make_qostask(
                    qostask_id(Found),
                    Lane,
                    qostask_arg(Found),
                    qostask_reply_to(Found),
                    qostask_submit_ns(Found)
                ),
                al_cons(':moved', qos_st_set_queue(St1, Lane, qos_q_push(qos_st_queue(St1, Lane), Moved)))
            end
        end
    end.

%% True when some busy worker in ws runs the task with id owned by owner.
% local
% -spec qos_busy_id_for_p(list(pid()), #{pid() => qostask(A, R)}, integer(), pid()) -> boolean().
qos_busy_id_for_p(Ws, Busy, Id, Owner) ->
    case (Ws =:= nil orelse Ws =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            Tsk = maps:get(al_car(Ws), Busy, nil),
            ((qostask_id(Tsk) =:= Id) andalso (qostask_reply_to(Tsk) =:= Owner))
        end) of
            true -> true;
            false -> qos_busy_id_for_p(al_cdr(Ws), Busy, Id, Owner)
        end
    end.

%% Count all idle workers across classes.
% local
% -spec qos_idle_count(#{atom() => list(pid())}) -> integer().
qos_idle_count(Idle) ->
    al_wrap((al_wrap((al_len(al_map_get_or(Idle, ':any', nil)) + al_len(al_map_get_or(Idle, ':high', nil)))) + al_wrap((al_len(al_map_get_or(Idle, ':normal', nil)) + al_len(al_map_get_or(Idle, ':low', nil)))))).

%% Telemetry snapshot of the dispatcher state.
% local
% -spec qos_snapshot(qosst(A, R)) -> qosstats().
qos_snapshot(St) ->
    al_put(al_put(al_put(al_put(al_put(al_put(al_put(qosst_ctr(St), "queued.high", qosqueue_n(qosst_hi(St))), "queued.normal", qosqueue_n(qosst_nm(St))), "queued.low", qosqueue_n(qosst_lo(St))), "workers", al_len(qosst_classes(St))), "idle", qos_idle_count(qosst_idle(St))), "abandoned", al_len(qosst_abandoned(St))), "cap", qosst_cap(St)).

%% Reply QosFailed to every task in a list.
% local
% !caps: (!actors !try)
% -spec qos_fail_list(list(qostask(A, R))) -> boolean().
qos_fail_list(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false ->
            qos_send_failed(al_car(Xs)),
            qos_fail_list(al_cdr(Xs))
    end.

%% Fail every queued task of a queue.
% local
% !caps: (!actors !try)
% -spec qos_fail_queue(qosqueue(A, R)) -> boolean().
qos_fail_queue(Q) ->
    qos_fail_list(qosqueue_front(Q)),
    qos_fail_list(lists:reverse(qosqueue_back(Q))).

%% Remove one pid from a worker list.
% local
% -spec qos_remove_pid(list(pid()), pid(), list(pid())) -> list(pid()).
qos_remove_pid(Ws, W, Acc) ->
    case (Ws =:= nil orelse Ws =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_car(Ws) =:= W) of
            true -> qos_remove_pid(al_cdr(Ws), W, Acc);
            false -> qos_remove_pid(al_cdr(Ws), W, al_cons(al_car(Ws), Acc))
        end
    end.

%% Complete the task worker w reported: relay QosDone to its submitter unless the caller abandoned
%% it, count it done, and mark w no longer busy. A stale or duplicate report changes nothing.
% local
% !caps: (!actors !try)
% -spec qos_complete(qosst(A, R), pid(), integer(), R, integer(), integer()) -> {boolean(), qosst(A, R)}.
qos_complete(St, W, Id, V, Wait, Run) ->
    Busy = qosst_busy(St),
    case (maps:is_key(W, Busy) andalso (qostask_id(maps:get(W, Busy, nil)) =:= Id)) of
        true ->
            Tk = maps:get(W, Busy, nil),
            Abd = qosst_abandoned(St),
            Lane = qostask_lane(Tk),
            case maps:is_key(Id, Abd) of
                true -> nil;
                false -> qos_send(qostask_reply_to(Tk), {qosdone, qos_me(), Id, Lane, V, Wait, Run})
            end,
            al_cons(true, qos_st_set_ids(
    qos_st_set_workers(
        qos_st_bump(St, ("done." ++ qos_lane_key(Lane))),
        qosst_idle(St),
        maps:remove(W, Busy),
        qosst_classes(St)
    ),
    qosst_seq(St),
    maps:remove(Id, Abd)
));
        false -> al_cons(nil, St)
    end.

%% Fail the task held by a dead (or abandoned-at-stop) worker w: QosFailed unless its caller already
%% gave up, counted "failed"; w is no longer busy.
% local
% !caps: (!actors !try)
% -spec qos_fail_busy(qosst(A, R), pid()) -> qosst(A, R).
qos_fail_busy(St, W) ->
    Busy = qosst_busy(St),
    case maps:is_key(W, Busy) of
        true ->
            Tk = maps:get(W, Busy, nil),
            Id = qostask_id(Tk),
            Abd = qosst_abandoned(St),
            case maps:is_key(Id, Abd) of
                true -> nil;
                false -> qos_send_failed(Tk)
            end,
            qos_st_set_ids(
                qos_st_set_workers(
                    qos_st_bump(St, "failed"),
                    qosst_idle(St),
                    maps:remove(W, Busy),
                    qosst_classes(St)
                ),
                qosst_seq(St),
                maps:remove(Id, Abd)
            );
        false -> St
    end.

%% Forget a dead worker: drop it from its idle list and the class map.
% local
% -spec qos_forget_worker(qosst(A, R), pid()) -> qosst(A, R).
qos_forget_worker(St, W) ->
    Cls = al_map_get_or(qosst_classes(St), W, ':any'),
    Idle = qosst_idle(St),
    qos_st_set_workers(
        St,
        al_put(Idle, Cls, qos_remove_pid(al_map_get_or(Idle, Cls, nil), W, nil)),
        qosst_busy(St),
        maps:remove(W, qosst_classes(St))
    ).

%% Fail the tasks of every worker in ws.
% local
% !caps: (!actors !try)
% -spec qos_fail_all_busy(qosst(A, R), list(pid())) -> qosst(A, R).
qos_fail_all_busy(St, Ws) ->
    case (Ws =:= nil orelse Ws =:= []) of
        true -> St;
        false -> qos_fail_all_busy(qos_fail_busy(St, al_car(Ws)), al_cdr(Ws))
    end.

%% Send an untrappable kill to every worker (they stay linked, so each death is reported back).
% local
% !caps: !actors
% -spec qos_kill_all(list(pid())) -> boolean().
qos_kill_all(Ws) ->
    case (Ws =:= nil orelse Ws =:= []) of
        true -> true;
        false ->
            acr_supervisor:exit_actor(al_car(Ws), kill),
            qos_kill_all(al_cdr(Ws))
    end.

%% Answer a cancel from a qos-call that timed out: only the task's submitter (reply-to == from)
%% may cancel it; a queued task is dropped silently (:removed), an in-flight task is marked so its
%% result is discarded (:abandoned), anything else is :gone.
% local
% !caps: (!actors !try)
% -spec qos_on_cancel(qosst(A, R), integer(), integer(), pid()) -> qosst(A, R).
qos_on_cancel(St, Ref, Id, From) ->
    Rm = qos_remove_any_for(St, Id, From),
    case (not al_null(al_car(Rm))) of
        true -> qos_send(From, {qoscancelack, Ref, ':removed'}),
        qos_st_bump(al_cdr(Rm), "canceled");
        false -> case al_truthy(qos_busy_id_for_p(maps:keys(qosst_busy(St)), qosst_busy(St), Id, From)) of
            true -> qos_send(From, {qoscancelack, Ref, ':abandoned'}),
            qos_st_set_ids(St, qosst_seq(St), al_put(qosst_abandoned(St), Id, true));
            false -> qos_send(From, {qoscancelack, Ref, ':gone'}),
            St
        end
    end.

%% After stop: reject every message already queued (submits get QosSubmitted nil plus QosFailed,
%% controls get negative acks), collecting extra stop requesters; ends when the mailbox is empty.
% local
% !caps: (!io !actors !try)
% -spec qos_stop_drain(qosst(A, R), list({integer(), pid()})) -> list({integer(), pid()}).
qos_stop_drain(St, Stoppers) ->
    receive
        {qossubmit, Ref, Lane, _, From, _} -> Id = al_wrap((qosst_seq(St) + 1)),
        qos_send(From, {qossubmitted, Ref, Id, nil}),
        qos_send(From, {qosfailed, qos_me(), Id, qos_lane_norm(Lane)}),
        qos_stop_drain(qos_st_set_ids(St, Id, qosst_abandoned(St)), Stoppers);
        {qossetprio, Ref_1, _, _, From_1} -> qos_send(From_1, {qosprioack, Ref_1, nil}),
        qos_stop_drain(St, Stoppers);
        {qoscancel, Ref_2, _, From_2} -> qos_send(From_2, {qoscancelack, Ref_2, ':gone'}),
        qos_stop_drain(St, Stoppers);
        {qosaddlane, Ref_3, _, _, From_3} -> qos_send(From_3, {qoslaneack, Ref_3, -1}),
        qos_stop_drain(St, Stoppers);
        {qosstatsreq, Ref_4, From_4} -> qos_send(From_4, {qosstatsack, Ref_4, qos_snapshot(St)}),
        qos_stop_drain(St, Stoppers);
        {qosschedstop, Ref_5, From_5} -> qos_stop_drain(St, al_cons(al_cons(Ref_5, From_5), Stoppers));
        _ -> qos_stop_drain(St, Stoppers)
    after 0 ->
        Stoppers
    end.

%% Acknowledge every stop requester with whether all workers were confirmed dead.
% local
% !caps: (!actors !try)
% -spec qos_ack_stoppers(list({integer(), pid()}), boolean()) -> boolean().
qos_ack_stoppers(Xs, Clean) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false ->
            qos_send(al_cdr(al_car(Xs)), {qosstopack, al_car(al_car(Xs)), Clean}),
            qos_ack_stoppers(al_cdr(Xs), Clean)
    end.

%% Wait (until deadline-ns) for every killed worker's exit report, relaying results that raced the
%% kill, so each task gets exactly one terminal outcome; then drain the mailbox and acknowledge.
% local
% !caps: (!io !actors !try)
% -spec qos_stop_wait(qosst(A, R), integer(), list({integer(), pid()})) -> atom().
qos_stop_wait(St, Deadline, Stoppers) ->
    case (al_len(qosst_classes(St)) =:= 0) of
        true ->
            qos_ack_stoppers(qos_stop_drain(St, Stoppers), true),
            stopped;
        false ->
            Left = al_wrap(al_div(al_wrap((Deadline - sys_time_ns())), 1000000)),
            receive
                {qosresult, W, Id, V, Wait, Run} -> qos_stop_wait(al_cdr(qos_complete(St, W, Id, V, Wait, Run)), Deadline, Stoppers);
                [exit, Dead, _] ->
                    case (is_pid(Dead) andalso maps:is_key(Dead, qosst_classes(St))) of
                        true -> qos_stop_wait(qos_forget_worker(qos_fail_busy(St, Dead), Dead), Deadline, Stoppers);
                        false -> error(invalid_message)
                    end;
                {qosschedstop, Ref, From} -> qos_stop_wait(St, Deadline, al_cons(al_cons(Ref, From), Stoppers))
            after case (Left < 0) of
    true -> 0;
    false -> Left
end ->
                St1 = qos_fail_all_busy(St, maps:keys(qosst_busy(St))),
                qos_ack_stoppers(qos_stop_drain(St1, Stoppers), nil),
                stopped
            end
    end.

%% Begin stop: fail every queued task, kill every worker, and wait up to 5 s for their exits.
% local
% !caps: (!io !actors !try)
% -spec qos_stop_begin(qosst(A, R), integer(), pid()) -> atom().
qos_stop_begin(St, Ref, From) ->
    qos_fail_queue(qosst_hi(St)),
    qos_fail_queue(qosst_nm(St)),
    qos_fail_queue(qosst_lo(St)),
    qos_kill_all(maps:keys(qosst_classes(St))),
    qos_stop_wait(
        qos_st_set_queues(St, qos_q_empty(), qos_q_empty(), qos_q_empty()),
        al_wrap((sys_time_ns() + 5000000000)),
        [al_cons(Ref, From)]
    ).

%% Dispatcher recv-match TCO loop: admission, results, reprioritization (with immediate dispatch),
%% cancellation, lane growth, telemetry, crash replacement (an in-flight task of a crashed worker
%% gets QosFailed), and stop.
% local
% !caps: (!io !actors !try !e)
% -spec qos_sched_loop(pid(), fun((A) -> R), qosst(A, R)) -> atom().
qos_sched_loop(Me, WorkerFn, St) ->
    receive
        {qossubmit, Ref, Lane, Arg, From, SubNs} -> qos_sched_loop(
            Me,
            WorkerFn,
            qos_admit(
                St,
                Ref,
                make_qostask(al_wrap((qosst_seq(St) + 1)), qos_lane_norm(Lane), Arg, From, SubNs)
            )
        );
        {qosresult, W, Id, V, Wait, Run} -> C = qos_complete(St, W, Id, V, Wait, Run),
        qos_sched_loop(
            Me,
            WorkerFn,
            case al_truthy(al_car(C)) of
                true -> qos_assign(al_cdr(C), W, al_map_get_or(qosst_classes(St), W, ':any'));
                false -> al_cdr(C)
            end
        );
        {qossetprio, Ref_1, Id_1, Lane_1, From_1} -> Rp = qos_reprio(St, Id_1, qos_lane_norm(Lane_1), From_1),
        Out = al_car(Rp),
        qos_send(From_1, {qosprioack, Ref_1, ((Out =:= ':moved') orelse (Out =:= ':same'))}),
        qos_sched_loop(
            Me,
            WorkerFn,
            case (Out =:= ':moved') of
                true -> qos_pump(al_cdr(Rp));
                false -> al_cdr(Rp)
            end
        );
        {qoscancel, Ref_2, Id_2, From_2} -> qos_sched_loop(Me, WorkerFn, qos_on_cancel(St, Ref_2, Id_2, From_2));
        {qosaddlane, Ref_3, Lane_2, N, From_3} -> Cls = case (Lane_2 =:= ':any') of
            true -> ':any';
            false -> qos_lane_norm(Lane_2)
        end,
        St1 = qos_add_workers(St, Me, WorkerFn, Cls, N),
        qos_send(From_3, {qoslaneack, Ref_3, al_len(qosst_classes(St1))}),
        qos_sched_loop(Me, WorkerFn, St1);
        {qosstatsreq, Ref_4, From_4} -> qos_send(From_4, {qosstatsack, Ref_4, qos_snapshot(St)}),
        qos_sched_loop(Me, WorkerFn, St);
        {qosschedstop, Ref_5, From_5} -> qos_stop_begin(St, Ref_5, From_5);
        [exit, Dead, _] -> case (is_pid(Dead) andalso maps:is_key(Dead, qosst_classes(St))) of
            true ->
                Cls_1 = maps:get(Dead, qosst_classes(St), nil),
                St1_1 = qos_forget_worker(qos_fail_busy(St, Dead), Dead),
                qos_sched_loop(Me, WorkerFn, qos_add_workers(St1_1, Me, WorkerFn, Cls_1, 1));
            false -> qos_sched_loop(Me, WorkerFn, St)
        end;
        _ -> qos_sched_loop(Me, WorkerFn, St)
    end.

%% Start a QoS dispatcher with `general` workers serving all lanes by priority, `reserved` workers
%% dedicated to :high, aging-ms (>= 1) before a waiting :normal/:low head is promoted, `burst` (>= 1)
%% consecutive higher-lane picks before a lower lane is served, and at most `cap` (>= 1) queued tasks
%% per lane. With rt-qos enabled and ALIEN_ACR_PIN_WORKERS=1 the dispatcher first pins every
%% scheduler OS thread to its own allowed CPU (stats key "pinned": thread count, or -1 on failure).
% !caps: (!io !fs-ro !exec !try !actors !e)
% -spec qos_sched_start_capped(integer(), integer(), integer(), integer(), integer(), fun((A) -> R)) -> pid().
qos_sched_start_capped(General, Reserved, AgingMs, Burst, Cap, WorkerFn) ->
    Cfg = qos_config(),
    Ng = case (General < 1) of
        true -> 1;
        false -> General
    end,
    Nr = case (Reserved < 0) of
        true -> 0;
        false -> Reserved
    end,
    Age = al_wrap((qos_bounded_ms(
    case (AgingMs < 1) of
        true -> 1;
        false -> AgingMs
    end
) * 1000000)),
    Bst = case (Burst < 1) of
        true -> 1;
        false -> Burst
    end,
    Lcap = case (Cap < 1) of
        true -> 1;
        false -> Cap
    end,
    spawn(fun() -> al_apply(fun() -> acr_supervisor:trap_exit(true),
    Me = self(),
    Pinned = case al_truthy(qosconfig_pin_workers(Cfg)) of
        true ->
            case qos_pin_workers() of
                _ -> al_len(ps);
                _ -> -1;
                _ -> nil
            end;
        false -> 0
    end,
    St0 = make_qosst(
        qos_q_empty(),
        qos_q_empty(),
        qos_q_empty(),
        #{},
        #{},
        #{},
        al_put(#{}, "pinned", Pinned),
        0,
        Age,
        Bst,
        Lcap,
        0,
        #{}
    ),
    St1 = qos_add_workers(St0, Me, WorkerFn, ':any', Ng),
    St2 = qos_add_workers(St1, Me, WorkerFn, ':high', Nr),
    qos_sched_loop(Me, WorkerFn, St2) end, nil) end).

%% qos-sched-start-capped with the default per-lane cap of 65536 queued tasks.
% !caps: (!io !fs-ro !exec !try !actors !e)
% -spec qos_sched_start_opts(integer(), integer(), integer(), integer(), fun((A) -> R)) -> pid().
qos_sched_start_opts(General, Reserved, AgingMs, Burst, WorkerFn) ->
    qos_sched_start_capped(General, Reserved, AgingMs, Burst, 65536, WorkerFn).

%% Start a QoS dispatcher with default policy: 1 reserved :high worker, 5 ms aging, burst 8.
% !caps: (!io !fs-ro !exec !try !actors !e)
% -spec qos_sched_start(integer(), fun((A) -> R)) -> pid().
qos_sched_start(Workers, WorkerFn) ->
    qos_sched_start_opts(Workers, 1, 5, 8, WorkerFn).

%% Take an already-queued dispatcher reply for ref without waiting, or nil.
% local
% !caps: !actors
% -spec qos_ctl_drain(integer()) -> qosreply(R) | nil.
qos_ctl_drain(Ref) ->
    receive
        {qossubmitted, R2, I, O} when (R2 =:= Ref) -> {qossubmitted, R2, I, O};
        {qosprioack, R2_1, F} when (R2_1 =:= Ref) -> {qosprioack, R2_1, F};
        {qoscancelack, R2_2, S} when (R2_2 =:= Ref) -> {qoscancelack, R2_2, S};
        {qosstatsack, R2_3, S_1} when (R2_3 =:= Ref) -> {qosstatsack, R2_3, S_1};
        {qoslaneack, R2_4, C} when (R2_4 =:= Ref) -> {qoslaneack, R2_4, C};
        {qosstopack, R2_5, C_1} when (R2_5 =:= Ref) -> {qosstopack, R2_5, C_1}
    after 0 ->
        nil
    end.

%% Wait for the dispatcher's reply to ref, probing its liveness after each quiet slice; nil once
%% the dispatcher is gone with no reply queued (a live dispatcher always answers).
% local
% !caps: (!io !actors)
% -spec qos_ctl_wait(pid(), integer(), integer()) -> qosreply(R) | nil.
qos_ctl_wait(Sched, Ref, Slice) ->
    receive
        {qossubmitted, R2, I, O} when (R2 =:= Ref) -> {qossubmitted, R2, I, O};
        {qosprioack, R2_1, F} when (R2_1 =:= Ref) -> {qosprioack, R2_1, F};
        {qoscancelack, R2_2, S} when (R2_2 =:= Ref) -> {qoscancelack, R2_2, S};
        {qosstatsack, R2_3, S_1} when (R2_3 =:= Ref) -> {qosstatsack, R2_3, S_1};
        {qoslaneack, R2_4, C} when (R2_4 =:= Ref) -> {qoslaneack, R2_4, C};
        {qosstopack, R2_5, C_1} when (R2_5 =:= Ref) -> {qosstopack, R2_5, C_1}
    after Slice ->
        case al_truthy(qos_alive_p(Sched)) of
            true -> qos_ctl_wait(Sched, Ref, qos_next_slice(Slice));
            false -> qos_ctl_drain(Ref)
        end
    end.

%% Submit arg on lane and return its scheduler-assigned id (strictly increasing per scheduler), or
%% -1 when the scheduler is gone. The synchronous admission ack bounds each submitter to one
%% in-flight submit; the terminal QosDone/QosFailed for the id later goes to the caller.
% !caps: (!io !actors)
% -spec qos_submit(pid(), atom(), A) -> integer().
qos_submit(Sched, Lane, Arg) ->
    Me = self(),
    Ref = qos_fresh_ref(),
    (Sched ! {qossubmit, Ref, qos_lane_norm(Lane), Arg, Me, sys_time_ns()}),
    Rep = qos_ctl_wait(Sched, Ref, 25),
    case (Rep =:= nil orelse Rep =:= []) of
        true -> -1;
        false ->
            case Rep of
                {qossubmitted, _, Id, _} -> Id;
                _ -> -1
            end
    end.

%% Take an already-queued terminal reply from sched for id (any id when id < 0) without waiting:
%% (pair :ok reply), or (pair :dead nil) when there is none.
% local
% !caps: !actors
% -spec qos_await_drain(pid(), integer()) -> {atom(), qosreply(R) | nil}.
qos_await_drain(Sched, Id) ->
    receive
        {qosdone, S, I, L, V, W, X} when ((S =:= Sched) andalso ((Id < 0) orelse (I =:= Id))) -> al_cons(':ok', {qosdone, S, I, L, V, W, X});
        {qosfailed, S_1, I_1, L_1} when ((S_1 =:= Sched) andalso ((Id < 0) orelse (I_1 =:= Id))) -> al_cons(':ok', {qosfailed, S_1, I_1, L_1})
    after 0 ->
        [':dead']
    end.

%% Wait until deadline (< 0: none) for sched's terminal reply to id (any id when id < 0), matching
%% only that scheduler's replies and probing its liveness after each quiet slice: (pair :ok reply),
%% (pair :timeout nil), or (pair :dead nil) once the dispatcher is gone with nothing queued.
% local
% !caps: (!io !actors)
% -spec qos_await_loop(pid(), integer(), integer(), integer()) -> {atom(), qosreply(R) | nil}.
qos_await_loop(Sched, Id, Slice, Deadline) ->
    receive
        {qosdone, S, I, L, V, W, X} when ((S =:= Sched) andalso ((Id < 0) orelse (I =:= Id))) -> al_cons(':ok', {qosdone, S, I, L, V, W, X});
        {qosfailed, S_1, I_1, L_1} when ((S_1 =:= Sched) andalso ((Id < 0) orelse (I_1 =:= Id))) -> al_cons(':ok', {qosfailed, S_1, I_1, L_1})
    after qos_slice_wait(Slice, Deadline) ->
        case ((Deadline >= 0) andalso (sys_time_ns() >= Deadline)) of
            true -> [':timeout'];
            false -> case al_truthy(qos_alive_p(Sched)) of
                true -> qos_await_loop(Sched, Id, qos_next_slice(Slice), Deadline);
                false -> qos_await_drain(Sched, Id)
            end
        end
    end.

%% Wait for sched's reply to one submitted id (any id when id < 0); nil on timeout or once the
%% dispatcher is gone (timeout-ms < 0 waits until one of those, 0 only takes an already-queued reply).
%% Replies from other schedulers are never taken, even when their ids collide.
% !caps: (!io !actors)
% -spec qos_await(pid(), integer(), integer()) -> qosreply(R) | nil.
qos_await(Sched, Id, TimeoutMs) ->
    al_cdr(qos_await_loop(Sched, Id, 25, qos_deadline(TimeoutMs))).

%% Value of a QosDone reply, or nil.
% local
% -spec qos_reply_val(qosreply(R)) -> R | nil.
qos_reply_val(Rep) ->
    case Rep of
        {qosdone, _, _, _, V, _, _} -> V;
        _ -> nil
    end.

%% After a qos-call timeout, cancel the task and settle it: once the dispatcher acks, no reply for
%% id can arrive later, so a completion that raced the timeout is collected here instead of leaking
%% into a later qos-await.
% local
% !caps: (!io !actors)
% -spec qos_call_abandon(pid(), integer()) -> R | nil.
qos_call_abandon(Sched, Id) ->
    Me = self(),
    Ref = qos_fresh_ref(),
    (Sched ! {qoscancel, Ref, Id, Me}),
    qos_ctl_wait(Sched, Ref, 25),
    Late = al_cdr(qos_await_drain(Sched, Id)),
    case (Late =:= nil orelse Late =:= []) of
        true -> nil;
        false -> qos_reply_val(Late)
    end.

%% Synchronous submit: the task result, or nil on failure, timeout (a timed-out task is canceled and
%% leaves no stray reply behind), or the dispatcher's death (even with timeout-ms < 0).
% !caps: (!io !actors)
% -spec qos_call(pid(), atom(), A, integer()) -> R | nil.
qos_call(Sched, Lane, Arg, TimeoutMs) ->
    Id = qos_submit(Sched, Lane, Arg),
    case (Id < 0) of
        true -> nil;
        false ->
            W = qos_await_loop(Sched, Id, 25, qos_deadline(TimeoutMs)),
            Rep = al_cdr(W),
            case (not (Rep =:= nil orelse Rep =:= [])) of
                true -> qos_reply_val(Rep);
                false -> case (al_car(W) =:= ':dead') of
                    true -> nil;
                    false -> qos_call_abandon(Sched, Id)
                end
            end
    end.

%% Add count workers dedicated to lane (:high, :normal, :low, or :any for general workers);
%% returns the total worker count, or -1 when the scheduler is gone or stopping.
% !caps: (!io !actors)
% -spec qos_spawn_lane(pid(), atom(), integer()) -> integer().
qos_spawn_lane(Sched, Lane, Count) ->
    Me = self(),
    Ref = qos_fresh_ref(),
    (Sched ! {qosaddlane, Ref, Lane, Count, Me}),
    Rep = qos_ctl_wait(Sched, Ref, 25),
    case (Rep =:= nil orelse Rep =:= []) of
        true -> -1;
        false ->
            case Rep of
                {qoslaneack, _, C} -> C;
                _ -> -1
            end
    end.

%% Move a still-queued task to another lane, dispatching it at once if an eligible worker is idle;
%% t when it was found queued and the target lane had room.
% !caps: (!io !actors)
% -spec qos_set_priority(pid(), integer(), atom()) -> boolean().
qos_set_priority(Sched, Id, Lane) ->
    Me = self(),
    Ref = qos_fresh_ref(),
    (Sched ! {qossetprio, Ref, Id, Lane, Me}),
    Rep = qos_ctl_wait(Sched, Ref, 25),
    case (Rep =:= nil orelse Rep =:= []) of
        true -> nil;
        false ->
            case Rep of
                {qosprioack, _, F} -> F;
                _ -> nil
            end
    end.

%% Dispatcher telemetry snapshot (an empty map when the scheduler is gone).
% !caps: (!io !actors)
% -spec qos_stats(pid()) -> qosstats().
qos_stats(Sched) ->
    Me = self(),
    Ref = qos_fresh_ref(),
    (Sched ! {qosstatsreq, Ref, Me}),
    Rep = qos_ctl_wait(Sched, Ref, 25),
    case (Rep =:= nil orelse Rep =:= []) of
        true -> #{};
        false ->
            case Rep of
                {qosstatsack, _, S} -> S;
                _ -> #{}
            end
    end.

%% Stop the dispatcher: queued tasks and tasks of killed workers get QosFailed (each task's terminal
%% outcome is sent at most once), submits that raced the stop are rejected, and the ack waits for
%% every worker's exit. t when all workers were confirmed dead within 5 s; nil otherwise or when the
%% scheduler was already gone.
% !caps: (!io !actors)
% -spec qos_sched_stop(pid()) -> boolean().
qos_sched_stop(Sched) ->
    Me = self(),
    Ref = qos_fresh_ref(),
    (Sched ! {qosschedstop, Ref, Me}),
    Rep = qos_ctl_wait(Sched, Ref, 25),
    case (Rep =:= nil orelse Rep =:= []) of
        true -> nil;
        false ->
            case Rep of
                {qosstopack, _, C} -> C;
                _ -> nil
            end
    end.

make_qosmeter(Guard, Quota, Used, Peak, Charges) -> #qosmeter{guard = Guard, quota = Quota, used = Used, peak = Peak, charges = Charges}.
qosmeter_p(X) -> is_record(X, qosmeter).
qosmeter_guard(#qosmeter{guard = Val}) -> Val.
qosmeter_with_guard(Rec, Val) -> Rec#qosmeter{guard = Val}.
qosmeter_quota(#qosmeter{quota = Val}) -> Val.
qosmeter_with_quota(Rec, Val) -> Rec#qosmeter{quota = Val}.
qosmeter_used(#qosmeter{used = Val}) -> Val.
qosmeter_with_used(Rec, Val) -> Rec#qosmeter{used = Val}.
qosmeter_peak(#qosmeter{peak = Val}) -> Val.
qosmeter_with_peak(Rec, Val) -> Rec#qosmeter{peak = Val}.
qosmeter_charges(#qosmeter{charges = Val}) -> Val.
qosmeter_with_charges(Rec, Val) -> Rec#qosmeter{charges = Val}.

make_qoshandle(Id, Worker, Guard) -> #qoshandle{id = Id, worker = Worker, guard = Guard}.
qoshandle_p(X) -> is_record(X, qoshandle).
qoshandle_id(#qoshandle{id = Val}) -> Val.
qoshandle_with_id(Rec, Val) -> Rec#qoshandle{id = Val}.
qoshandle_worker(#qoshandle{worker = Val}) -> Val.
qoshandle_with_worker(Rec, Val) -> Rec#qoshandle{worker = Val}.
qoshandle_guard(#qoshandle{guard = Val}) -> Val.
qoshandle_with_guard(Rec, Val) -> Rec#qoshandle{guard = Val}.

%% Largest fixnum, the saturation point of usage telemetry.
% local
% -spec qos_fix_max() -> integer().
qos_fix_max() ->
    1152921504606846975.

%% Largest of three byte counts.
% local
% -spec qos_max3(integer(), integer(), integer()) -> integer().
qos_max3(A, B, C) ->
    Ab = case (A > B) of
        true -> A;
        false -> B
    end,
    case (Ab > C) of
        true -> Ab;
        false -> C
    end.

%% Send a usage report, retrying up to tries more times (1 ms apart) while the send raises (a full guard
%% mailbox); a raised send failure never escapes. t once the runtime took the report.
% local
% !caps: (!actors !try)
% -spec qos_report(pid(), integer(), integer(), boolean(), integer()) -> boolean().
qos_report(G, Used, Peak, Over, Tries) ->
    case al_truthy(qos_send(G, {qosusage, Used, Peak, Over})) of
        true -> true;
        false -> case (Tries =< 0) of
            true -> nil;
            false -> receive
            after 1 ->
                true
            end,
            qos_report(G, Used, Peak, Over, al_wrap((Tries - 1)))
        end
    end.

%% Charge bytes (>= 0) against the meter. The fit test compares against the remaining capacity
%% before adding, so no charge (even 2^60-1) can wrap the meter. Crossing the quota delivers the
%% overrun to the guard (retrying while its mailbox is full), which kills the actor even if it
%% catches the raised "heap_quota_exceeded". Every accepted charge is reported. The guard's death is
%% enforced by its link to the actor (and, for an actor that traps exits, the hidden notifier's
%% untrappable kill), not by charges. A negative charge raises "qos: negative byte count".
% !caps: (!actors !try)
% -spec qos_charge(qosmeter(), integer()) -> qosmeter().
qos_charge(M, Bytes) ->
    Used0 = qosmeter_used(M),
    Room = al_wrap((qosmeter_quota(M) - Used0)),
    case (Bytes < 0) of
        true -> error("qos: negative byte count");
        false -> case (Bytes > Room) of
            true -> Sat = case (Bytes > al_wrap((qos_fix_max() - Used0))) of
                true -> qos_fix_max();
                false -> al_wrap((Used0 + Bytes))
            end,
            qos_report(qosmeter_guard(M), Sat, Sat, true, 5000),
            error("heap_quota_exceeded");
            false -> Used = al_wrap((Used0 + Bytes)),
            Peak = case (Used > qosmeter_peak(M)) of
                true -> Used;
                false -> qosmeter_peak(M)
            end,
            case (Bytes > 0) of
                true -> qos_report(qosmeter_guard(M), Used, Peak, nil, 0);
                false -> nil
            end,
            make_qosmeter(qosmeter_guard(M), qosmeter_quota(M), Used, Peak, al_wrap((qosmeter_charges(M) + 1)))
        end
    end.

%% Return bytes (>= 0) the actor no longer retains to the meter (usage never drops below 0) and report
%% the new usage; a negative count raises "qos: negative byte count", matching qos-charge.
% !caps: (!actors !try)
% -spec qos_release(qosmeter(), integer()) -> qosmeter().
qos_release(M, Bytes) ->
    case (Bytes < 0) of
        true -> error("qos: negative byte count");
        false ->
            Used = case (Bytes > qosmeter_used(M)) of
                true -> 0;
                false -> al_wrap((qosmeter_used(M) - Bytes))
            end,
            case (Used < qosmeter_used(M)) of
                true -> qos_report(qosmeter_guard(M), Used, qosmeter_peak(M), nil, 0);
                false -> nil
            end,
            make_qosmeter(qosmeter_guard(M), qosmeter_quota(M), Used, qosmeter_peak(M), qosmeter_charges(M))
    end.

%% True when charging bytes more would still fit the quota (nil for a negative count, matching
%% qos-charge); overflow-free because it compares against the remaining capacity.
% -spec qos_check_quota(qosmeter(), integer()) -> boolean().
qos_check_quota(M, Bytes) ->
    ((Bytes >= 0) andalso (Bytes =< al_wrap((qosmeter_quota(M) - qosmeter_used(M))))).

%% Meter telemetry: "used", "peak", "quota", "remaining", "charges".
% -spec qos_quota_stats(qosmeter()) -> #{string() => integer()}.
qos_quota_stats(M) ->
    al_put(al_put(al_put(al_put(al_put(#{}, "used", qosmeter_used(M)), "peak", qosmeter_peak(M)), "quota", qosmeter_quota(M)), "remaining", al_wrap((qosmeter_quota(M) - qosmeter_used(M)))), "charges", qosmeter_charges(M)).

%% Map a local exit reason onto the notice reason vocabulary.
% local
% -spec qos_down_reason(atom(), boolean()) -> atom().
qos_down_reason(Why, Over) ->
    case al_truthy(Over) of
        true -> ':heap_quota_exceeded';
        false -> case (Why =:= normal) of
            true -> ':normal';
            false -> ':error'
        end
    end.

%% Fold reports already queued behind the actor's exit, then hand the final notice to the notifier,
%% which delivers it, so the notice still goes out exactly once if this guard dies right after.
% local
% !caps: (!actors !try)
% -spec qos_guard_final(pid(), integer(), pid(), integer(), integer(), boolean(), atom()) -> atom().
qos_guard_final(W, Quota, Nt, Used, Peak, Over, Why) ->
    receive
        {qosusage, U, P, O} -> qos_guard_final(
            W,
            Quota,
            Nt,
            U,
            qos_max3(Peak, P, U),
            case Over of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case O of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> (U > Quota) end
            end,
            Why
        )
    after 0 ->
        qos_send(
            Nt,
            {qosfinal, case al_truthy(Over) of
                true -> ':heap_quota_exceeded';
                false -> Why
            end, Used, Peak}
        ),
        done
    end.

%% Guard watchdog loop: trapping the exit of the actor it is linked to, it tracks reported usage
%% (mirroring it to the notifier), kills the actor on overrun, and finalizes once it exits. A
%% liveness probe after 5 s of silence covers an exit notice the runtime dropped on a full mailbox.
% local
% !caps: (!io !actors !try)
% -spec qos_guard_loop(pid(), integer(), pid(), integer(), integer(), boolean()) -> atom().
qos_guard_loop(W, Quota, Nt, Used, Peak, Over) ->
    receive
        {qosusage, U, P, O} -> NowOver = case Over of
            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
            _ ->
                case O of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> (U > Quota) end
        end,
        Pk = qos_max3(Peak, P, U),
        case (al_truthy(NowOver) andalso (not al_truthy(Over))) of
            true -> acr_supervisor:exit_actor(W, kill);
            false -> nil
        end,
        qos_send(Nt, {qosshadow, U, Pk}),
        qos_guard_loop(W, Quota, Nt, U, Pk, NowOver);
        [exit, P_1, Why] when (is_pid(P_1) andalso (P_1 =:= W)) -> qos_guard_final(
            W,
            Quota,
            Nt,
            Used,
            Peak,
            Over,
            qos_down_reason(
                case is_atom(Why) of
                    true -> Why;
                    false -> error
                end,
                nil
            )
        );
        _ -> qos_guard_loop(W, Quota, Nt, Used, Peak, Over)
    after 5000 ->
        case al_truthy(qos_alive_p(W)) of
            true -> qos_guard_loop(W, Quota, Nt, Used, Peak, Over);
            false -> qos_guard_final(W, Quota, Nt, Used, Peak, Over, ':unknown')
        end
    end.

%% Hidden notifier loop (its pid is never handed out): it sends the single QosDown, either the guard's
%% final notice or, when the guard dies first, :guard_down with the last usage shadow after killing
%% the guarded actor, which could otherwise keep running without a quota.
% local
% !caps: (!actors !try)
% -spec qos_notify_loop(atom(), pid(), pid(), integer(), pid(), integer(), integer(), boolean()) -> atom().
qos_notify_loop(Id, W, G, Quota, SupPid, Used, Peak, WDead) ->
    receive
        {qosshadow, U, P} -> qos_notify_loop(Id, W, G, Quota, SupPid, U, P, WDead);
        {qosfinal, Why, U_1, P_1} -> qos_send(SupPid, {qosdown, Id, Why, U_1, P_1, Quota}),
        done;
        [down, Q, _] when (is_pid(Q) andalso (Q =:= W)) -> qos_notify_loop(Id, W, G, Quota, SupPid, Used, Peak, true);
        [exit, Q_1, _] when (is_pid(Q_1) andalso (Q_1 =:= G)) -> acr_supervisor:exit_actor(W, kill),
        case al_truthy(WDead) of
            true -> true;
            false ->
                receive
                    [down, Q2, _] when (is_pid(Q2) andalso (Q2 =:= W)) -> true
                after 5000 ->
                    true
                end
        end,
        qos_send(SupPid, {qosdown, Id, ':guard_down', Used, Peak, Quota}),
        'guard-down';
        _ -> qos_notify_loop(Id, W, G, Quota, SupPid, Used, Peak, WDead)
    end.

%% Guard entry: trap exits and link the actor (so killing the guard also kills the actor), start the
%% hidden notifier, then release the actor's start gate.
% local
% !caps: (!io !actors !try)
% -spec qos_guard_start(atom(), pid(), pid(), integer(), pid()) -> atom().
qos_guard_start(Id, W, Gate, Quota, SupPid) ->
    acr_supervisor:trap_exit(true),
    acr_supervisor:link(W),
    G = self(),
    Nt = spawn(fun() -> al_apply(fun() -> acr_supervisor:trap_exit(true),
    acr_supervisor:link(G),
    erlang:monitor(process, W),
    qos_notify_loop(Id, W, G, Quota, SupPid, 0, 0, nil) end, nil) end),
    qos_send(Gate, {qosusage, 0, 0, nil}),
    qos_guard_loop(W, Quota, Nt, 0, 0, nil).

%% Spawn body under a heap quota (bytes; <= 0 uses ALIEN_ACR_HEAP_QUOTA_KB when rt-qos is enabled,
%% else 64 MiB). A guard actor linked to the body kills it when it charges past its quota, and sup-pid
%% receives (QosDown id :heap_quota_exceeded used peak quota) while siblings keep running. Normal and
%% crashed exits are reported as :normal and :error; killing the guard kills the body (:guard_down).
% !caps: (!io !fs-ro !actors !try !e)
% -spec qos_spawn_quota(pid(), atom(), integer(), fun((qosmeter()) -> R)) -> qoshandle(M).
qos_spawn_quota(SupPid, Id, Quota, Body) ->
    Qkb = case (Quota > 0) of
        true -> 0;
        false -> qosconfig_heap_quota_kb(qos_config())
    end,
    Q = case (Quota > 0) of
        true -> Quota;
        false -> case (Qkb > 0) of
            true -> al_wrap((Qkb * 1024));
            false -> 67108864
        end
    end,
    Ref = qos_fresh_ref(),
    Me = self(),
    W0 = spawn(fun() -> al_apply(fun() -> Wg = self(),
    Wm = self(),
    G = spawn(fun() -> al_apply(fun() -> qos_guard_start(Id, Wm, Wg, Q, SupPid) end, nil) end),
    receive
        {qosusage, _, _, _} -> true
    after 10000 ->
        error("qos-spawn-quota: guard failed to start")
    end,
    (Me ! {qoshandoffmsg, Ref, Wm, G}),
    Body(make_qosmeter(G, Q, 0, 0, 0)) end, nil) end),
    receive
        {qoshandoffmsg, R2, W, G_1} when ((R2 =:= Ref) andalso (W =:= W0)) -> make_qoshandle(Id, W, G_1)
    after 10000 ->
        error("qos-spawn-quota: actor failed to start")
    end.

make_qosparked(Ref, Val, ReplyTo) -> #qosparked{ref = Ref, val = Val, reply_to = ReplyTo}.
qosparked_p(X) -> is_record(X, qosparked).
qosparked_ref(#qosparked{ref = Val}) -> Val.
qosparked_with_ref(Rec, Val) -> Rec#qosparked{ref = Val}.
qosparked_val(#qosparked{val = Val}) -> Val.
qosparked_with_val(Rec, Val) -> Rec#qosparked{val = Val}.
qosparked_reply_to(#qosparked{reply_to = Val}) -> Val.
qosparked_with_reply_to(Rec, Val) -> Rec#qosparked{reply_to = Val}.

make_qoswaiter(Ref, ReplyTo) -> #qoswaiter{ref = Ref, reply_to = ReplyTo}.
qoswaiter_p(X) -> is_record(X, qoswaiter).
qoswaiter_ref(#qoswaiter{ref = Val}) -> Val.
qoswaiter_with_ref(Rec, Val) -> Rec#qoswaiter{ref = Val}.
qoswaiter_reply_to(#qoswaiter{reply_to = Val}) -> Val.
qoswaiter_with_reply_to(Rec, Val) -> Rec#qoswaiter{reply_to = Val}.

make_qoschanst(Front, Back, Depth, High, Low, Bp, Pfront, Pback, Npark, Waiter, Consumer, Watcher, Dead, Closed, Ctr) -> #qoschanst{front = Front, back = Back, depth = Depth, high = High, low = Low, bp = Bp, pfront = Pfront, pback = Pback, npark = Npark, waiter = Waiter, consumer = Consumer, watcher = Watcher, dead = Dead, closed = Closed, ctr = Ctr}.
qoschanst_p(X) -> is_record(X, qoschanst).
qoschanst_front(#qoschanst{front = Val}) -> Val.
qoschanst_with_front(Rec, Val) -> Rec#qoschanst{front = Val}.
qoschanst_back(#qoschanst{back = Val}) -> Val.
qoschanst_with_back(Rec, Val) -> Rec#qoschanst{back = Val}.
qoschanst_depth(#qoschanst{depth = Val}) -> Val.
qoschanst_with_depth(Rec, Val) -> Rec#qoschanst{depth = Val}.
qoschanst_high(#qoschanst{high = Val}) -> Val.
qoschanst_with_high(Rec, Val) -> Rec#qoschanst{high = Val}.
qoschanst_low(#qoschanst{low = Val}) -> Val.
qoschanst_with_low(Rec, Val) -> Rec#qoschanst{low = Val}.
qoschanst_bp(#qoschanst{bp = Val}) -> Val.
qoschanst_with_bp(Rec, Val) -> Rec#qoschanst{bp = Val}.
qoschanst_pfront(#qoschanst{pfront = Val}) -> Val.
qoschanst_with_pfront(Rec, Val) -> Rec#qoschanst{pfront = Val}.
qoschanst_pback(#qoschanst{pback = Val}) -> Val.
qoschanst_with_pback(Rec, Val) -> Rec#qoschanst{pback = Val}.
qoschanst_npark(#qoschanst{npark = Val}) -> Val.
qoschanst_with_npark(Rec, Val) -> Rec#qoschanst{npark = Val}.
qoschanst_waiter(#qoschanst{waiter = Val}) -> Val.
qoschanst_with_waiter(Rec, Val) -> Rec#qoschanst{waiter = Val}.
qoschanst_consumer(#qoschanst{consumer = Val}) -> Val.
qoschanst_with_consumer(Rec, Val) -> Rec#qoschanst{consumer = Val}.
qoschanst_watcher(#qoschanst{watcher = Val}) -> Val.
qoschanst_with_watcher(Rec, Val) -> Rec#qoschanst{watcher = Val}.
qoschanst_dead(#qoschanst{dead = Val}) -> Val.
qoschanst_with_dead(Rec, Val) -> Rec#qoschanst{dead = Val}.
qoschanst_closed(#qoschanst{closed = Val}) -> Val.
qoschanst_with_closed(Rec, Val) -> Rec#qoschanst{closed = Val}.
qoschanst_ctr(#qoschanst{ctr = Val}) -> Val.
qoschanst_with_ctr(Rec, Val) -> Rec#qoschanst{ctr = Val}.

%% Replace the item FIFO and depth, tracking the depth high-water mark.
% local
% -spec qos_cs_items(qoschanst(V), list(V), list(V), integer()) -> qoschanst(V).
qos_cs_items(St, Front, Back, Depth) ->
    make_qoschanst(
        Front,
        Back,
        Depth,
        qoschanst_high(St),
        qoschanst_low(St),
        qoschanst_bp(St),
        qoschanst_pfront(St),
        qoschanst_pback(St),
        qoschanst_npark(St),
        qoschanst_waiter(St),
        qoschanst_consumer(St),
        qoschanst_watcher(St),
        qoschanst_dead(St),
        qoschanst_closed(St),
        qos_raise(qoschanst_ctr(St), "max_depth", Depth)
    ).

%% Replace the back-pressure flag and counters.
% local
% -spec qos_cs_flow(qoschanst(V), boolean(), #{string() => integer()}) -> qoschanst(V).
qos_cs_flow(St, Bp, Ctr) ->
    make_qoschanst(
        qoschanst_front(St),
        qoschanst_back(St),
        qoschanst_depth(St),
        qoschanst_high(St),
        qoschanst_low(St),
        Bp,
        qoschanst_pfront(St),
        qoschanst_pback(St),
        qoschanst_npark(St),
        qoschanst_waiter(St),
        qoschanst_consumer(St),
        qoschanst_watcher(St),
        qoschanst_dead(St),
        qoschanst_closed(St),
        Ctr
    ).

%% Replace the parked-producer FIFO.
% local
% -spec qos_cs_park(qoschanst(V), list(qosparked(V)), list(qosparked(V)), integer()) -> qoschanst(V).
qos_cs_park(St, Pf, Pb, N) ->
    make_qoschanst(
        qoschanst_front(St),
        qoschanst_back(St),
        qoschanst_depth(St),
        qoschanst_high(St),
        qoschanst_low(St),
        qoschanst_bp(St),
        Pf,
        Pb,
        N,
        qoschanst_waiter(St),
        qoschanst_consumer(St),
        qoschanst_watcher(St),
        qoschanst_dead(St),
        qoschanst_closed(St),
        qoschanst_ctr(St)
    ).

%% Replace the consumer's blocked take.
% local
% -spec qos_cs_wait(qoschanst(V), qoswaiter(V) | nil) -> qoschanst(V).
qos_cs_wait(St, W) ->
    make_qoschanst(
        qoschanst_front(St),
        qoschanst_back(St),
        qoschanst_depth(St),
        qoschanst_high(St),
        qoschanst_low(St),
        qoschanst_bp(St),
        qoschanst_pfront(St),
        qoschanst_pback(St),
        qoschanst_npark(St),
        W,
        qoschanst_consumer(St),
        qoschanst_watcher(St),
        qoschanst_dead(St),
        qoschanst_closed(St),
        qoschanst_ctr(St)
    ).

%% Replace the bound consumer and terminal flags.
% local
% -spec qos_cs_term(qoschanst(V), pid() | nil, boolean(), boolean()) -> qoschanst(V).
qos_cs_term(St, Consumer, Dead, Closed) ->
    make_qoschanst(
        qoschanst_front(St),
        qoschanst_back(St),
        qoschanst_depth(St),
        qoschanst_high(St),
        qoschanst_low(St),
        qoschanst_bp(St),
        qoschanst_pfront(St),
        qoschanst_pback(St),
        qoschanst_npark(St),
        qoschanst_waiter(St),
        Consumer,
        qoschanst_watcher(St),
        Dead,
        Closed,
        qoschanst_ctr(St)
    ).

%% Bump one broker counter by delta.
% local
% -spec qos_cs_bump(qoschanst(V), string(), integer()) -> qoschanst(V).
qos_cs_bump(St, K, Delta) ->
    qos_cs_flow(St, qoschanst_bp(St), qos_bump(qoschanst_ctr(St), K, Delta)).

%% All parked producers in FIFO order.
% local
% -spec qos_cs_parked(qoschanst(V)) -> list(qosparked(V)).
qos_cs_parked(St) ->
    (qoschanst_pfront(St) ++ lists:reverse(qoschanst_pback(St))).

%% Append one item, engaging back-pressure when the depth reaches the high watermark.
% local
% -spec qos_cs_enqueue(qoschanst(V), V) -> qoschanst(V).
qos_cs_enqueue(St, X) ->
    D = al_wrap((qoschanst_depth(St) + 1)),
    St1 = qos_cs_items(St, qoschanst_front(St), al_cons(X, qoschanst_back(St)), D),
    Engage = ((not al_truthy(qoschanst_bp(St1))) andalso (D >= qoschanst_high(St1))),
    qos_cs_flow(
        St1,
        case qoschanst_bp(St1) of
            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
            _ ->
                Engage
        end,
        qos_bump(
            case al_truthy(Engage) of
                true -> qos_bump(qoschanst_ctr(St1), "bp_episodes", 1);
                false -> qoschanst_ctr(St1)
            end,
            "sent",
            1
        )
    ).

%% Deliver x straight to the consumer's blocked take, or enqueue it (also when that delivery fails,
%% so an accepted item is never lost).
% local
% !caps: (!actors !try)
% -spec qos_cs_offer(qoschanst(V), V) -> qoschanst(V).
qos_cs_offer(St, X) ->
    W = qoschanst_waiter(St),
    case (W =:= nil orelse W =:= []) of
        true -> qos_cs_enqueue(St, X);
        false -> case al_truthy(qos_send(qoswaiter_reply_to(W), {qosrgot, qoswaiter_ref(W), X})) of
            true -> qos_cs_bump(qos_cs_bump(qos_cs_wait(St, nil), "sent", 1), "received", 1);
            false -> qos_cs_enqueue(qos_cs_wait(St, nil), X)
        end
    end.

%% Admit parked producers in FIFO order while back-pressure is released, releasing their watch.
% local
% !caps: (!actors !try)
% -spec qos_cs_admit(qoschanst(V)) -> qoschanst(V).
qos_cs_admit(St) ->
    Pf0 = qoschanst_pfront(St),
    Pf = case (Pf0 =:= nil orelse Pf0 =:= []) of
        true -> lists:reverse(qoschanst_pback(St));
        false -> Pf0
    end,
    Pb = case (Pf0 =:= nil orelse Pf0 =:= []) of
        true -> nil;
        false -> qoschanst_pback(St)
    end,
    case ((Pf =:= nil orelse Pf =:= []) orelse al_truthy(qoschanst_bp(St))) of
        true -> St;
        false ->
            P = al_car(Pf),
            St1 = qos_cs_offer(qos_cs_park(St, al_cdr(Pf), Pb, al_wrap((qoschanst_npark(St) - 1))), qosparked_val(P)),
            qos_send(qosparked_reply_to(P), {qosrsent, qosparked_ref(P), {qosaccepted, qoschanst_depth(St1)}}),
            qos_send(qoschanst_watcher(St), {qosunwatch, qosparked_reply_to(P)}),
            qos_cs_admit(St1)
    end.

%% Persist a normalized item FIFO, so a non-empty FIFO always has a non-empty front to peek.
% local
% -spec qos_cs_norm(qoschanst(V)) -> qoschanst(V).
qos_cs_norm(St) ->
    case (al_null(qoschanst_front(St)) andalso (not al_null(qoschanst_back(St)))) of
        true -> qos_cs_items(St, lists:reverse(qoschanst_back(St)), nil, qoschanst_depth(St));
        false -> St
    end.

%% Pop the oldest item as (pair (list item) state), with an empty list when the FIFO is empty (so a
%% nil payload is never mistaken for emptiness), releasing back-pressure at the low watermark.
% local
% !caps: (!actors !try)
% -spec qos_cs_pop(qoschanst(V)) -> {list(V), qoschanst(V)}.
qos_cs_pop(St) ->
    Front0 = qoschanst_front(St),
    Front = case (Front0 =:= nil orelse Front0 =:= []) of
        true -> lists:reverse(qoschanst_back(St));
        false -> Front0
    end,
    Back = case (Front0 =:= nil orelse Front0 =:= []) of
        true -> nil;
        false -> qoschanst_back(St)
    end,
    case (Front =:= nil orelse Front =:= []) of
        true -> al_cons(nil, St);
        false ->
            D = al_wrap((qoschanst_depth(St) - 1)),
            St1 = qos_cs_items(St, al_cdr(Front), Back, D),
            Release = case al_truthy(qoschanst_bp(St1)) of true -> (D =< qoschanst_low(St1)); false -> nil end,
            St2 = qos_cs_flow(
                St1,
                case al_truthy(qoschanst_bp(St1)) of true -> (not al_truthy(Release)); false -> nil end,
                qos_bump(qoschanst_ctr(St1), "received", 1)
            ),
            al_cons([al_car(Front)], case al_truthy(Release) of
    true -> qos_cs_admit(St2);
    false -> St2
end)
    end.

%% Wake every parked producer with res and release its watch, returning how many were woken.
% local
% !caps: (!actors !try)
% -spec qos_wake_parked(list(qosparked(V)), qossendresult(), pid(), integer()) -> integer().
qos_wake_parked(Ps, Res, Watcher, N) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> N;
        false ->
            qos_send(qosparked_reply_to(al_car(Ps)), {qosrsent, qosparked_ref(al_car(Ps)), Res}),
            qos_send(Watcher, {qosunwatch, qosparked_reply_to(al_car(Ps))}),
            qos_wake_parked(al_cdr(Ps), Res, Watcher, al_wrap((N + 1)))
    end.

%% Wake the consumer's blocked take, if any, with res.
% local
% !caps: (!actors !try)
% -spec qos_wake_waiter(qoswaiter(V) | nil, qosrecvresult(V)) -> boolean().
qos_wake_waiter(W, Res) ->
    case (W =:= nil orelse W =:= []) of
        true -> nil;
        false ->
            qos_send(qoswaiter_reply_to(W), {qosritem, qoswaiter_ref(W), Res}),
            true
    end.

%% Remove the parked producer matching (ref, from), returning (pair found new-list).
% local
% -spec qos_unpark(list(qosparked(V)), integer(), pid(), list(qosparked(V))) -> {boolean(), list(qosparked(V))}.
qos_unpark(Ps, Ref, From, Pre) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> al_cons(nil, lists:reverse(Pre));
        false -> case ((qosparked_ref(al_car(Ps)) =:= Ref) andalso (qosparked_reply_to(al_car(Ps)) =:= From)) of
            true -> al_cons(true, (lists:reverse(Pre) ++ al_cdr(Ps)));
            false -> qos_unpark(al_cdr(Ps), Ref, From, al_cons(al_car(Ps), Pre))
        end
    end.

%% Drop every parked producer owned by a dead actor, returning (pair dropped-count kept-list).
% local
% -spec qos_prune(list(qosparked(V)), pid(), integer(), list(qosparked(V))) -> {integer(), list(qosparked(V))}.
qos_prune(Ps, Who, N, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> al_cons(N, lists:reverse(Acc));
        false -> case (qosparked_reply_to(al_car(Ps)) =:= Who) of
            true -> qos_prune(al_cdr(Ps), Who, al_wrap((N + 1)), Acc);
            false -> qos_prune(al_cdr(Ps), Who, N, al_cons(al_car(Ps), Acc))
        end
    end.

%% Bind c as the consumer and watch it so its death wakes blocked producers.
% local
% !caps: (!actors !try)
% -spec qos_cs_bind(qoschanst(V), pid()) -> qoschanst(V).
qos_cs_bind(St, C) ->
    qos_send(qoschanst_watcher(St), {qoswatch, C}),
    qos_cs_term(St, C, qoschanst_dead(St), qoschanst_closed(St)).

%% Telemetry snapshot of a broker.
% local
% -spec qos_cs_snapshot(qoschanst(V)) -> qoschanstats().
qos_cs_snapshot(St) ->
    al_put(al_put(al_put(al_put(al_put(al_put(al_put(al_put(qoschanst_ctr(St), "depth", qoschanst_depth(St)), "high", qoschanst_high(St)), "low", qoschanst_low(St)), "backpressure", case al_truthy(qoschanst_bp(St)) of
    true -> 1;
    false -> 0
end), "blocked", qoschanst_npark(St)), "waiting", case al_null(qoschanst_waiter(St)) of
    true -> 0;
    false -> 1
end), "dead", case al_truthy(qoschanst_dead(St)) of
    true -> 1;
    false -> 0
end), "closed", case al_truthy(qoschanst_closed(St)) of
    true -> 1;
    false -> 0
end).

%% Answer one put request according to the channel state; a blocking put that must wait is parked
%% and its producer watched, so a producer that dies while parked is pruned.
% local
% !caps: (!actors !try)
% -spec qos_cs_put(qoschanst(V), integer(), V, boolean(), pid()) -> qoschanst(V).
qos_cs_put(St, Ref, X, Block, From) ->
    case al_truthy(qoschanst_closed(St)) of
        true -> qos_send(From, {qosrsent, Ref, {qosclosed}}),
        St;
        false -> case al_truthy(qoschanst_dead(St)) of
            true -> qos_send(From, {qosrsent, Ref, {qosdeadconsumer}}),
            St;
            false -> case (not al_truthy(qoschanst_bp(St))) of
                true -> St1 = qos_cs_offer(St, X),
                qos_send(From, {qosrsent, Ref, {qosaccepted, qoschanst_depth(St1)}}),
                St1;
                false -> case al_truthy(Block) of
                    true -> qos_send(qoschanst_watcher(St), {qoswatch, From}),
                    qos_cs_park(
                        St,
                        qoschanst_pfront(St),
                        al_cons(make_qosparked(Ref, X, From), qoschanst_pback(St)),
                        al_wrap((qoschanst_npark(St) + 1))
                    );
                    false -> qos_send(From, {qosrsent, Ref, {qosfull, qoschanst_depth(St)}}),
                    qos_cs_bump(St, "full", 1)
                end
            end
        end
    end.

%% Answer one take request. Only the bound consumer may take (the first taker binds when nobody
%% is bound); others get QosRecvDenied. A dead or closed-and-empty channel answers QosRecvClosed.
%% The oldest item is removed only once its delivery succeeded, so a failed send never loses it.
% local
% !caps: (!actors !try)
% -spec qos_cs_take(qoschanst(V), integer(), boolean(), pid()) -> qoschanst(V).
qos_cs_take(St0, Ref, Block, From) ->
    C = qoschanst_consumer(St0),
    case al_truthy(qoschanst_dead(St0)) of
        true -> qos_send(From, {qosritem, Ref, {qosrecvclosed}}),
        St0;
        false -> case ((not (C =:= nil orelse C =:= [])) andalso (not (C =:= From))) of
            true -> qos_send(From, {qosritem, Ref, {qosrecvdenied}}),
            qos_cs_bump(St0, "denied", 1);
            false -> St = qos_cs_norm(
                case ((C =:= nil orelse C =:= []) andalso (not al_truthy(qoschanst_closed(St0)))) of
                    true -> qos_cs_bind(St0, From);
                    false -> St0
                end
            ),
            Front = qoschanst_front(St),
            case (not (Front =:= nil orelse Front =:= [])) of
                true -> case al_truthy(qos_send(From, {qosrgot, Ref, al_car(Front)})) of
                    true -> al_cdr(qos_cs_pop(St));
                    false -> St
                end;
                false -> case al_truthy(qoschanst_closed(St)) of
                    true -> qos_send(From, {qosritem, Ref, {qosrecvclosed}}),
                    St;
                    false -> case al_truthy(Block) of
                        true -> qos_cs_wait(St, make_qoswaiter(Ref, From));
                        false -> qos_send(From, {qosritem, Ref, {qosempty}}),
                        St
                    end
                end
            end
        end
    end.

%% React to a watched actor's death: the consumer's death drops queued items and wakes parked
%% producers with QosDeadConsumer; a dead producer's parked puts are pruned.
% local
% !caps: (!actors !try)
% -spec qos_cs_down(qoschanst(V), pid()) -> qoschanst(V).
qos_cs_down(St, Who) ->
    C = qoschanst_consumer(St),
    case ((not (C =:= nil orelse C =:= [])) andalso
        (C =:= Who) andalso
        (not al_truthy(qoschanst_dead(St)))) of
        true ->
            N = qos_wake_parked(qos_cs_parked(St), {qosdeadconsumer}, qoschanst_watcher(St), 0),
            Ctr = qos_bump(qos_bump(qoschanst_ctr(St), "dead_wakes", N), "dropped", qoschanst_depth(St)),
            St1 = qos_cs_wait(qos_cs_park(qos_cs_items(St, nil, nil, 0), nil, nil, 0), nil),
            qos_cs_term(qos_cs_flow(St1, nil, Ctr), C, true, qoschanst_closed(St1));
        false ->
            Pr = qos_prune(qos_cs_parked(St), Who, 0, nil),
            case (al_car(Pr) =:= 0) of
                true -> St;
                false ->
                    qos_cs_bump(
                        qos_cs_park(St, al_cdr(Pr), nil, al_wrap((qoschanst_npark(St) - al_car(Pr)))),
                        "pruned",
                        al_car(Pr)
                    )
            end
    end.

%% Close: wake parked producers with QosClosed and a blocked take with QosRecvClosed; queued items
%% stay receivable and the broker exits once the FIFO is empty.
% local
% !caps: (!actors !try)
% -spec qos_cs_close(qoschanst(V)) -> qoschanst(V).
qos_cs_close(St) ->
    qos_wake_parked(qos_cs_parked(St), {qosclosed}, qoschanst_watcher(St), 0),
    qos_wake_waiter(qoschanst_waiter(St), {qosrecvclosed}),
    qos_cs_term(
        qos_cs_wait(qos_cs_park(St, nil, nil, 0), nil),
        qoschanst_consumer(St),
        qoschanst_dead(St),
        true
    ).

%% Continue the broker loop, or exit (terminating the actor and, through its link, the watcher)
%% once the channel is closed and drained.
% local
% !caps: (!actors !try)
% -spec qos_chan_next(qoschanst(V)) -> atom().
qos_chan_next(St) ->
    case (al_truthy(qoschanst_closed(St)) andalso (qoschanst_depth(St) =:= 0)) of
        true -> closed;
        false -> qos_chan_loop(St)
    end.

%% Broker recv-match TCO loop.
% local
% !caps: (!actors !try)
% -spec qos_chan_loop(qoschanst(V)) -> atom().
qos_chan_loop(St) ->
    receive
        {qosput, Ref, X, Block, From} -> qos_chan_next(qos_cs_put(St, Ref, X, Block, From));
        {qosputcancel, Ref_1, From_1} -> Hit = qos_unpark(qos_cs_parked(St), Ref_1, From_1, nil),
        qos_send(From_1, {qosrcancelack, Ref_1, al_car(Hit)}),
        case al_truthy(al_car(Hit)) of
            true ->
                qos_send(qoschanst_watcher(St), {qosunwatch, From_1}),
                qos_chan_next(qos_cs_bump(qos_cs_park(St, al_cdr(Hit), nil, al_wrap((qoschanst_npark(St) - 1))), "timeouts", 1));
            false -> qos_chan_next(St)
        end;
        {qostake, Ref_2, Block_1, From_2} -> qos_chan_next(qos_cs_take(St, Ref_2, Block_1, From_2));
        {qostakecancel, Ref_3, From_3} -> W = qoschanst_waiter(St),
        Hit_1 = ((not (W =:= nil orelse W =:= [])) andalso
            (qoswaiter_ref(W) =:= Ref_3) andalso
            (qoswaiter_reply_to(W) =:= From_3)),
        qos_send(From_3, {qosrcancelack, Ref_3, Hit_1}),
        qos_chan_next(
            case al_truthy(Hit_1) of
                true -> qos_cs_bump(qos_cs_wait(St, nil), "timeouts", 1);
                false -> St
            end
        );
        {qosbind, Ref_4, C} -> Cur = qoschanst_consumer(St),
        case (al_truthy(qoschanst_dead(St)) orelse al_truthy(qoschanst_closed(St))) of
            true -> qos_send(C, {qosrbind, Ref_4, nil}),
            qos_chan_next(St);
            false -> case (Cur =:= nil orelse Cur =:= []) of
                true -> qos_send(C, {qosrbind, Ref_4, true}),
                qos_chan_next(qos_cs_bind(St, C));
                false -> case (Cur =:= C) of
                    true -> qos_send(C, {qosrbind, Ref_4, true}),
                    qos_chan_next(St);
                    false -> qos_send(C, {qosrbind, Ref_4, nil}),
                    qos_chan_next(qos_cs_bump(St, "bind_rejected", 1))
                end
            end
        end;
        {qoscstats, Ref_5, From_4} -> qos_send(From_4, {qosrstats, Ref_5, qos_cs_snapshot(St)}),
        qos_chan_next(St);
        {qoscclose, Ref_6, From_5} -> St1 = qos_cs_close(St),
        qos_send(From_5, {qosrack, Ref_6}),
        qos_chan_next(St1);
        {qoswatchdown, Who} -> qos_chan_next(qos_cs_down(St, Who));
        _ -> qos_chan_next(St)
    end.

%% Unlink every watched actor.
% local
% !caps: !actors
% -spec qos_unlink_all(list(pid())) -> boolean().
qos_unlink_all(Ps) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false ->
            acr_supervisor:unlink(al_car(Ps)),
            qos_unlink_all(al_cdr(Ps))
    end.

%% Death watcher loop: reference-counted trapped links to the consumer and parked producers report
%% each death to the broker; when the broker exits the watcher unlinks everyone and exits, so a
%% closed channel leaves no actor, link, or monitor behind.
% local
% !caps: (!actors !try)
% -spec qos_watch_loop(pid(), #{pid() => integer()}) -> atom().
qos_watch_loop(Broker, Cnt) ->
    receive
        {qoswatch, P} -> C = al_map_get_or(Cnt, P, 0),
        case (C =:= 0) of
            true -> acr_supervisor:link(P);
            false -> nil
        end,
        qos_watch_loop(Broker, al_put(Cnt, P, al_wrap((C + 1))));
        {qosunwatch, P_1} -> C_1 = al_map_get_or(Cnt, P_1, 0),
        case (C_1 =< 0) of
            true -> qos_watch_loop(Broker, Cnt);
            false -> case (C_1 =:= 1) of
                true -> acr_supervisor:unlink(P_1),
                qos_watch_loop(Broker, maps:remove(P_1, Cnt));
                false -> qos_watch_loop(Broker, al_put(Cnt, P_1, al_wrap((C_1 - 1))))
            end
        end;
        [exit, Q, _] when is_pid(Q) -> case (Q =:= Broker) of
            true -> qos_unlink_all(maps:keys(Cnt)),
            done;
            false -> case maps:is_key(Q, Cnt) of
                true -> qos_send(Broker, {qoswatchdown, Q}),
                qos_watch_loop(Broker, maps:remove(Q, Cnt));
                false -> qos_watch_loop(Broker, Cnt)
            end
        end;
        _ -> qos_watch_loop(Broker, Cnt)
    end.

%% Watcher entry: trap exits and link the broker (a broker that already exited reports noproc).
% local
% !caps: (!actors !try)
% -spec qos_watch_start(pid()) -> atom().
qos_watch_start(Broker) ->
    acr_supervisor:trap_exit(true),
    acr_supervisor:link(Broker),
    qos_watch_loop(Broker, #{}).

%% Create a bounded channel: back-pressure engages when depth reaches high (<= 0 uses
%% ALIEN_ACR_MBOX_WATERMARK under rt-qos, else 1024) and releases at low (clamped below high).
% !caps: (!fs-ro !actors !try)
% -spec qos_chan_new(integer(), integer()) -> pid().
qos_chan_new(High, Low) ->
    Wm = case (High > 0) of
        true -> 0;
        false -> qosconfig_mbox_watermark(qos_config())
    end,
    H = case (High > 0) of
        true -> High;
        false -> case (Wm > 0) of
            true -> Wm;
            false -> 1024
        end
    end,
    L = case (Low < 0) of
        true -> 0;
        false -> case (Low >= H) of
            true -> al_wrap((H - 1));
            false -> Low
        end
    end,
    spawn(fun() -> al_apply(fun() -> Me = self(),
    W = spawn(fun() -> al_apply(fun() -> qos_watch_start(Me) end, nil) end),
    qos_chan_loop(make_qoschanst(nil, nil, 0, H, L, nil, nil, nil, 0, nil, nil, W, nil, nil, #{})) end, nil) end).

%% Take an already-queued broker reply for ref without waiting: (pair :ok reply) or (pair :dead nil).
% local
% !caps: !actors
% -spec qos_cw_drain(integer()) -> {atom(), qoschanreply(V) | nil}.
qos_cw_drain(Ref) ->
    receive
        {qosrsent, R2, X} when (R2 =:= Ref) -> al_cons(':ok', {qosrsent, R2, X});
        {qosrgot, R2_1, X_1} when (R2_1 =:= Ref) -> al_cons(':ok', {qosrgot, R2_1, X_1});
        {qosrcancelack, R2_2, X_2} when (R2_2 =:= Ref) -> al_cons(':ok', {qosrcancelack, R2_2, X_2});
        {qosritem, R2_3, X_3} when (R2_3 =:= Ref) -> al_cons(':ok', {qosritem, R2_3, X_3});
        {qosrstats, R2_4, X_4} when (R2_4 =:= Ref) -> al_cons(':ok', {qosrstats, R2_4, X_4});
        {qosrbind, R2_5, X_5} when (R2_5 =:= Ref) -> al_cons(':ok', {qosrbind, R2_5, X_5});
        {qosrack, R2_6} when (R2_6 =:= Ref) -> al_cons(':ok', {qosrack, R2_6})
    after 0 ->
        [':dead']
    end.

%% Wait for the broker's next reply to ref until deadline-ns (< 0: no deadline), probing broker
%% liveness after each quiet slice; the wait rounds the remaining time up, so a sub-millisecond rest
%% never spins. Returns (pair :ok reply), (pair :timeout nil) only while the broker is alive, or (pair
%% :dead nil) once it is gone with nothing queued (a dead broker can admit nothing further).
% local
% !caps: (!io !actors)
% -spec qos_cw_wait(pid(), integer(), integer(), integer()) -> {atom(), qoschanreply(V) | nil}.
qos_cw_wait(Ch, Ref, Slice, Deadline) ->
    receive
        {qosrsent, R2, X} when (R2 =:= Ref) -> al_cons(':ok', {qosrsent, R2, X});
        {qosrgot, R2_1, X_1} when (R2_1 =:= Ref) -> al_cons(':ok', {qosrgot, R2_1, X_1});
        {qosrcancelack, R2_2, X_2} when (R2_2 =:= Ref) -> al_cons(':ok', {qosrcancelack, R2_2, X_2});
        {qosritem, R2_3, X_3} when (R2_3 =:= Ref) -> al_cons(':ok', {qosritem, R2_3, X_3});
        {qosrstats, R2_4, X_4} when (R2_4 =:= Ref) -> al_cons(':ok', {qosrstats, R2_4, X_4});
        {qosrbind, R2_5, X_5} when (R2_5 =:= Ref) -> al_cons(':ok', {qosrbind, R2_5, X_5});
        {qosrack, R2_6} when (R2_6 =:= Ref) -> al_cons(':ok', {qosrack, R2_6})
    after qos_slice_wait(Slice, Deadline) ->
        case ((Deadline >= 0) andalso (sys_time_ns() >= Deadline)) of
            true -> case al_truthy(qos_alive_p(Ch)) of
                true -> [':timeout'];
                false -> qos_cw_drain(Ref)
            end;
            false -> case al_truthy(qos_alive_p(Ch)) of
                true -> qos_cw_wait(Ch, Ref, qos_next_slice(Slice), Deadline);
                false -> qos_cw_drain(Ref)
            end
        end
    end.

%% Absolute deadline timeout-ms from now (clamped against i64 overflow), or -1 to wait without one.
% local
% !caps: !io
% -spec qos_deadline(integer()) -> integer().
qos_deadline(TimeoutMs) ->
    case (TimeoutMs < 0) of
        true -> -1;
        false -> al_wrap((sys_time_ns() + al_wrap((qos_bounded_ms(TimeoutMs) * 1000000))))
    end.

%% Send result carried by a reply, or QosClosed for anything else.
% local
% -spec qos_sent_of(qoschanreply(V) | nil) -> qossendresult().
qos_sent_of(Rep) ->
    case (Rep =:= nil orelse Rep =:= []) of
        true -> {qosclosed};
        false ->
            case Rep of
                {qosrsent, _, X} -> X;
                _ -> {qosclosed}
            end
    end.

%% Receive result carried by a reply, or QosRecvClosed for anything else.
% local
% -spec qos_item_of(qoschanreply(V) | nil) -> qosrecvresult(V).
qos_item_of(Rep) ->
    case (Rep =:= nil orelse Rep =:= []) of
        true -> {qosrecvclosed};
        false ->
            case Rep of
                {qosrgot, _, X} -> {qosgot, X};
                {qosritem, _, X_1} -> X_1;
                _ -> {qosrecvclosed}
            end
    end.

%% Settle a canceled put: wait for the broker's cancel ack (and the decision, which the broker sends
%% first when it already admitted or failed the put). Returns that decision, QosTimedOut only when
%% the broker confirmed the put was withdrawn, or QosClosed when it died before deciding, so a
%% timed-out value is never admitted behind the caller's back.
% local
% !caps: (!io !actors)
% -spec qos_send_settle(pid(), integer(), qossendresult() | nil, boolean()) -> qossendresult().
qos_send_settle(Ch, Ref, Got, Acked) ->
    W = qos_cw_wait(Ch, Ref, 25, -1),
    Rep = al_cdr(W),
    case ((not (al_car(W) =:= ':ok')) orelse (Rep =:= nil orelse Rep =:= [])) of
        true -> case (Got =:= nil orelse Got =:= []) of
            true -> {qosclosed};
            false -> Got
        end;
        false -> case Rep of
            {qosrsent, _, X} -> case al_truthy(Acked) of
                true -> X;
                false -> qos_send_settle(Ch, Ref, X, nil)
            end;
            {qosrcancelack, _, Canceled} -> case al_truthy(Canceled) of
                true -> {qostimedout};
                false -> case (not (Got =:= nil orelse Got =:= [])) of
                    true -> Got;
                    false -> qos_send_settle(Ch, Ref, nil, true)
                end
            end;
            _ -> qos_send_settle(Ch, Ref, Got, Acked)
        end
    end.

%% Settle a canceled take, like qos-send-settle: an item the broker handed over before the cancel
%% is returned, never silently consumed.
% local
% !caps: (!io !actors)
% -spec qos_recv_settle(pid(), integer(), qosrecvresult(V) | nil, boolean()) -> qosrecvresult(V).
qos_recv_settle(Ch, Ref, Got, Acked) ->
    W = qos_cw_wait(Ch, Ref, 25, -1),
    Rep = al_cdr(W),
    case ((not (al_car(W) =:= ':ok')) orelse (Rep =:= nil orelse Rep =:= [])) of
        true -> case (Got =:= nil orelse Got =:= []) of
            true -> {qosrecvclosed};
            false -> Got
        end;
        false -> case Rep of
            {qosrgot, _, X} -> case al_truthy(Acked) of
                true -> {qosgot, X};
                false -> qos_recv_settle(Ch, Ref, {qosgot, X}, nil)
            end;
            {qosritem, _, X_1} -> case al_truthy(Acked) of
                true -> X_1;
                false -> qos_recv_settle(Ch, Ref, X_1, nil)
            end;
            {qosrcancelack, _, Canceled} -> case al_truthy(Canceled) of
                true -> {qosrecvtimedout};
                false -> case (not (Got =:= nil orelse Got =:= [])) of
                    true -> Got;
                    false -> qos_recv_settle(Ch, Ref, nil, true)
                end
            end;
            _ -> qos_recv_settle(Ch, Ref, Got, Acked)
        end
    end.

%% Bind the calling actor as the channel's only consumer (its death wakes blocked producers with
%% QosDeadConsumer); t once the broker accepted, nil when another consumer is bound, the channel
%% is closed or dead, or the broker is gone.
% !caps: (!io !actors)
% -spec qos_chan_bind(pid()) -> boolean().
qos_chan_bind(Ch) ->
    Me = self(),
    Ref = qos_fresh_ref(),
    (Ch ! {qosbind, Ref, Me}),
    W = qos_cw_wait(Ch, Ref, 25, -1),
    Rep = al_cdr(W),
    case (Rep =:= nil orelse Rep =:= []) of
        true -> nil;
        false ->
            case Rep of
                {qosrbind, _, Ok} -> Ok;
                _ -> nil
            end
    end.

%% Non-blocking send: QosAccepted, QosFull while back-pressure is engaged, QosDeadConsumer, or
%% QosClosed (also when the broker is gone); it never parks, so it needs no cancellation.
% !caps: (!io !actors)
% -spec qos_try_send(pid(), V) -> qossendresult().
qos_try_send(Ch, X) ->
    Me = self(),
    Ref = qos_fresh_ref(),
    (Ch ! {qosput, Ref, X, nil, Me}),
    qos_sent_of(al_cdr(qos_cw_wait(Ch, Ref, 25, -1))).

%% Blocking send honoring back-pressure: waits (up to timeout-ms; < 0 waits forever) until the depth
%% falls to the low watermark, waking immediately with QosDeadConsumer or QosClosed. QosTimedOut
%% means the broker withdrew the value; a put admitted while the timeout raced reports QosAccepted.
% !caps: (!io !actors)
% -spec qos_send_backpressure(pid(), V, integer()) -> qossendresult().
qos_send_backpressure(Ch, X, TimeoutMs) ->
    Me = self(),
    Ref = qos_fresh_ref(),
    (Ch ! {qosput, Ref, X, true, Me}),
    W = qos_cw_wait(Ch, Ref, 25, qos_deadline(TimeoutMs)),
    case (al_car(W) =:= ':timeout') of
        true -> (Ch ! {qosputcancel, Ref, Me}),
        qos_send_settle(Ch, Ref, nil, nil);
        false -> qos_sent_of(al_cdr(W))
    end.

%% Receive the oldest item: timeout-ms 0 polls (QosEmpty), < 0 waits forever, otherwise waits up to
%% timeout-ms (QosRecvTimedOut, only once the broker withdrew the take). The first receiver becomes
%% the bound consumer; other actors get QosRecvDenied. A gone broker yields QosRecvClosed.
% !caps: (!io !actors)
% -spec qos_recv(pid(), integer()) -> qosrecvresult(V).
qos_recv(Ch, TimeoutMs) ->
    Me = self(),
    Ref = qos_fresh_ref(),
    (Ch ! {qostake, Ref, (not (TimeoutMs =:= 0)), Me}),
    W = qos_cw_wait(
        Ch,
        Ref,
        25,
        case (TimeoutMs > 0) of
            true -> qos_deadline(TimeoutMs);
            false -> -1
        end
    ),
    case (al_car(W) =:= ':timeout') of
        true -> (Ch ! {qostakecancel, Ref, Me}),
        qos_recv_settle(Ch, Ref, nil, nil);
        false -> qos_item_of(al_cdr(W))
    end.

%% Channel telemetry snapshot (an empty map when the broker is gone).
% !caps: (!io !actors)
% -spec qos_chan_stats(pid()) -> qoschanstats().
qos_chan_stats(Ch) ->
    Me = self(),
    Ref = qos_fresh_ref(),
    (Ch ! {qoscstats, Ref, Me}),
    Rep = al_cdr(qos_cw_wait(Ch, Ref, 25, -1)),
    case (Rep =:= nil orelse Rep =:= []) of
        true -> #{};
        false ->
            case Rep of
                {qosrstats, _, S} -> S;
                _ -> #{}
            end
    end.

%% Close the channel: blocked producers get QosClosed, a blocked take QosRecvClosed, later sends
%% fail, queued items stay receivable, and the broker (with its watcher) exits once drained.
%% t once closed (including when the broker was already gone).
% !caps: (!io !actors)
% -spec qos_chan_close(pid()) -> boolean().
qos_chan_close(Ch) ->
    Me = self(),
    Ref = qos_fresh_ref(),
    (Ch ! {qoscclose, Ref, Me}),
    qos_cw_wait(Ch, Ref, 25, -1),
    true.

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

al_sub({al_vec, L}, I, J) -> {al_vec, lists:sublist(L, I + 1, J - I)};
al_sub(L, I, J) when is_list(L) -> lists:sublist(L, I + 1, J - I).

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

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

