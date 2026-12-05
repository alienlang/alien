% [Alien pure view (erlang) | 91 fns, 16 structs | 16 effectful]
% effects: spawn=1
-module(acr_chaos).
-export([chaos_rng_new/1, chaos_rng_splitmix/1, chaos_rng_next64/1, chaos_rng_next/1, chaos_rng_range/3, chaos_rng_prob/2, chaos_rng_chance/2, sim_clock_new/1, sim_clock_now/1, sim_clock_pending/1, sim_clock_schedule_at/5, sim_clock_schedule/5, sim_clock_pop/1, chaos_clock_cancel/2, sim_clock_advance/2, fault_config_default/0, fault_config_make/5, sim_world_new/2, sim_world_now/1, sim_world_step_count/1, sim_world_pending/1, sim_world_trace/1, sim_world_set_skew/3, sim_world_node_time/2, chaos_partition_oneway/3, chaos_partition/3, chaos_heal_oneway/3, chaos_heal/3, chaos_heal_all/1, chaos_is_partitioned/3, chaos_crash/2, chaos_restart/2, chaos_is_crashed/2, sim_world_send/4, sim_world_schedule_timer/4, sim_world_step/1, sim_trace_equal/2, sim_trace_format/1, chaos_check_seeds/7, chaos_apply_fault/2, chaos_schedule_step/2, chaos_shrink/2, chaos_proxy_start/2, chaos_proxy_register/3, chaos_proxy_send/4, chaos_proxy_partition/3, chaos_proxy_partition_oneway/3, chaos_proxy_heal/3, chaos_proxy_heal_oneway/3, chaos_proxy_stats/1, chaos_proxy_stop/1]).
-export_type([chaosnodepid/0, chaosproxypid/0]).

%% SplitMix64 state uses two unsigned 32-bit limbs, avoiding raw-i64 struct range guards.
-record(chaosrng, {hi, lo}).

%% Stable priority timer entry; seq breaks equal-deadline ties in insertion order.
-record(simtimer, {fire_ms, seq, node, tag, payload}).

%% Immutable monotonic time and sorted timer queue, advancing directly to the next deadline.
-record(simclock, {now_ms, next_seq, queue}).

%% Percent probabilities and inclusive latency bounds; reorder adds extra latency.
-record(faultconfig, {drop_pct, dup_pct, min_delay_ms, max_delay_ms, reorder_pct}).

%% Virtual event identity survives delays and determines FIFO ties.
-record(simevent, {deliver_ms, seq, kind, src, dst, payload}).

%% Dispatches preserve exact application payload bytes; fault records serialize their control arguments.
-record(traceentry, {step, virtual_ms, kind, src, dst, payload}).

%% Persistent complete simulator state. No map iteration or host entropy influences dispatch.
-record(simworld, {now_ms, step, next_seq, rng, cfg, queue, partitions, crashed, clock_skew, trace_rev}).

%% Exact first failure, or ok with sentinel seed -1 when every checked run passes.
-record(checkresult, {ok, seed, step, trace, detail}).

%% Faults apply before dispatch at-step; delay/drop select queued messages by directed link.
-record(faultop, {at_step, kind, a, b, param}).

%% Shrinker result reports reproduction and predicate evaluations, never claiming global minimality.
-record(shrinkresult, {reproduced, orig_len, min_len, evals, schedule}).

%% Routed application envelope shared by all registered actors.
-record(chaosenvelope, {from, to, payload}).

%% Live routing counters count attempted delivery, drops, partition blocks, delayed sends, and dead targets.
-record(chaosproxystats, {delivered, dropped, partitioned, delayed, dropped_dead}).

%% Correlated control acknowledgement carrying the caller's request ref and status tag.
-record(chaosproxyack, {ref, status}).

%% Correlated stats response carrying the caller's request ref and counter snapshot.
-record(chaosproxystatsreply, {ref, stats}).

%% Pending live envelope priority; wall deadlines are not a deterministic replay guarantee.
-record(proxypending, {due_ms, seq, from, to, payload}).

%% Chronological public trace, stored reversed inside worlds for O(1) recording.
%% -type simtrace() :: list(traceentry()).

%% Replay schedules use nonnegative nondecreasing dispatch indexes, not stable event identities.
%% -type faultschedule() :: list(faultop()).

%% Wave-T9A typed target mailbox, never an erased pid.
-type chaosnodepid() :: pid().

%% Control response mailbox is separate from the target application mailbox.
%% -type chaosproxyreply() :: chaosproxyack() | chaosproxystatsreply().

%% Typed live proxy protocol; serialized controls form barriers for earlier sends from the same caller.
%% -type chaosproxymsg() :: {proxyregister, string(), chaosnodepid(), integer(), pid()} | {proxysend, string(), string(), string()} | {proxypartition, string(), string(), integer(), pid()} | {proxypartitiononeway, string(), string(), integer(), pid()} | {proxyheal, string(), string(), integer(), pid()} | {proxyhealoneway, string(), string(), integer(), pid()} | {proxystats, integer(), pid()} | {proxystop, integer(), pid()}.

%% Typed proxy actor mailbox.
-type chaosproxypid() :: pid().

%% Deterministic concurrency simulation and schedule reduction, with an opt-in live ACR proxy.
%% Pure simulation has no host dependencies. Live routing requires --acr and !actors/!io.
% module acr_chaos

make_chaosrng(Hi, Lo) -> #chaosrng{hi = Hi, lo = Lo}.
chaosrng_p(X) -> is_record(X, chaosrng).
chaosrng_hi(#chaosrng{hi = Val}) -> Val.
chaosrng_with_hi(Rec, Val) -> Rec#chaosrng{hi = Val}.
chaosrng_lo(#chaosrng{lo = Val}) -> Val.
chaosrng_with_lo(Rec, Val) -> Rec#chaosrng{lo = Val}.

%% XOR two unsigned 64-bit words, keeping each limb fixnum-safe.
% local
% -spec xor64(chaosrng(), chaosrng()) -> chaosrng().
xor64(A, B) ->
    make_chaosrng((chaosrng_hi(A) bxor chaosrng_hi(B)), (chaosrng_lo(A) bxor chaosrng_lo(B))).

%% Logical right shift by 1..31 bits across the unsigned limb boundary.
% local
% -spec shr64(chaosrng(), integer()) -> chaosrng().
shr64(A, N) ->
    make_chaosrng(
        (chaosrng_hi(A) bsr (N band 63)),
        ((chaosrng_lo(A) bsr (N band 63)) bor (al_wrap((chaosrng_hi(A) bsl (al_wrap((32 - N)) band 63))) band 4294967295))
    ).

%% Multiply modulo 2^64 using 16-bit schoolbook limbs; intermediates fit in 34 bits.
% local
% -spec mul64(chaosrng(), chaosrng()) -> chaosrng().
mul64(A, B) ->
    A0 = (chaosrng_lo(A) band 65535),
    A1 = (chaosrng_lo(A) bsr 16),
    A2 = (chaosrng_hi(A) band 65535),
    A3 = (chaosrng_hi(A) bsr 16),
    B0 = (chaosrng_lo(B) band 65535),
    B1 = (chaosrng_lo(B) bsr 16),
    B2 = (chaosrng_hi(B) band 65535),
    B3 = (chaosrng_hi(B) bsr 16),
    C0 = (A0 * B0),
    C1 = (((A1 * B0) + (A0 * B1)) + (C0 bsr 16)),
    C2 = ((((A2 * B0) + (A1 * B1)) + (A0 * B2)) + (C1 bsr 16)),
    C3 = (((((A3 * B0) + (A2 * B1)) + (A1 * B2)) + (A0 * B3)) + (C2 bsr 16)),
    make_chaosrng(
        ((C2 band 65535) bor al_wrap(((C3 band 65535) bsl 16))),
        ((C0 band 65535) bor al_wrap(((C1 band 65535) bsl 16)))
    ).

%% Standard SplitMix64 avalanche with the published multipliers and logical shifts.
% local
% -spec mix64(chaosrng()) -> chaosrng().
mix64(Z) ->
    A = mul64(xor64(Z, shr64(Z, 30)), make_chaosrng(3210233709, 484763065)),
    B = mul64(xor64(A, shr64(A, 27)), make_chaosrng(2496678331, 321982955)),
    xor64(B, shr64(B, 31)).

%% Preserve signed seed bits, sign-extending negative guarded Alien i64 seeds into 64-bit state.
% -spec chaos_rng_new(integer()) -> chaosrng().
chaos_rng_new(Seed) ->
    make_chaosrng(((Seed bsr 32) band 4294967295), (Seed band 4294967295)).

%% Add the SplitMix64 Weyl increment with explicit carry and modulo-32-bit limb masking.
% local
% -spec advance64(chaosrng()) -> chaosrng().
advance64(Rng) ->
    Lo = (chaosrng_lo(Rng) + 2135587861),
    make_chaosrng(
        (((chaosrng_hi(Rng) + 2654435769) + (Lo bsr 32)) band 4294967295),
        (Lo band 4294967295)
    ).

%% Expose the exact first standard unsigned SplitMix64 output as (hi, lo) limbs.
% -spec chaos_rng_splitmix(integer()) -> chaosrng().
chaos_rng_splitmix(Seed) ->
    mix64(advance64(chaos_rng_new(Seed))).

%% Return the exact unsigned 64-bit output limbs plus next state, without losing low output bits.
% -spec chaos_rng_next64(chaosrng()) -> {chaosrng(), chaosrng()}.
chaos_rng_next64(Rng) ->
    S = advance64(Rng),
    al_cons(mix64(S), S).

%% Advance the full 64-bit stream; return its top 60 bits as a guarded fixnum sample plus next state.
% -spec chaos_rng_next(chaosrng()) -> {integer(), chaosrng()}.
chaos_rng_next(Rng) ->
    P = chaos_rng_next64(Rng),
    Out = al_car(P),
    al_cons((al_wrap((chaosrng_hi(Out) bsl 28)) bor (chaosrng_lo(Out) bsr 4)), al_cdr(P)).

%% Reject the short modulo tail so bounded fixnum samples are unbiased.
% local
% -spec range_loop(chaosrng(), integer(), integer(), integer()) -> {integer(), chaosrng()}.
range_loop(Rng, Lo, Span, Limit) ->
    P = chaos_rng_next(Rng),
    case (al_car(P) =< Limit) of
        true -> al_cons((Lo + al_mod(al_car(P), Span)), al_cdr(P));
        false -> range_loop(al_cdr(P), Lo, Span, Limit)
    end.

%% Sample inclusive fixnum bounds; spans exceeding the guarded fixnum maximum fail explicitly.
% -spec chaos_rng_range(chaosrng(), integer(), integer()) -> {integer(), chaosrng()}.
chaos_rng_range(Rng, Lo, Hi) ->
    case (Hi =< Lo) of
        true -> al_cons(Lo, Rng);
        false ->
            Span = ((Hi - Lo) + 1),
            case (Span > 1152921504606846975) of
                true -> error("chaos-rng-range: span exceeds fixnum maximum");
                false -> range_loop(Rng, Lo, Span, ((al_div(1152921504606846976, Span) * Span) - 1))
            end
    end.

%% Sample a clamped percent probability; endpoints consume no randomness.
% -spec chaos_rng_prob(chaosrng(), integer()) -> {boolean(), chaosrng()}.
chaos_rng_prob(Rng, Pct) ->
    case (Pct =< 0) of
        true -> al_cons(nil, Rng);
        false -> case (Pct >= 100) of
            true -> al_cons(true, Rng);
            false -> P = chaos_rng_range(Rng, 0, 99),
            al_cons((al_car(P) < Pct), al_cdr(P))
        end
    end.

%% Sample a clamped per-thousand probability; endpoints consume no randomness.
% -spec chaos_rng_chance(chaosrng(), integer()) -> {boolean(), chaosrng()}.
chaos_rng_chance(Rng, Permille) ->
    case (Permille =< 0) of
        true -> al_cons(nil, Rng);
        false -> case (Permille >= 1000) of
            true -> al_cons(true, Rng);
            false -> P = chaos_rng_range(Rng, 0, 999),
            al_cons((al_car(P) < Permille), al_cdr(P))
        end
    end.

make_simtimer(FireMs, Seq, Node, Tag, Payload) -> #simtimer{fire_ms = FireMs, seq = Seq, node = Node, tag = Tag, payload = Payload}.
simtimer_p(X) -> is_record(X, simtimer).
simtimer_fire_ms(#simtimer{fire_ms = Val}) -> Val.
simtimer_with_fire_ms(Rec, Val) -> Rec#simtimer{fire_ms = Val}.
simtimer_seq(#simtimer{seq = Val}) -> Val.
simtimer_with_seq(Rec, Val) -> Rec#simtimer{seq = Val}.
simtimer_node(#simtimer{node = Val}) -> Val.
simtimer_with_node(Rec, Val) -> Rec#simtimer{node = Val}.
simtimer_tag(#simtimer{tag = Val}) -> Val.
simtimer_with_tag(Rec, Val) -> Rec#simtimer{tag = Val}.
simtimer_payload(#simtimer{payload = Val}) -> Val.
simtimer_with_payload(Rec, Val) -> Rec#simtimer{payload = Val}.

make_simclock(NowMs, NextSeq, Queue) -> #simclock{now_ms = NowMs, next_seq = NextSeq, queue = Queue}.
simclock_p(X) -> is_record(X, simclock).
simclock_now_ms(#simclock{now_ms = Val}) -> Val.
simclock_with_now_ms(Rec, Val) -> Rec#simclock{now_ms = Val}.
simclock_next_seq(#simclock{next_seq = Val}) -> Val.
simclock_with_next_seq(Rec, Val) -> Rec#simclock{next_seq = Val}.
simclock_queue(#simclock{queue = Val}) -> Val.
simclock_with_queue(Rec, Val) -> Rec#simclock{queue = Val}.

%% Restore a scanned reverse prefix without non-tail recursion.
% local
% -spec rev_append(list(A), list(A)) -> list(A).
rev_append(Pre, Xs) ->
    case (Pre =:= nil orelse Pre =:= []) of
        true -> Xs;
        false -> rev_append(al_cdr(Pre), al_cons(al_car(Pre), Xs))
    end.

%% Stable priority insertion keeps all timer deadlines ordered.
% local
% -spec timer_insert(simtimer(), list(simtimer()), list(simtimer())) -> list(simtimer()).
timer_insert(Item, Q, Acc) ->
    case (Q =:= nil orelse Q =:= []) of
        true -> rev_append(Acc, [Item]);
        false -> case (simtimer_fire_ms(Item) < simtimer_fire_ms(al_car(Q))) of
            true -> rev_append(Acc, al_cons(Item, Q));
            false -> timer_insert(Item, al_cdr(Q), al_cons(al_car(Q), Acc))
        end
    end.

%% Add two nonnegative 61-bit fixnums, saturating at i64 max (2^60 - 1) so virtual clocks never overflow.
% local
% -spec sat_add_nonneg(integer(), integer()) -> integer().
sat_add_nonneg(A, B) ->
    case (B > al_wrap((1152921504606846975 - A))) of
        true -> 1152921504606846975;
        false -> al_wrap((A + B))
    end.

%% Add a nonnegative virtual clock and a signed skew, saturating at i64 max without BigInt promotion.
% local
% -spec sat_add_signed(integer(), integer()) -> integer().
sat_add_signed(A, B) ->
    case (B >= 0) of
        true -> sat_add_nonneg(A, B);
        false -> al_wrap((A + B))
    end.

%% Start at a nonnegative virtual millisecond timestamp.
% -spec sim_clock_new(integer()) -> simclock().
sim_clock_new(Start) ->
    make_simclock(
        case (Start < 0) of
            true -> 0;
            false -> Start
        end,
        0,
        nil
    ).

%% Expose the monotonic timestamp, not wall time.
% -spec sim_clock_now(simclock()) -> integer().
sim_clock_now(Clk) ->
    simclock_now_ms(Clk).

%% Count queued timers, including deadlines already passed by explicit advance.
% -spec sim_clock_pending(simclock()) -> integer().
sim_clock_pending(Clk) ->
    al_len(simclock_queue(Clk)).

%% Clamp past deadlines to now and preserve FIFO order for ties.
% -spec sim_clock_schedule_at(simclock(), integer(), string(), atom(), string()) -> simclock().
sim_clock_schedule_at(Clk, AtMs, Node, Tag, Payload) ->
    Now = simclock_now_ms(Clk),
    Fire = case (AtMs < Now) of
        true -> Now;
        false -> AtMs
    end,
    Seq = simclock_next_seq(Clk),
    make_simclock(
        Now,
        (Seq + 1),
        timer_insert(make_simtimer(Fire, Seq, Node, Tag, Payload), simclock_queue(Clk), nil)
    ).

%% Schedule relative to now; negative delays are immediate and huge delays saturate at i64 max.
% -spec sim_clock_schedule(simclock(), integer(), string(), atom(), string()) -> simclock().
sim_clock_schedule(Clk, Delay, Node, Tag, Payload) ->
    sim_clock_schedule_at(
        Clk,
        sat_add_nonneg(
            sim_clock_now(Clk),
            case (Delay < 0) of
                true -> 0;
                false -> Delay
            end
        ),
        Node,
        Tag,
        Payload
    ).

%% Pop one timer and jump to its deadline; empty queues return nil without changing time.
% -spec sim_clock_pop(simclock()) -> {simtimer() | nil, simclock()}.
sim_clock_pop(Clk) ->
    Q = simclock_queue(Clk),
    case (Q =:= nil orelse Q =:= []) of
        true -> al_cons(nil, Clk);
        false ->
            Fire = simtimer_fire_ms(al_car(Q)),
            Now = sim_clock_now(Clk),
            al_cons(al_car(Q), make_simclock(
    case (Fire > Now) of
        true -> Fire;
        false -> Now
    end,
    simclock_next_seq(Clk),
    al_cdr(Q)
))
    end.

%% Tail-recursively remove all timers matching seq while preserving deadline order.
% local
% -spec timer_remove_seq(integer(), list(simtimer()), list(simtimer())) -> list(simtimer()).
timer_remove_seq(Seq, Q, Acc) ->
    case (Q =:= nil orelse Q =:= []) of
        true -> lists:reverse(Acc);
        false -> case (simtimer_seq(al_car(Q)) == Seq) of
            true -> timer_remove_seq(Seq, al_cdr(Q), Acc);
            false -> timer_remove_seq(Seq, al_cdr(Q), al_cons(al_car(Q), Acc))
        end
    end.

%% Cancel exactly the timer identity returned by simtimer-seq; unknown identities leave the clock unchanged.
% -spec chaos_clock_cancel(simclock(), integer()) -> simclock().
chaos_clock_cancel(Clk, Seq) ->
    make_simclock(
        simclock_now_ms(Clk),
        simclock_next_seq(Clk),
        timer_remove_seq(Seq, simclock_queue(Clk), nil)
    ).

%% Advance monotonically without discarding overdue timers, saturating at i64 max.
% -spec sim_clock_advance(simclock(), integer()) -> simclock().
sim_clock_advance(Clk, Delta) ->
    make_simclock(
        sat_add_nonneg(
            sim_clock_now(Clk),
            case (Delta < 0) of
                true -> 0;
                false -> Delta
            end
        ),
        simclock_next_seq(Clk),
        simclock_queue(Clk)
    ).

make_faultconfig(DropPct, DupPct, MinDelayMs, MaxDelayMs, ReorderPct) -> #faultconfig{drop_pct = DropPct, dup_pct = DupPct, min_delay_ms = MinDelayMs, max_delay_ms = MaxDelayMs, reorder_pct = ReorderPct}.
faultconfig_p(X) -> is_record(X, faultconfig).
faultconfig_drop_pct(#faultconfig{drop_pct = Val}) -> Val.
faultconfig_with_drop_pct(Rec, Val) -> Rec#faultconfig{drop_pct = Val}.
faultconfig_dup_pct(#faultconfig{dup_pct = Val}) -> Val.
faultconfig_with_dup_pct(Rec, Val) -> Rec#faultconfig{dup_pct = Val}.
faultconfig_min_delay_ms(#faultconfig{min_delay_ms = Val}) -> Val.
faultconfig_with_min_delay_ms(Rec, Val) -> Rec#faultconfig{min_delay_ms = Val}.
faultconfig_max_delay_ms(#faultconfig{max_delay_ms = Val}) -> Val.
faultconfig_with_max_delay_ms(Rec, Val) -> Rec#faultconfig{max_delay_ms = Val}.
faultconfig_reorder_pct(#faultconfig{reorder_pct = Val}) -> Val.
faultconfig_with_reorder_pct(Rec, Val) -> Rec#faultconfig{reorder_pct = Val}.

make_simevent(DeliverMs, Seq, Kind, Src, Dst, Payload) -> #simevent{deliver_ms = DeliverMs, seq = Seq, kind = Kind, src = Src, dst = Dst, payload = Payload}.
simevent_p(X) -> is_record(X, simevent).
simevent_deliver_ms(#simevent{deliver_ms = Val}) -> Val.
simevent_with_deliver_ms(Rec, Val) -> Rec#simevent{deliver_ms = Val}.
simevent_seq(#simevent{seq = Val}) -> Val.
simevent_with_seq(Rec, Val) -> Rec#simevent{seq = Val}.
simevent_kind(#simevent{kind = Val}) -> Val.
simevent_with_kind(Rec, Val) -> Rec#simevent{kind = Val}.
simevent_src(#simevent{src = Val}) -> Val.
simevent_with_src(Rec, Val) -> Rec#simevent{src = Val}.
simevent_dst(#simevent{dst = Val}) -> Val.
simevent_with_dst(Rec, Val) -> Rec#simevent{dst = Val}.
simevent_payload(#simevent{payload = Val}) -> Val.
simevent_with_payload(Rec, Val) -> Rec#simevent{payload = Val}.

make_traceentry(Step, VirtualMs, Kind, Src, Dst, Payload) -> #traceentry{step = Step, virtual_ms = VirtualMs, kind = Kind, src = Src, dst = Dst, payload = Payload}.
traceentry_p(X) -> is_record(X, traceentry).
traceentry_step(#traceentry{step = Val}) -> Val.
traceentry_with_step(Rec, Val) -> Rec#traceentry{step = Val}.
traceentry_virtual_ms(#traceentry{virtual_ms = Val}) -> Val.
traceentry_with_virtual_ms(Rec, Val) -> Rec#traceentry{virtual_ms = Val}.
traceentry_kind(#traceentry{kind = Val}) -> Val.
traceentry_with_kind(Rec, Val) -> Rec#traceentry{kind = Val}.
traceentry_src(#traceentry{src = Val}) -> Val.
traceentry_with_src(Rec, Val) -> Rec#traceentry{src = Val}.
traceentry_dst(#traceentry{dst = Val}) -> Val.
traceentry_with_dst(Rec, Val) -> Rec#traceentry{dst = Val}.
traceentry_payload(#traceentry{payload = Val}) -> Val.
traceentry_with_payload(Rec, Val) -> Rec#traceentry{payload = Val}.

make_simworld(NowMs, Step, NextSeq, Rng, Cfg, Queue, Partitions, Crashed, ClockSkew, TraceRev) -> #simworld{now_ms = NowMs, step = Step, next_seq = NextSeq, rng = Rng, cfg = Cfg, queue = Queue, partitions = Partitions, crashed = Crashed, clock_skew = ClockSkew, trace_rev = TraceRev}.
simworld_p(X) -> is_record(X, simworld).
simworld_now_ms(#simworld{now_ms = Val}) -> Val.
simworld_with_now_ms(Rec, Val) -> Rec#simworld{now_ms = Val}.
simworld_step(#simworld{step = Val}) -> Val.
simworld_with_step(Rec, Val) -> Rec#simworld{step = Val}.
simworld_next_seq(#simworld{next_seq = Val}) -> Val.
simworld_with_next_seq(Rec, Val) -> Rec#simworld{next_seq = Val}.
simworld_rng(#simworld{rng = Val}) -> Val.
simworld_with_rng(Rec, Val) -> Rec#simworld{rng = Val}.
simworld_cfg(#simworld{cfg = Val}) -> Val.
simworld_with_cfg(Rec, Val) -> Rec#simworld{cfg = Val}.
simworld_queue(#simworld{queue = Val}) -> Val.
simworld_with_queue(Rec, Val) -> Rec#simworld{queue = Val}.
simworld_partitions(#simworld{partitions = Val}) -> Val.
simworld_with_partitions(Rec, Val) -> Rec#simworld{partitions = Val}.
simworld_crashed(#simworld{crashed = Val}) -> Val.
simworld_with_crashed(Rec, Val) -> Rec#simworld{crashed = Val}.
simworld_clock_skew(#simworld{clock_skew = Val}) -> Val.
simworld_with_clock_skew(Rec, Val) -> Rec#simworld{clock_skew = Val}.
simworld_trace_rev(#simworld{trace_rev = Val}) -> Val.
simworld_with_trace_rev(Rec, Val) -> Rec#simworld{trace_rev = Val}.

make_checkresult(Ok, Seed, Step, Trace, Detail) -> #checkresult{ok = Ok, seed = Seed, step = Step, trace = Trace, detail = Detail}.
checkresult_p(X) -> is_record(X, checkresult).
checkresult_ok(#checkresult{ok = Val}) -> Val.
checkresult_with_ok(Rec, Val) -> Rec#checkresult{ok = Val}.
checkresult_seed(#checkresult{seed = Val}) -> Val.
checkresult_with_seed(Rec, Val) -> Rec#checkresult{seed = Val}.
checkresult_step(#checkresult{step = Val}) -> Val.
checkresult_with_step(Rec, Val) -> Rec#checkresult{step = Val}.
checkresult_trace(#checkresult{trace = Val}) -> Val.
checkresult_with_trace(Rec, Val) -> Rec#checkresult{trace = Val}.
checkresult_detail(#checkresult{detail = Val}) -> Val.
checkresult_with_detail(Rec, Val) -> Rec#checkresult{detail = Val}.

%% Length framing avoids link collisions when node names themselves contain arrows or delimiters.
% local
% -spec link_key(string(), string()) -> string().
link_key(A, B) ->
    (al_str(al_len(A)) ++ ":" ++ A ++ B).

%% Clamp percent parameters at their public boundary.
% local
% -spec pct(integer()) -> integer().
pct(X) ->
    case (X < 0) of
        true -> 0;
        false -> case (X > 100) of
            true -> 100;
            false -> X
        end
    end.

%% Fault-free fixed one-millisecond transport.
% -spec fault_config_default() -> faultconfig().
fault_config_default() ->
    make_faultconfig(0, 0, 1, 1, 0).

%% Canonicalize public probabilities and negative/reversed latency bounds.
% -spec fault_config_make(integer(), integer(), integer(), integer(), integer()) -> faultconfig().
fault_config_make(Drop, Dup, MinMs, MaxMs, Reorder) ->
    Lo = case (MinMs < 0) of
        true -> 0;
        false -> MinMs
    end,
    make_faultconfig(
        pct(Drop),
        pct(Dup),
        Lo,
        case (MaxMs < Lo) of
            true -> Lo;
            false -> MaxMs
        end,
        pct(Reorder)
    ).

%% Seed a fresh persistent network without external entropy.
% -spec sim_world_new(integer(), faultconfig()) -> simworld().
sim_world_new(Seed, Cfg) ->
    make_simworld(0, 0, 0, chaos_rng_new(Seed), Cfg, nil, #{}, #{}, #{}, nil).

%% Expose global virtual time, unaffected by node skew.
% -spec sim_world_now(simworld()) -> integer().
sim_world_now(W) ->
    simworld_now_ms(W).

%% Count dispatched queue entries, including blocked arrivals.
% -spec sim_world_step_count(simworld()) -> integer().
sim_world_step_count(W) ->
    simworld_step(W).

%% Count queued messages and timers.
% -spec sim_world_pending(simworld()) -> integer().
sim_world_pending(W) ->
    al_len(simworld_queue(W)).

%% Return chronological immutable records.
% -spec sim_world_trace(simworld()) -> simtrace().
sim_world_trace(W) ->
    lists:reverse(simworld_trace_rev(W)).

%% Record control faults and dispatches without advancing the dispatch step.
% local
% -spec record(simworld(), atom(), string(), string(), string()) -> simworld().
record(W, Kind, A, B, Payload) ->
    make_simworld(
        simworld_now_ms(W),
        simworld_step(W),
        simworld_next_seq(W),
        simworld_rng(W),
        simworld_cfg(W),
        simworld_queue(W),
        simworld_partitions(W),
        simworld_crashed(W),
        simworld_clock_skew(W),
        al_cons(make_traceentry(simworld_step(W), simworld_now_ms(W), Kind, A, B, Payload), simworld_trace_rev(W))
    ).

%% Replace network partitions while retaining every other world component.
% local
% -spec set_parts(simworld(), #{string() => boolean()}) -> simworld().
set_parts(W, Parts) ->
    make_simworld(
        simworld_now_ms(W),
        simworld_step(W),
        simworld_next_seq(W),
        simworld_rng(W),
        simworld_cfg(W),
        simworld_queue(W),
        Parts,
        simworld_crashed(W),
        simworld_clock_skew(W),
        simworld_trace_rev(W)
    ).

%% Set and trace local skew; it never changes the global scheduler's monotonic ordering.
% -spec sim_world_set_skew(simworld(), string(), integer()) -> simworld().
sim_world_set_skew(W, Node, Skew) ->
    record(
        make_simworld(
            simworld_now_ms(W),
            simworld_step(W),
            simworld_next_seq(W),
            simworld_rng(W),
            simworld_cfg(W),
            simworld_queue(W),
            simworld_partitions(W),
            simworld_crashed(W),
            al_put(simworld_clock_skew(W), Node, Skew),
            simworld_trace_rev(W)
        ),
        skew,
        Node,
        Node,
        al_str(Skew)
    ).

%% Local perceived time may be negative; positive overflow saturates at i64 max.
% -spec sim_world_node_time(simworld(), string()) -> integer().
sim_world_node_time(W, Node) ->
    sat_add_signed(sim_world_now(W), al_map_get_or(simworld_clock_skew(W), Node, 0)).

%% Block a directed link, without blocking reverse traffic.
% -spec chaos_partition_oneway(simworld(), string(), string()) -> simworld().
chaos_partition_oneway(W, A, B) ->
    record(
        set_parts(W, al_put(simworld_partitions(W), link_key(A, B), true)),
        'partition-oneway',
        A,
        B,
        ""
    ).

%% Block both directed links atomically.
% -spec chaos_partition(simworld(), string(), string()) -> simworld().
chaos_partition(W, A, B) ->
    record(
        set_parts(W, al_put(al_put(simworld_partitions(W), link_key(A, B), true), link_key(B, A), true)),
        partition,
        A,
        B,
        ""
    ).

%% Heal only the selected direction, retaining reverse-link isolation.
% -spec chaos_heal_oneway(simworld(), string(), string()) -> simworld().
chaos_heal_oneway(W, A, B) ->
    record(set_parts(W, maps:remove(link_key(A, B), simworld_partitions(W))), 'heal-oneway', A, B, "").

%% Heal both directed links without affecting unrelated partitions.
% -spec chaos_heal(simworld(), string(), string()) -> simworld().
chaos_heal(W, A, B) ->
    record(
        set_parts(W, maps:remove(link_key(B, A), maps:remove(link_key(A, B), simworld_partitions(W)))),
        heal,
        A,
        B,
        ""
    ).

%% Heal every link explicitly, recording the transition.
% -spec chaos_heal_all(simworld()) -> simworld().
chaos_heal_all(W) ->
    record(set_parts(W, #{}), 'heal-all', "", "", "").

%% Query a directed partition using a collision-free key.
% -spec chaos_is_partitioned(simworld(), string(), string()) -> boolean().
chaos_is_partitioned(W, A, B) ->
    al_map_get_or(simworld_partitions(W), link_key(A, B), nil).

%% Tail-recursively purge all pending timers destined for a crashed node.
% local
% -spec purge_node_timers(string(), list(simevent()), list(simevent())) -> list(simevent()).
purge_node_timers(Node, Q, Acc) ->
    case (Q =:= nil orelse Q =:= []) of
        true -> lists:reverse(Acc);
        false -> case ((simevent_kind(al_car(Q)) =:= timer) andalso (simevent_dst(al_car(Q)) =:= Node)) of
            true -> purge_node_timers(Node, al_cdr(Q), Acc);
            false -> purge_node_timers(Node, al_cdr(Q), al_cons(al_car(Q), Acc))
        end
    end.

%% Purge volatile timers on crash and queue lifecycle notifications for the workload callback.
% local
% -spec node_status(simworld(), string(), boolean()) -> simworld().
node_status(W, Node, Down) ->
    Q = case al_truthy(Down) of
        true -> purge_node_timers(Node, simworld_queue(W), nil);
        false -> simworld_queue(W)
    end,
    Seq = simworld_next_seq(W),
    Kind = case al_truthy(Down) of
        true -> crash;
        false -> restart
    end,
    record(
        make_simworld(
            simworld_now_ms(W),
            simworld_step(W),
            (Seq + 1),
            simworld_rng(W),
            simworld_cfg(W),
            event_insert(make_simevent(sim_world_now(W), Seq, Kind, Node, Node, ""), Q, nil),
            simworld_partitions(W),
            al_put(simworld_crashed(W), Node, Down),
            simworld_clock_skew(W),
            simworld_trace_rev(W)
        ),
        Kind,
        Node,
        Node,
        ""
    ).

%% Crash purges this node's timers; in-flight packets to other nodes retain their transport semantics.
% -spec chaos_crash(simworld(), string()) -> simworld().
chaos_crash(W, Node) ->
    node_status(W, Node, true).

%% Restart notifies the workload to initialize fresh volatile state, without resurrecting old timers.
% -spec chaos_restart(simworld(), string()) -> simworld().
chaos_restart(W, Node) ->
    node_status(W, Node, nil).

%% Query virtual liveness.
% -spec chaos_is_crashed(simworld(), string()) -> boolean().
chaos_is_crashed(W, Node) ->
    al_map_get_or(simworld_crashed(W), Node, nil).

%% Compare priority by deadline and immutable event sequence.
% local
% -spec event_before(simevent(), simevent()) -> boolean().
event_before(A, B) ->
    ((simevent_deliver_ms(A) < simevent_deliver_ms(B)) orelse
        ((simevent_deliver_ms(A) == simevent_deliver_ms(B)) andalso (simevent_seq(A) < simevent_seq(B)))).

%% Stable sorted insertion supports jitter, duplicates, and explicit queue delay faults.
% local
% -spec event_insert(simevent(), list(simevent()), list(simevent())) -> list(simevent()).
event_insert(Ev, Q, Acc) ->
    case (Q =:= nil orelse Q =:= []) of
        true -> rev_append(Acc, [Ev]);
        false -> case al_truthy(event_before(Ev, al_car(Q))) of
            true -> rev_append(Acc, al_cons(Ev, Q));
            false -> event_insert(Ev, al_cdr(Q), al_cons(al_car(Q), Acc))
        end
    end.

%% Replace queue, RNG, and next sequence together after scheduling.
% local
% -spec set_queue(simworld(), list(simevent()), chaosrng(), integer()) -> simworld().
set_queue(W, Q, Rng, Seq) ->
    make_simworld(
        simworld_now_ms(W),
        simworld_step(W),
        Seq,
        Rng,
        simworld_cfg(W),
        Q,
        simworld_partitions(W),
        simworld_crashed(W),
        simworld_clock_skew(W),
        simworld_trace_rev(W)
    ).

%% Sample transport jitter; reorder extends a subset of deadlines by up to four jitter spans,
%% clamping span products and sums to 61-bit i64 max so extreme FaultConfigs never overflow.
% local
% -spec sample_delay(chaosrng(), faultconfig()) -> {integer(), chaosrng()}.
sample_delay(Rng, Cfg) ->
    Lo = faultconfig_min_delay_ms(Cfg),
    Hi0 = faultconfig_max_delay_ms(Cfg),
    Hi = case (al_wrap((Hi0 - Lo)) >= 1152921504606846975) of
        true -> al_wrap((Hi0 - 1));
        false -> Hi0
    end,
    P = chaos_rng_range(Rng, Lo, Hi),
    R = chaos_rng_prob(al_cdr(P), faultconfig_reorder_pct(Cfg)),
    case al_truthy(al_car(R)) of
        true ->
            Span = al_wrap((al_wrap((Hi - Lo)) + 1)),
            ExtraHi = case (Span > 288230376151711743) of
                true -> 1152921504606846975;
                false -> al_wrap((Span * 4))
            end,
            Extra = chaos_rng_range(al_cdr(R), Span, ExtraHi),
            al_cons(sat_add_nonneg(al_car(P), al_car(Extra)), al_cdr(Extra));
        false -> al_cons(al_car(P), al_cdr(R))
    end.

%% Enqueue a message at an absolute deadline with a fresh deterministic identity.
% local
% -spec enqueue_msg(simworld(), string(), string(), string(), integer(), chaosrng()) -> simworld().
enqueue_msg(W, A, B, Payload, Delay, Rng) ->
    Seq = simworld_next_seq(W),
    set_queue(
        W,
        event_insert(
            make_simevent(
                sat_add_nonneg(
                    sim_world_now(W),
                    case (Delay < 0) of
                        true -> 0;
                        false -> Delay
                    end
                ),
                Seq,
                msg,
                A,
                B,
                Payload
            ),
            simworld_queue(W),
            nil
        ),
        Rng,
        (Seq + 1)
    ).

%% Apply send-time faults and independently jitter duplicates; blocked sends are traced and consume no RNG draws.
% -spec sim_world_send(simworld(), string(), string(), string()) -> simworld().
sim_world_send(W, A, B, Payload) ->
    case (al_truthy(chaos_is_crashed(W, A)) orelse
        al_truthy(chaos_is_crashed(W, B)) orelse
        al_truthy(chaos_is_partitioned(W, A, B))) of
        true -> record(W, drop, A, B, Payload);
        false ->
            Cfg = simworld_cfg(W),
            Drop = chaos_rng_prob(simworld_rng(W), faultconfig_drop_pct(Cfg)),
            case al_truthy(al_car(Drop)) of
                true -> record(set_queue(W, simworld_queue(W), al_cdr(Drop), simworld_next_seq(W)), drop, A, B, Payload);
                false ->
                    Delay = sample_delay(al_cdr(Drop), Cfg),
                    Dup = chaos_rng_prob(al_cdr(Delay), faultconfig_dup_pct(Cfg)),
                    W1 = enqueue_msg(W, A, B, Payload, al_car(Delay), al_cdr(Dup)),
                    case al_truthy(al_car(Dup)) of
                        true ->
                            D2 = sample_delay(al_cdr(Dup), Cfg),
                            record(enqueue_msg(W1, A, B, Payload, al_car(D2), al_cdr(D2)), dup, A, B, Payload);
                        false -> W1
                    end
            end
    end.

%% Node timers bypass partitions; attempts to schedule while crashed are dropped immediately.
% -spec sim_world_schedule_timer(simworld(), integer(), string(), string()) -> simworld().
sim_world_schedule_timer(W, Delay, Node, Payload) ->
    case al_truthy(chaos_is_crashed(W, Node)) of
        true -> record(W, drop, Node, Node, Payload);
        false ->
            Seq = simworld_next_seq(W),
            set_queue(
                W,
                event_insert(
                    make_simevent(
                        sat_add_nonneg(
                            sim_world_now(W),
                            case (Delay < 0) of
                                true -> 0;
                                false -> Delay
                            end
                        ),
                        Seq,
                        timer,
                        Node,
                        Node,
                        Payload
                    ),
                    simworld_queue(W),
                    nil
                ),
                simworld_rng(W),
                (Seq + 1)
            )
    end.

%% Dispatch exactly one queue entry. nil means empty OR blocked; callers inspect pending count to continue.
% -spec sim_world_step(simworld()) -> {simevent() | nil, simworld()}.
sim_world_step(W) ->
    Q = simworld_queue(W),
    case (Q =:= nil orelse Q =:= []) of
        true -> al_cons(nil, W);
        false ->
            Ev = al_car(Q),
            AtMs = simevent_deliver_ms(Ev),
            Now = sim_world_now(W),
            W1 = make_simworld(
                case (AtMs > Now) of
                    true -> AtMs;
                    false -> Now
                end,
                (simworld_step(W) + 1),
                simworld_next_seq(W),
                simworld_rng(W),
                simworld_cfg(W),
                al_cdr(Q),
                simworld_partitions(W),
                simworld_crashed(W),
                simworld_clock_skew(W),
                simworld_trace_rev(W)
            ),
            Blocked = case (not ((simevent_kind(Ev) =:= crash) orelse (simevent_kind(Ev) =:= restart))) of
                true ->
                    case chaos_is_crashed(W, simevent_dst(Ev)) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case (simevent_kind(Ev) =:= msg) of
                                true ->
                                    chaos_is_partitioned(W, simevent_src(Ev), simevent_dst(Ev));
                                false -> nil
                            end
                    end;
                false -> nil
            end,
            al_cons(case al_truthy(Blocked) of
    true -> nil;
    false -> Ev
end, record(
    W1,
    case al_truthy(Blocked) of
        true -> drop;
        false -> simevent_kind(Ev)
    end,
    simevent_src(Ev),
    simevent_dst(Ev),
    simevent_payload(Ev)
))
    end.

%% Compare all record fields, including payload bytes and fault transitions.
% -spec sim_trace_equal(simtrace(), simtrace()) -> boolean().
sim_trace_equal(A, B) ->
    (A =:= B).

%% Canonical S-expression serialization is unambiguous even for newlines, arrows, and quotes in payloads.
% -spec sim_trace_format(simtrace()) -> string().
sim_trace_format(Tr) ->
    al_str(Tr).

%% Check initial state and every dispatch, bounding dropped arrivals as well as delivered events.
% local
% -spec run_seed(integer(), integer(), S, simworld(), fun((simevent(), S, simworld()) -> {S, simworld()}), fun((S, simworld()) -> string() | nil)) -> checkresult() | nil.
run_seed(Seed, Rem, State, W, StepFn, Inv) ->
    Err = Inv(State, W),
    case (not (Err =:= nil orelse Err =:= [])) of
        true -> make_checkresult(nil, Seed, simworld_step(W), sim_world_trace(W), Err);
        false -> case ((Rem =< 0) orelse (sim_world_pending(W) == 0)) of
            true -> nil;
            false -> P = sim_world_step(W),
            Ev = al_car(P),
            W1 = al_cdr(P),
            case (Ev =:= nil orelse Ev =:= []) of
                true -> run_seed(Seed, (Rem - 1), State, W1, StepFn, Inv);
                false ->
                    Res = StepFn(Ev, State, W1),
                    run_seed(Seed, (Rem - 1), al_car(Res), al_cdr(Res), StepFn, Inv)
            end
        end
    end.

%% Stop at the first failing seed and retain its exact diagnostic and trace.
% local
% -spec seeds_loop(integer(), integer(), integer(), faultconfig(), fun((integer(), simworld()) -> {S, simworld()}), fun((simevent(), S, simworld()) -> {S, simworld()}), fun((S, simworld()) -> string() | nil)) -> checkresult().
seeds_loop(Seed, N, Steps, Cfg, Init, StepFn, Inv) ->
    case (N =< 0) of
        true -> make_checkresult(true, -1, 0, nil, "");
        false ->
            P = Init(Seed, sim_world_new(Seed, Cfg)),
            Fail = run_seed(Seed, Steps, al_car(P), al_cdr(P), StepFn, Inv),
            NextSeed = case (Seed =:= 1152921504606846975) of
                true -> -1152921504606846976;
                false -> al_wrap((Seed + 1))
            end,
            case (Fail =:= nil orelse Fail =:= []) of
                true -> seeds_loop(NextSeed, (N - 1), Steps, Cfg, Init, StepFn, Inv);
                false -> Fail
            end
    end.

%% Workload transitions and invariant are pure callbacks; nil diagnostic means invariant holds.
% -spec chaos_check_seeds(integer(), integer(), integer(), faultconfig(), fun((integer(), simworld()) -> {S, simworld()}), fun((simevent(), S, simworld()) -> {S, simworld()}), fun((S, simworld()) -> string() | nil)) -> checkresult().
chaos_check_seeds(Seed, N, Steps, Cfg, Init, StepFn, Inv) ->
    seeds_loop(Seed, N, Steps, Cfg, Init, StepFn, Inv).

make_faultop(AtStep, Kind, A, B, Param) -> #faultop{at_step = AtStep, kind = Kind, a = A, b = B, param = Param}.
faultop_p(X) -> is_record(X, faultop).
faultop_at_step(#faultop{at_step = Val}) -> Val.
faultop_with_at_step(Rec, Val) -> Rec#faultop{at_step = Val}.
faultop_kind(#faultop{kind = Val}) -> Val.
faultop_with_kind(Rec, Val) -> Rec#faultop{kind = Val}.
faultop_a(#faultop{a = Val}) -> Val.
faultop_with_a(Rec, Val) -> Rec#faultop{a = Val}.
faultop_b(#faultop{b = Val}) -> Val.
faultop_with_b(Rec, Val) -> Rec#faultop{b = Val}.
faultop_param(#faultop{param = Val}) -> Val.
faultop_with_param(Rec, Val) -> Rec#faultop{param = Val}.

make_shrinkresult(Reproduced, OrigLen, MinLen, Evals, Schedule) -> #shrinkresult{reproduced = Reproduced, orig_len = OrigLen, min_len = MinLen, evals = Evals, schedule = Schedule}.
shrinkresult_p(X) -> is_record(X, shrinkresult).
shrinkresult_reproduced(#shrinkresult{reproduced = Val}) -> Val.
shrinkresult_with_reproduced(Rec, Val) -> Rec#shrinkresult{reproduced = Val}.
shrinkresult_orig_len(#shrinkresult{orig_len = Val}) -> Val.
shrinkresult_with_orig_len(Rec, Val) -> Rec#shrinkresult{orig_len = Val}.
shrinkresult_min_len(#shrinkresult{min_len = Val}) -> Val.
shrinkresult_with_min_len(Rec, Val) -> Rec#shrinkresult{min_len = Val}.
shrinkresult_evals(#shrinkresult{evals = Val}) -> Val.
shrinkresult_with_evals(Rec, Val) -> Rec#shrinkresult{evals = Val}.
shrinkresult_schedule(#shrinkresult{schedule = Val}) -> Val.
shrinkresult_with_schedule(Rec, Val) -> Rec#shrinkresult{schedule = Val}.

%% Rebuild a sorted event queue after delaying or dropping every queued message on a directed link.
% local
% -spec fault_queue(list(simevent()), faultop(), list(simevent())) -> list(simevent()).
fault_queue(Q, Op, Out) ->
    case (Q =:= nil orelse Q =:= []) of
        true -> Out;
        false ->
            Ev = al_car(Q),
            Hit = ((simevent_kind(Ev) =:= msg) andalso
                (simevent_src(Ev) =:= faultop_a(Op)) andalso
                (simevent_dst(Ev) =:= faultop_b(Op))),
            case (al_truthy(Hit) andalso (faultop_kind(Op) =:= drop)) of
                true -> fault_queue(al_cdr(Q), Op, Out);
                false -> case (al_truthy(Hit) andalso (faultop_kind(Op) =:= delay)) of
                    true -> D = faultop_param(Op),
                    fault_queue(
                        al_cdr(Q),
                        Op,
                        event_insert(
                            make_simevent(
                                sat_add_nonneg(
                                    simevent_deliver_ms(Ev),
                                    case (D < 0) of
                                        true -> 0;
                                        false -> D
                                    end
                                ),
                                simevent_seq(Ev),
                                simevent_kind(Ev),
                                simevent_src(Ev),
                                simevent_dst(Ev),
                                simevent_payload(Ev)
                            ),
                            Out,
                            nil
                        )
                    );
                    false -> fault_queue(al_cdr(Q), Op, event_insert(Ev, Out, nil))
                end
            end
    end.

%% Apply one explicit injection now; schedule timing belongs to chaos-schedule-step, not this primitive.
% -spec chaos_apply_fault(simworld(), faultop()) -> simworld().
chaos_apply_fault(W, Op) ->
    K = faultop_kind(Op),
    A = faultop_a(Op),
    B = faultop_b(Op),
    P = faultop_param(Op),
    case (K =:= partition) of
        true -> chaos_partition(W, A, B);
        false -> case (K =:= 'partition-oneway') of
            true -> chaos_partition_oneway(W, A, B);
            false -> case (K =:= 'heal-oneway') of
                true -> chaos_heal_oneway(W, A, B);
                false -> case (K =:= heal) of
                    true -> chaos_heal(W, A, B);
                    false -> case (K =:= 'heal-all') of
                        true -> chaos_heal_all(W);
                        false -> case (K =:= crash) of
                            true -> chaos_crash(W, A);
                            false -> case (K =:= restart) of
                                true -> chaos_restart(W, A);
                                false -> case (K =:= skew) of
                                    true -> sim_world_set_skew(W, A, P);
                                    false -> case (K =:= inject) of
                                        true -> record(sim_world_schedule_timer(W, P, A, B), inject, A, A, al_str([P, B]));
                                        false -> case ((K =:= drop) orelse (K =:= delay)) of
                                            true -> record(
                                                set_queue(W, fault_queue(simworld_queue(W), Op, nil), simworld_rng(W), simworld_next_seq(W)),
                                                K,
                                                A,
                                                B,
                                                al_str(P)
                                            );
                                            false -> error(("chaos-apply-fault: unknown kind " ++ al_str(K)))
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Reject malformed ordering rather than silently re-timing a fault hidden behind a later index.
% local
% -spec validate_schedule(faultschedule(), integer()) -> boolean().
validate_schedule(Sched, Previous) ->
    case (Sched =:= nil orelse Sched =:= []) of
        true -> true;
        false ->
            AtStep = faultop_at_step(al_car(Sched)),
            case (AtStep < Previous) of
                true -> error("chaos schedule: indexes must be nonnegative and nondecreasing");
                false -> validate_schedule(al_cdr(Sched), AtStep)
            end
    end.

%% Apply the validated due prefix, preserving order for equal dispatch indexes.
% local
% -spec apply_due(simworld(), faultschedule()) -> {faultschedule(), simworld()}.
apply_due(W, Sched) ->
    case ((Sched =:= nil orelse Sched =:= []) orelse (faultop_at_step(al_car(Sched)) > simworld_step(W))) of
        true -> al_cons(Sched, W);
        false -> apply_due(chaos_apply_fault(W, al_car(Sched)), al_cdr(Sched))
    end.

%% Apply all due faults without dispatching; retained indexes refer to the reduced run's dispatch count.
% -spec chaos_schedule_step(simworld(), faultschedule()) -> {faultschedule(), simworld()}.
chaos_schedule_step(W, Sched) ->
    validate_schedule(Sched, 0),
    apply_due(W, Sched).

%% Remove a contiguous list interval without changing retained fault dispatch indexes.
% local
% -spec remove_range(faultschedule(), integer(), integer(), integer(), faultschedule()) -> faultschedule().
remove_range(Xs, Lo, Hi, Idx, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            remove_range(
                al_cdr(Xs),
                Lo,
                Hi,
                (Idx + 1),
                case ((Idx >= Lo) andalso (Idx < Hi)) of
                    true -> Acc;
                    false -> al_cons(al_car(Xs), Acc)
                end
            )
    end.

%% Extract a contiguous chunk for the subset phase of ddmin.
% local
% -spec take_range(faultschedule(), integer(), integer(), integer(), faultschedule()) -> faultschedule().
take_range(Xs, Lo, Hi, Idx, Acc) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse (Idx >= Hi)) of
        true -> lists:reverse(Acc);
        false ->
            take_range(
                al_cdr(Xs),
                Lo,
                Hi,
                (Idx + 1),
                case (Idx >= Lo) of
                    true -> al_cons(al_car(Xs), Acc);
                    false -> Acc
                end
            )
    end.

%% Test subsets then complements; nil is only a miss because empty failure is checked before ddmin.
% local
% -spec try_chunks(faultschedule(), integer(), integer(), boolean(), integer(), fun((faultschedule()) -> boolean())) -> {faultschedule() | nil, integer()}.
try_chunks(Xs, N, Idx, Subset, Evals, Pred) ->
    case (Idx >= N) of
        true -> al_cons(nil, Evals);
        false ->
            Total = al_len(Xs),
            Lo = al_div((Total * Idx), N),
            Hi = al_div((Total * (Idx + 1)), N),
            Cand = case al_truthy(Subset) of
                true -> take_range(Xs, Lo, Hi, 0, nil);
                false -> remove_range(Xs, Lo, Hi, 0, nil)
            end,
            case al_truthy(Pred(Cand)) of
                true -> al_cons(Cand, (Evals + 1));
                false -> try_chunks(Xs, N, (Idx + 1), Subset, (Evals + 1), Pred)
            end
    end.

%% Refine binary partitions until every single deletion is tested on the final failing sequence.
% local
% -spec ddmin(faultschedule(), integer(), integer(), integer(), fun((faultschedule()) -> boolean())) -> shrinkresult().
ddmin(Xs, N, Orig, Evals, Pred) ->
    Total = al_len(Xs),
    case (Total =< 1) of
        true -> make_shrinkresult(true, Orig, Total, Evals, Xs);
        false ->
            Gran = case (N > Total) of
                true -> Total;
                false -> N
            end,
            Sub = try_chunks(Xs, Gran, 0, true, Evals, Pred),
            case (not al_null(al_car(Sub))) of
                true -> ddmin(al_car(Sub), 2, Orig, al_cdr(Sub), Pred);
                false ->
                    Comp = case (Gran == 2) of
                        true -> al_cons(nil, al_cdr(Sub));
                        false -> try_chunks(Xs, Gran, 0, nil, al_cdr(Sub), Pred)
                    end,
                    case (not al_null(al_car(Comp))) of
                        true -> ddmin(
                            al_car(Comp),
                            case (Gran > 2) of
                                true -> (Gran - 1);
                                false -> 2
                            end,
                            Orig,
                            al_cdr(Comp),
                            Pred
                        );
                        false -> case (Gran < Total) of
                            true -> ddmin(Xs, (Gran * 2), Orig, al_cdr(Comp), Pred);
                            false -> make_shrinkresult(true, Orig, Total, al_cdr(Comp), Xs)
                        end
                    end
            end
    end.

%% The pure predicate must identify the SAME violation, not just any failure. Result is 1-minimal.
% -spec chaos_shrink(faultschedule(), fun((faultschedule()) -> boolean())) -> shrinkresult().
chaos_shrink(Sched, Pred) ->
    validate_schedule(Sched, 0),
    Orig = al_len(Sched),
    case (not al_truthy(Pred(Sched))) of
        true -> make_shrinkresult(nil, Orig, Orig, 1, Sched);
        false -> case (Sched =:= nil orelse Sched =:= []) of
            true -> make_shrinkresult(true, 0, 0, 1, nil);
            false -> case al_truthy(Pred(nil)) of
                true -> make_shrinkresult(true, Orig, 0, 2, nil);
                false -> ddmin(Sched, 2, Orig, 2, Pred)
            end
        end
    end.

make_chaosenvelope(From, To, Payload) -> #chaosenvelope{from = From, to = To, payload = Payload}.
chaosenvelope_p(X) -> is_record(X, chaosenvelope).
chaosenvelope_from(#chaosenvelope{from = Val}) -> Val.
chaosenvelope_with_from(Rec, Val) -> Rec#chaosenvelope{from = Val}.
chaosenvelope_to(#chaosenvelope{to = Val}) -> Val.
chaosenvelope_with_to(Rec, Val) -> Rec#chaosenvelope{to = Val}.
chaosenvelope_payload(#chaosenvelope{payload = Val}) -> Val.
chaosenvelope_with_payload(Rec, Val) -> Rec#chaosenvelope{payload = Val}.

make_chaosproxystats(Delivered, Dropped, Partitioned, Delayed, DroppedDead) -> #chaosproxystats{delivered = Delivered, dropped = Dropped, partitioned = Partitioned, delayed = Delayed, dropped_dead = DroppedDead}.
chaosproxystats_p(X) -> is_record(X, chaosproxystats).
chaosproxystats_delivered(#chaosproxystats{delivered = Val}) -> Val.
chaosproxystats_with_delivered(Rec, Val) -> Rec#chaosproxystats{delivered = Val}.
chaosproxystats_dropped(#chaosproxystats{dropped = Val}) -> Val.
chaosproxystats_with_dropped(Rec, Val) -> Rec#chaosproxystats{dropped = Val}.
chaosproxystats_partitioned(#chaosproxystats{partitioned = Val}) -> Val.
chaosproxystats_with_partitioned(Rec, Val) -> Rec#chaosproxystats{partitioned = Val}.
chaosproxystats_delayed(#chaosproxystats{delayed = Val}) -> Val.
chaosproxystats_with_delayed(Rec, Val) -> Rec#chaosproxystats{delayed = Val}.
chaosproxystats_dropped_dead(#chaosproxystats{dropped_dead = Val}) -> Val.
chaosproxystats_with_dropped_dead(Rec, Val) -> Rec#chaosproxystats{dropped_dead = Val}.

make_chaosproxyack(Ref, Status) -> #chaosproxyack{ref = Ref, status = Status}.
chaosproxyack_p(X) -> is_record(X, chaosproxyack).
chaosproxyack_ref(#chaosproxyack{ref = Val}) -> Val.
chaosproxyack_with_ref(Rec, Val) -> Rec#chaosproxyack{ref = Val}.
chaosproxyack_status(#chaosproxyack{status = Val}) -> Val.
chaosproxyack_with_status(Rec, Val) -> Rec#chaosproxyack{status = Val}.

make_chaosproxystatsreply(Ref, Stats) -> #chaosproxystatsreply{ref = Ref, stats = Stats}.
chaosproxystatsreply_p(X) -> is_record(X, chaosproxystatsreply).
chaosproxystatsreply_ref(#chaosproxystatsreply{ref = Val}) -> Val.
chaosproxystatsreply_with_ref(Rec, Val) -> Rec#chaosproxystatsreply{ref = Val}.
chaosproxystatsreply_stats(#chaosproxystatsreply{stats = Val}) -> Val.
chaosproxystatsreply_with_stats(Rec, Val) -> Rec#chaosproxystatsreply{stats = Val}.

make_proxypending(DueMs, Seq, From, To, Payload) -> #proxypending{due_ms = DueMs, seq = Seq, from = From, to = To, payload = Payload}.
proxypending_p(X) -> is_record(X, proxypending).
proxypending_due_ms(#proxypending{due_ms = Val}) -> Val.
proxypending_with_due_ms(Rec, Val) -> Rec#proxypending{due_ms = Val}.
proxypending_seq(#proxypending{seq = Val}) -> Val.
proxypending_with_seq(Rec, Val) -> Rec#proxypending{seq = Val}.
proxypending_from(#proxypending{from = Val}) -> Val.
proxypending_with_from(Rec, Val) -> Rec#proxypending{from = Val}.
proxypending_to(#proxypending{to = Val}) -> Val.
proxypending_with_to(Rec, Val) -> Rec#proxypending{to = Val}.
proxypending_payload(#proxypending{payload = Val}) -> Val.
proxypending_with_payload(Rec, Val) -> Rec#proxypending{payload = Val}.

%% Isolate host time at the live adapter boundary.
% local
% !caps: !io
% -spec wall_ms() -> integer().
wall_ms() ->
    al_div(sys_time_ns(), 1000000).

%% Mint a monotonic positive fixnum correlation token for synchronous proxy controls.
% local
% !caps: !io
% -spec fresh_ref() -> integer().
fresh_ref() ->
    V = (sys_time_ns() band 1152921504606846975),
    case (V =:= 0) of
        true -> 1;
        false -> V
    end.

%% Stable deadline insertion for seeded delays.
% local
% -spec pending_insert(proxypending(), list(proxypending()), list(proxypending())) -> list(proxypending()).
pending_insert(Ev, Q, Acc) ->
    case (Q =:= nil orelse Q =:= []) of
        true -> rev_append(Acc, [Ev]);
        false -> case (proxypending_due_ms(Ev) < proxypending_due_ms(al_car(Q))) of
            true -> rev_append(Acc, al_cons(Ev, Q));
            false -> pending_insert(Ev, al_cdr(Q), al_cons(al_car(Q), Acc))
        end
    end.

%% Evict every node alias pointing to a dead pid and mark those names as dead.
% local
% -spec evict_dead_keys(list(string()), pid(), #{string() => chaosnodepid()}, #{string() => boolean()}) -> {#{string() => chaosnodepid()}, #{string() => boolean()}}.
evict_dead_keys(Ks, DeadPid, Nodes, Dead) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> al_cons(Nodes, Dead);
        false ->
            K = al_car(Ks),
            case (maps:get(K, Nodes, nil) =:= DeadPid) of
                true -> evict_dead_keys(al_cdr(Ks), DeadPid, maps:remove(K, Nodes), al_put(Dead, K, true));
                false -> evict_dead_keys(al_cdr(Ks), DeadPid, Nodes, Dead)
            end
    end.

%% Non-blockingly process all queued monitor DOWN notices before routing or flushing messages.
% local
% !caps: !actors
% -spec drain_downs(#{string() => chaosnodepid()}, #{string() => boolean()}) -> {#{string() => chaosnodepid()}, #{string() => boolean()}}.
drain_downs(Nodes, Dead) ->
    receive
        [down, P, _Reason] when is_pid(P) -> Next = evict_dead_keys(maps:keys(Nodes), P, Nodes, Dead),
        drain_downs(al_car(Next), al_cdr(Next));
        [':down', _Ref, P_1, _Reason_1] when is_pid(P_1) -> Next_1 = evict_dead_keys(maps:keys(Nodes), P_1, Nodes, Dead),
        drain_downs(al_car(Next_1), al_cdr(Next_1))
    after 0 ->
        al_cons(Nodes, Dead)
    end.

%% Attempt delivery only to live, unpartitioned targets; dead targets increment dropped-dead.
% local
% !caps: (!actors !try)
% -spec deliver(#{string() => chaosnodepid()}, #{string() => boolean()}, #{string() => boolean()}, chaosproxystats(), string(), string(), string()) -> chaosproxystats().
deliver(Nodes, Dead, Parts, St, A, B, Payload) ->
    D = chaosproxystats_delivered(St),
    Dr = chaosproxystats_dropped(St),
    P = chaosproxystats_partitioned(St),
    Dl = chaosproxystats_delayed(St),
    Dd = chaosproxystats_dropped_dead(St),
    case al_truthy(al_map_get_or(Parts, link_key(A, B), nil)) of
        true -> make_chaosproxystats(D, Dr, (P + 1), Dl, Dd);
        false -> case (not maps:is_key(B, Nodes)) of
            true -> case al_truthy(al_map_get_or(Dead, B, nil)) of
                true -> make_chaosproxystats(D, Dr, P, Dl, (Dd + 1));
                false -> make_chaosproxystats(D, (Dr + 1), P, Dl, Dd)
            end;
            false -> Res = al_try(fun() -> (maps:get(B, Nodes, nil) ! make_chaosenvelope(A, B, Payload)) end),
            case (al_at(Res, 0) =:= ok) of
                true -> make_chaosproxystats((D + 1), Dr, P, Dl, Dd);
                false -> make_chaosproxystats(D, Dr, P, Dl, (Dd + 1))
            end
        end
    end.

%% Flush due envelopes before receiving the next control, rechecking partitions and liveness on arrival.
% local
% !caps: (!actors !try)
% -spec flush(integer(), list(proxypending()), #{string() => chaosnodepid()}, #{string() => boolean()}, #{string() => boolean()}, chaosproxystats()) -> {list(proxypending()), chaosproxystats()}.
flush(Now, Q, Nodes, Dead, Parts, St) ->
    case ((Q =:= nil orelse Q =:= []) orelse (proxypending_due_ms(al_car(Q)) > Now)) of
        true -> al_cons(Q, St);
        false ->
            Ev = al_car(Q),
            flush(
                Now,
                al_cdr(Q),
                Nodes,
                Dead,
                Parts,
                deliver(
                    Nodes,
                    Dead,
                    Parts,
                    St,
                    proxypending_from(Ev),
                    proxypending_to(Ev),
                    proxypending_payload(Ev)
                )
            )
    end.

%% Tail-position recv-match loop routes deterministic decisions; live wall-time interleavings are not replayable.
% local
% !caps: (!io !actors !try)
% -spec proxy_loop(chaosrng(), faultconfig(), #{string() => chaosnodepid()}, #{string() => boolean()}, #{string() => boolean()}, list(proxypending()), integer(), chaosproxystats()) -> atom().
proxy_loop(Rng, Cfg, Nodes, Dead, Parts, Q, Seq, Stats) ->
    Drained = drain_downs(Nodes, Dead),
    LiveNodes = al_car(Drained),
    DeadNodes = al_cdr(Drained),
    Now = wall_ms(),
    F = flush(Now, Q, LiveNodes, DeadNodes, Parts, Stats),
    Pending = al_car(F),
    St = al_cdr(F),
    Wait = case (Pending =:= nil orelse Pending =:= []) of
        true -> 5000;
        false ->
            D = (proxypending_due_ms(al_car(Pending)) - Now),
            case (D =< 0) of
                true -> 1;
                false -> case (D > 5000) of
                    true -> 5000;
                    false -> D
                end
            end
    end,
    receive
        [down, P, _Reason] when is_pid(P) -> Next = evict_dead_keys(maps:keys(LiveNodes), P, LiveNodes, DeadNodes),
        proxy_loop(Rng, Cfg, al_car(Next), al_cdr(Next), Parts, Pending, Seq, St);
        [':down', _Ref, P_1, _Reason_1] when is_pid(P_1) -> Next_1 = evict_dead_keys(maps:keys(LiveNodes), P_1, LiveNodes, DeadNodes),
        proxy_loop(Rng, Cfg, al_car(Next_1), al_cdr(Next_1), Parts, Pending, Seq, St);
        {proxyregister, Name, Target, Ref, Reply} -> case (maps:is_key(Name, LiveNodes) andalso (maps:get(Name, LiveNodes, nil) =:= Target)) of
            true -> nil;
            false -> erlang:monitor(process, Target)
        end,
        Next_2 = drain_downs(al_put(LiveNodes, Name, Target), maps:remove(Name, DeadNodes)),
        (Reply ! make_chaosproxyack(Ref, ok)),
        proxy_loop(Rng, Cfg, al_car(Next_2), al_cdr(Next_2), Parts, Pending, Seq, St);
        {proxypartition, A, B, Ref_1, Reply_1} -> (Reply_1 ! make_chaosproxyack(Ref_1, ok)),
        proxy_loop(
            Rng,
            Cfg,
            LiveNodes,
            DeadNodes,
            al_put(al_put(Parts, link_key(A, B), true), link_key(B, A), true),
            Pending,
            Seq,
            St
        );
        {proxypartitiononeway, A_1, B_1, Ref_2, Reply_2} -> (Reply_2 ! make_chaosproxyack(Ref_2, ok)),
        proxy_loop(
            Rng,
            Cfg,
            LiveNodes,
            DeadNodes,
            al_put(Parts, link_key(A_1, B_1), true),
            Pending,
            Seq,
            St
        );
        {proxyheal, A_2, B_2, Ref_3, Reply_3} -> (Reply_3 ! make_chaosproxyack(Ref_3, ok)),
        proxy_loop(
            Rng,
            Cfg,
            LiveNodes,
            DeadNodes,
            maps:remove(link_key(B_2, A_2), maps:remove(link_key(A_2, B_2), Parts)),
            Pending,
            Seq,
            St
        );
        {proxyhealoneway, A_3, B_3, Ref_4, Reply_4} -> (Reply_4 ! make_chaosproxyack(Ref_4, ok)),
        proxy_loop(Rng, Cfg, LiveNodes, DeadNodes, maps:remove(link_key(A_3, B_3), Parts), Pending, Seq, St);
        {proxystats, Ref_5, Reply_5} -> (Reply_5 ! make_chaosproxystatsreply(Ref_5, St)),
        proxy_loop(Rng, Cfg, LiveNodes, DeadNodes, Parts, Pending, Seq, St);
        {proxystop, Ref_6, Reply_6} -> (Reply_6 ! make_chaosproxyack(Ref_6, stopped)),
        stopped;
        {proxysend, A_4, B_4, Payload} -> case al_truthy(al_map_get_or(Parts, link_key(A_4, B_4), nil)) of
            true -> proxy_loop(
                Rng,
                Cfg,
                LiveNodes,
                DeadNodes,
                Parts,
                Pending,
                Seq,
                make_chaosproxystats(
                    chaosproxystats_delivered(St),
                    chaosproxystats_dropped(St),
                    (chaosproxystats_partitioned(St) + 1),
                    chaosproxystats_delayed(St),
                    chaosproxystats_dropped_dead(St)
                )
            );
            false -> Dr = chaos_rng_prob(Rng, faultconfig_drop_pct(Cfg)),
            case al_truthy(al_car(Dr)) of
                true ->
                    proxy_loop(
                        al_cdr(Dr),
                        Cfg,
                        LiveNodes,
                        DeadNodes,
                        Parts,
                        Pending,
                        Seq,
                        make_chaosproxystats(
                            chaosproxystats_delivered(St),
                            (chaosproxystats_dropped(St) + 1),
                            chaosproxystats_partitioned(St),
                            chaosproxystats_delayed(St),
                            chaosproxystats_dropped_dead(St)
                        )
                    );
                false ->
                    Delay = sample_delay(al_cdr(Dr), Cfg),
                    case (al_car(Delay) =< 0) of
                        true ->
                            proxy_loop(
                                al_cdr(Delay),
                                Cfg,
                                LiveNodes,
                                DeadNodes,
                                Parts,
                                Pending,
                                Seq,
                                deliver(LiveNodes, DeadNodes, Parts, St, A_4, B_4, Payload)
                            );
                        false ->
                            proxy_loop(
                                al_cdr(Delay),
                                Cfg,
                                LiveNodes,
                                DeadNodes,
                                Parts,
                                pending_insert(
                                    make_proxypending(sat_add_nonneg(wall_ms(), al_car(Delay)), Seq, A_4, B_4, Payload),
                                    Pending,
                                    nil
                                ),
                                (Seq + 1),
                                make_chaosproxystats(
                                    chaosproxystats_delivered(St),
                                    chaosproxystats_dropped(St),
                                    chaosproxystats_partitioned(St),
                                    (chaosproxystats_delayed(St) + 1),
                                    chaosproxystats_dropped_dead(St)
                                )
                            )
                    end
            end
        end
    after Wait ->
        proxy_loop(Rng, Cfg, LiveNodes, DeadNodes, Parts, Pending, Seq, St)
    end.

%% Spawn a typed live green-actor proxy. Duplicate probability is simulator-only in this adapter.
% !caps: (!io !actors !try)
% -spec chaos_proxy_start(integer(), faultconfig()) -> chaosproxypid().
chaos_proxy_start(Seed, Cfg) ->
    spawn(fun() -> al_apply(fun() -> proxy_loop(chaos_rng_new(Seed), Cfg, #{}, #{}, #{}, nil, 0, make_chaosproxystats(0, 0, 0, 0, 0)) end, nil) end).

%% Await a correlated control acknowledgement matching both the minted ref and expected status tag.
% local
% !caps: !actors
% -spec await_ack(integer(), atom()) -> boolean().
await_ack(Ref, Expected) ->
    receive
        #chaosproxyack{ref = R, status = Status} when ((R =:= Ref) andalso (Status =:= Expected)) -> true
    after 5000 ->
        nil
    end.

%% Register or replace a typed target; correlates the reply with a fresh monotonic ref.
% !caps: (!io !actors)
% -spec chaos_proxy_register(chaosproxypid(), string(), chaosnodepid()) -> boolean().
chaos_proxy_register(Proxy, Name, Target) ->
    Ref = fresh_ref(),
    (Proxy ! {proxyregister, Name, Target, Ref, self()}),
    await_ack(Ref, ok).

%% Submit an envelope; true reflects runtime send invocation, not proxy liveness or target receipt.
% !caps: !actors
% -spec chaos_proxy_send(chaosproxypid(), string(), string(), string()) -> boolean().
chaos_proxy_send(Proxy, A, B, Payload) ->
    (Proxy ! {proxysend, A, B, Payload}),
    true.

%% Acknowledge installation of a bidirectional live partition using a correlated ref.
% !caps: (!io !actors)
% -spec chaos_proxy_partition(chaosproxypid(), string(), string()) -> boolean().
chaos_proxy_partition(Proxy, A, B) ->
    Ref = fresh_ref(),
    (Proxy ! {proxypartition, A, B, Ref, self()}),
    await_ack(Ref, ok).

%% Acknowledge installation of a one-way live partition (a -> b only) using a correlated ref.
% !caps: (!io !actors)
% -spec chaos_proxy_partition_oneway(chaosproxypid(), string(), string()) -> boolean().
chaos_proxy_partition_oneway(Proxy, A, B) ->
    Ref = fresh_ref(),
    (Proxy ! {proxypartitiononeway, A, B, Ref, self()}),
    await_ack(Ref, ok).

%% Acknowledge healing both directed live links using a correlated ref.
% !caps: (!io !actors)
% -spec chaos_proxy_heal(chaosproxypid(), string(), string()) -> boolean().
chaos_proxy_heal(Proxy, A, B) ->
    Ref = fresh_ref(),
    (Proxy ! {proxyheal, A, B, Ref, self()}),
    await_ack(Ref, ok).

%% Acknowledge healing a single directed live link (a -> b only) using a correlated ref.
% !caps: (!io !actors)
% -spec chaos_proxy_heal_oneway(chaosproxypid(), string(), string()) -> boolean().
chaos_proxy_heal_oneway(Proxy, A, B) ->
    Ref = fresh_ref(),
    (Proxy ! {proxyhealoneway, A, B, Ref, self()}),
    await_ack(Ref, ok).

%% Read current counters via correlated ref; negative counters signal a control timeout.
% !caps: (!io !actors)
% -spec chaos_proxy_stats(chaosproxypid()) -> chaosproxystats().
chaos_proxy_stats(Proxy) ->
    Ref = fresh_ref(),
    (Proxy ! {proxystats, Ref, self()}),
    receive
        #chaosproxystatsreply{ref = R, stats = St} when (R =:= Ref) -> St
    after 5000 ->
        make_chaosproxystats(-1, -1, -1, -1, -1)
    end.

%% Stop drops outstanding delayed messages and acknowledges loop termination via correlated ref.
% !caps: (!io !actors)
% -spec chaos_proxy_stop(chaosproxypid()) -> boolean().
chaos_proxy_stop(Proxy) ->
    Ref = fresh_ref(),
    (Proxy ! {proxystop, Ref, self()}),
    await_ack(Ref, stopped).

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

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

