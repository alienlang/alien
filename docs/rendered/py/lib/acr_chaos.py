# [Alien pure view (python) | 91 fns, 16 structs | 16 effectful]
# effects: spawn=1
from __future__ import annotations
from dataclasses import dataclass
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_equal(a, b):  # equal: structural (bool != int, int != float, type-exact dict keys); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if a == b else None
def al_div(a, b):  # integers: floored division; floats: IEEE 754 division; mixing int and float is an error
    if type(a) is int and type(b) is int: return a // b
    if type(a) is float and type(b) is float:
        if b == 0.0:
            if a == 0.0 or a != a: return float("nan")
            return float("-inf") if ((a < 0.0) != (str(b) == "-0.0")) else float("inf")
        return a / b
    raise TypeError("Cannot mix integer and float operands")
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Deterministic concurrency simulation and schedule reduction, with an opt-in live ACR proxy.
# Pure simulation has no host dependencies. Live routing requires --acr and !actors/!io.
# module acr_chaos

# export: chaosrng, chaosrng-hi, chaosrng-lo, chaos-rng-splitmix, chaos-rng-new, chaos-rng-next64, chaos-rng-next, chaos-rng-range, chaos-rng-prob, chaos-rng-chance, simtimer, simclock, simtimer-fire-ms, simtimer-seq, simtimer-node, simtimer-tag, simtimer-payload, simclock-next-seq, sim-clock-new, sim-clock-now, sim-clock-pending, sim-clock-schedule, sim-clock-schedule-at, sim-clock-pop, sim-clock-advance, chaos-clock-cancel, faultconfig, simevent, traceentry, simtrace, simworld, checkresult, simevent-deliver-ms, simevent-seq, simevent-kind, simevent-src, simevent-dst, simevent-payload, traceentry-step, traceentry-virtual-ms, traceentry-kind, traceentry-src, traceentry-dst, traceentry-payload, checkresult-ok, checkresult-seed, checkresult-step, checkresult-trace, checkresult-detail, fault-config-default, fault-config-make, sim-world-new, sim-world-now, sim-world-step-count, sim-world-pending, sim-world-trace, sim-world-set-skew, sim-world-node-time, sim-world-send, sim-world-schedule-timer, sim-world-step, chaos-partition, chaos-partition-oneway, chaos-heal, chaos-heal-oneway, chaos-heal-all, chaos-is-partitioned, chaos-crash, chaos-restart, chaos-is-crashed, sim-trace-equal, sim-trace-format, chaos-check-seeds, faultop, faultschedule, shrinkresult, make-faultop, faultop-at-step, faultop-kind, faultop-a, faultop-b, faultop-param, shrinkresult-reproduced, shrinkresult-orig-len, shrinkresult-min-len, shrinkresult-evals, shrinkresult-schedule, chaos-apply-fault, chaos-schedule-step, chaos-shrink, chaosenvelope, make-chaosenvelope, chaosnodepid, chaosproxystats, chaosproxyack, chaosproxystatsreply, chaosproxyreply, chaosproxymsg, chaosproxypid, chaosenvelope-from, chaosenvelope-to, chaosenvelope-payload, chaosproxystats-delivered, chaosproxystats-dropped, chaosproxystats-partitioned, chaosproxystats-delayed, chaosproxystats-dropped-dead, chaos-proxy-start, chaos-proxy-register, chaos-proxy-send, chaos-proxy-partition, chaos-proxy-partition-oneway, chaos-proxy-heal, chaos-proxy-heal-oneway, chaos-proxy-stats, chaos-proxy-stop

# SplitMix64 state uses two unsigned 32-bit limbs, avoiding raw-i64 struct range guards.
@dataclass(frozen=True)
class AcrChaos__ChaosRng:
    hi: int
    lo: int

# XOR two unsigned 64-bit words, keeping each limb fixnum-safe.
# local
def acr_chaos__xor64(a: AcrChaos__ChaosRng, b: AcrChaos__ChaosRng) -> AcrChaos__ChaosRng:
    return acr_chaos__make_chaosrng(
        (acr_chaos__chaosrng_hi(a) ^ acr_chaos__chaosrng_hi(b)),
        (acr_chaos__chaosrng_lo(a) ^ acr_chaos__chaosrng_lo(b))
    )

# Logical right shift by 1..31 bits across the unsigned limb boundary.
# local
def acr_chaos__shr64(a: AcrChaos__ChaosRng, n: int) -> AcrChaos__ChaosRng:
    return acr_chaos__make_chaosrng(
        (acr_chaos__chaosrng_hi(a) >> (n & 63)),
        ((acr_chaos__chaosrng_lo(a) >> (n & 63)) | (al_wrap((acr_chaos__chaosrng_hi(a) << (al_wrap((32 - n)) & 63))) & 4294967295))
    )

# Multiply modulo 2^64 using 16-bit schoolbook limbs; intermediates fit in 34 bits.
# local
def acr_chaos__mul64(a: AcrChaos__ChaosRng, b: AcrChaos__ChaosRng) -> AcrChaos__ChaosRng:
    a0 = (acr_chaos__chaosrng_lo(a) & 65535)
    a1 = (acr_chaos__chaosrng_lo(a) >> 16)
    a2 = (acr_chaos__chaosrng_hi(a) & 65535)
    a3 = (acr_chaos__chaosrng_hi(a) >> 16)
    b0 = (acr_chaos__chaosrng_lo(b) & 65535)
    b1 = (acr_chaos__chaosrng_lo(b) >> 16)
    b2 = (acr_chaos__chaosrng_hi(b) & 65535)
    b3 = (acr_chaos__chaosrng_hi(b) >> 16)
    c0 = (a0 * b0)
    c1 = ((a1 * b0) + (a0 * b1) + (c0 >> 16))
    c2 = ((a2 * b0) + (a1 * b1) + (a0 * b2) + (c1 >> 16))
    c3 = ((a3 * b0) + (a2 * b1) + (a1 * b2) + (a0 * b3) + (c2 >> 16))
    return acr_chaos__make_chaosrng(
        ((c2 & 65535) | al_wrap(((c3 & 65535) << 16))),
        ((c0 & 65535) | al_wrap(((c1 & 65535) << 16)))
    )

# Standard SplitMix64 avalanche with the published multipliers and logical shifts.
# local
def acr_chaos__mix64(z: AcrChaos__ChaosRng) -> AcrChaos__ChaosRng:
    a = acr_chaos__mul64(acr_chaos__xor64(z, acr_chaos__shr64(z, 30)), acr_chaos__make_chaosrng(3210233709, 484763065))
    b = acr_chaos__mul64(acr_chaos__xor64(a, acr_chaos__shr64(a, 27)), acr_chaos__make_chaosrng(2496678331, 321982955))
    return acr_chaos__xor64(b, acr_chaos__shr64(b, 31))

# Preserve signed seed bits, sign-extending negative guarded Alien i64 seeds into 64-bit state.
def acr_chaos__chaos_rng_new(seed: int) -> AcrChaos__ChaosRng:
    return acr_chaos__make_chaosrng(((seed >> 32) & 4294967295), (seed & 4294967295))

# Add the SplitMix64 Weyl increment with explicit carry and modulo-32-bit limb masking.
# local
def acr_chaos__advance64(rng: AcrChaos__ChaosRng) -> AcrChaos__ChaosRng:
    lo = (acr_chaos__chaosrng_lo(rng) + 2135587861)
    return acr_chaos__make_chaosrng(
        ((acr_chaos__chaosrng_hi(rng) + 2654435769 + (lo >> 32)) & 4294967295),
        (lo & 4294967295)
    )

# Expose the exact first standard unsigned SplitMix64 output as (hi, lo) limbs.
def acr_chaos__chaos_rng_splitmix(seed: int) -> AcrChaos__ChaosRng:
    return acr_chaos__mix64(acr_chaos__advance64(acr_chaos__chaos_rng_new(seed)))

# Return the exact unsigned 64-bit output limbs plus next state, without losing low output bits.
def acr_chaos__chaos_rng_next64(rng: AcrChaos__ChaosRng) -> tuple[AcrChaos__ChaosRng, AcrChaos__ChaosRng]:
    s = acr_chaos__advance64(rng)
    return cons(acr_chaos__mix64(s), s)

# Advance the full 64-bit stream; return its top 60 bits as a guarded fixnum sample plus next state.
def acr_chaos__chaos_rng_next(rng: AcrChaos__ChaosRng) -> tuple[int, AcrChaos__ChaosRng]:
    p = acr_chaos__chaos_rng_next64(rng)
    out = head(p)
    return cons((al_wrap((acr_chaos__chaosrng_hi(out) << 28)) | (acr_chaos__chaosrng_lo(out) >> 4)), tail(p))

# Reject the short modulo tail so bounded fixnum samples are unbiased.
# local
def acr_chaos__range_loop(rng: AcrChaos__ChaosRng, lo: int, span: int, limit: int) -> tuple[int, AcrChaos__ChaosRng]:
    p = acr_chaos__chaos_rng_next(rng)
    if (head(p) <= limit):
        return cons((lo + (head(p) % span)), tail(p))
    else:
        return acr_chaos__range_loop(tail(p), lo, span, limit)

# Sample inclusive fixnum bounds; spans exceeding the guarded fixnum maximum fail explicitly.
def acr_chaos__chaos_rng_range(rng: AcrChaos__ChaosRng, lo: int, hi: int) -> tuple[int, AcrChaos__ChaosRng]:
    if (hi <= lo):
        return cons(lo, rng)
    else:
        span = ((hi - lo) + 1)
        if (span > 1152921504606846975):
            raise RuntimeError("chaos-rng-range: span exceeds fixnum maximum")
        else:
            return acr_chaos__range_loop(rng, lo, span, ((al_div(1152921504606846976, span) * span) - 1))

# Sample a clamped percent probability; endpoints consume no randomness.
def acr_chaos__chaos_rng_prob(rng: AcrChaos__ChaosRng, pct: int) -> tuple[bool, AcrChaos__ChaosRng]:
    if (pct <= 0):
        return cons(None, rng)
    elif (pct >= 100):
        return cons(True, rng)
    else:
        p = acr_chaos__chaos_rng_range(rng, 0, 99)
        return cons(al_bool((head(p) < pct)), tail(p))

# Sample a clamped per-thousand probability; endpoints consume no randomness.
def acr_chaos__chaos_rng_chance(rng: AcrChaos__ChaosRng, permille: int) -> tuple[bool, AcrChaos__ChaosRng]:
    if (permille <= 0):
        return cons(None, rng)
    elif (permille >= 1000):
        return cons(True, rng)
    else:
        p = acr_chaos__chaos_rng_range(rng, 0, 999)
        return cons(al_bool((head(p) < permille)), tail(p))

# Stable priority timer entry; seq breaks equal-deadline ties in insertion order.
@dataclass(frozen=True)
class AcrChaos__SimTimer:
    fire_ms: int
    seq: int
    node: str
    tag: str
    payload: str

# Immutable monotonic time and sorted timer queue, advancing directly to the next deadline.
@dataclass(frozen=True)
class AcrChaos__SimClock:
    now_ms: int
    next_seq: int
    queue: list[AcrChaos__SimTimer]

# Restore a scanned reverse prefix without non-tail recursion.
# local
def acr_chaos__rev_append[A](pre: list[A], xs: list[A]) -> list[A]:
    if (pre is None):
        return xs
    else:
        return acr_chaos__rev_append(tail(pre), cons(head(pre), xs))

# Stable priority insertion keeps all timer deadlines ordered.
# local
def acr_chaos__timer_insert(item: AcrChaos__SimTimer, q: list[AcrChaos__SimTimer], acc: list[AcrChaos__SimTimer]) -> list[AcrChaos__SimTimer]:
    if (q is None):
        return acr_chaos__rev_append(acc, [item])
    elif (acr_chaos__simtimer_fire_ms(item) < acr_chaos__simtimer_fire_ms(head(q))):
        return acr_chaos__rev_append(acc, cons(item, q))
    else:
        return acr_chaos__timer_insert(item, tail(q), cons(head(q), acc))

# Add two nonnegative 61-bit fixnums, saturating at i64 max (2^60 - 1) so virtual clocks never overflow.
# local
def acr_chaos__sat_add_nonneg(a: int, b: int) -> int:
    if (b > al_wrap((1152921504606846975 - a))):
        return 1152921504606846975
    else:
        return al_wrap((a + b))

# Add a nonnegative virtual clock and a signed skew, saturating at i64 max without BigInt promotion.
# local
def acr_chaos__sat_add_signed(a: int, b: int) -> int:
    if (b >= 0):
        return acr_chaos__sat_add_nonneg(a, b)
    else:
        return al_wrap((a + b))

# Start at a nonnegative virtual millisecond timestamp.
def acr_chaos__sim_clock_new(start: int) -> AcrChaos__SimClock:
    return acr_chaos__make_simclock((0 if (start < 0) else start), 0, None)

# Expose the monotonic timestamp, not wall time.
def acr_chaos__sim_clock_now(clk: AcrChaos__SimClock) -> int:
    return acr_chaos__simclock_now_ms(clk)

# Count queued timers, including deadlines already passed by explicit advance.
def acr_chaos__sim_clock_pending(clk: AcrChaos__SimClock) -> int:
    return al_len(acr_chaos__simclock_queue(clk))

# Clamp past deadlines to now and preserve FIFO order for ties.
def acr_chaos__sim_clock_schedule_at(clk: AcrChaos__SimClock, at_ms: int, node: str, tag: str, payload: str) -> AcrChaos__SimClock:
    now = acr_chaos__simclock_now_ms(clk)
    fire = (now if (at_ms < now) else at_ms)
    seq = acr_chaos__simclock_next_seq(clk)
    return acr_chaos__make_simclock(
        now,
        (seq + 1),
        acr_chaos__timer_insert(acr_chaos__make_simtimer(fire, seq, node, tag, payload), acr_chaos__simclock_queue(clk), None)
    )

# Schedule relative to now; negative delays are immediate and huge delays saturate at i64 max.
def acr_chaos__sim_clock_schedule(clk: AcrChaos__SimClock, delay: int, node: str, tag: str, payload: str) -> AcrChaos__SimClock:
    return acr_chaos__sim_clock_schedule_at(clk, acr_chaos__sat_add_nonneg(acr_chaos__sim_clock_now(clk), (0 if (delay < 0) else delay)), node, tag, payload)

# Pop one timer and jump to its deadline; empty queues return nil without changing time.
def acr_chaos__sim_clock_pop(clk: AcrChaos__SimClock) -> tuple[AcrChaos__SimTimer | None, AcrChaos__SimClock]:
    q = acr_chaos__simclock_queue(clk)
    if (q is None):
        return cons(None, clk)
    else:
        fire = acr_chaos__simtimer_fire_ms(head(q))
        now = acr_chaos__sim_clock_now(clk)
        return cons(
            head(q),
            acr_chaos__make_simclock(
                (fire if (fire > now) else now),
                acr_chaos__simclock_next_seq(clk),
                tail(q)
            )
        )

# Tail-recursively remove all timers matching seq while preserving deadline order.
# local
def acr_chaos__timer_remove_seq(seq: int, q: list[AcrChaos__SimTimer], acc: list[AcrChaos__SimTimer]) -> list[AcrChaos__SimTimer]:
    if (q is None):
        return reverse(acc)
    elif al_num_eq(acr_chaos__simtimer_seq(head(q)), seq):
        return acr_chaos__timer_remove_seq(seq, tail(q), acc)
    else:
        return acr_chaos__timer_remove_seq(seq, tail(q), cons(head(q), acc))

# Cancel exactly the timer identity returned by simtimer-seq; unknown identities leave the clock unchanged.
def acr_chaos__chaos_clock_cancel(clk: AcrChaos__SimClock, seq: int) -> AcrChaos__SimClock:
    return acr_chaos__make_simclock(
        acr_chaos__simclock_now_ms(clk),
        acr_chaos__simclock_next_seq(clk),
        acr_chaos__timer_remove_seq(seq, acr_chaos__simclock_queue(clk), None)
    )

# Advance monotonically without discarding overdue timers, saturating at i64 max.
def acr_chaos__sim_clock_advance(clk: AcrChaos__SimClock, delta: int) -> AcrChaos__SimClock:
    return acr_chaos__make_simclock(
        acr_chaos__sat_add_nonneg(acr_chaos__sim_clock_now(clk), (0 if (delta < 0) else delta)),
        acr_chaos__simclock_next_seq(clk),
        acr_chaos__simclock_queue(clk)
    )

# Percent probabilities and inclusive latency bounds; reorder adds extra latency.
@dataclass(frozen=True)
class AcrChaos__FaultConfig:
    drop_pct: int
    dup_pct: int
    min_delay_ms: int
    max_delay_ms: int
    reorder_pct: int

# Virtual event identity survives delays and determines FIFO ties.
@dataclass(frozen=True)
class AcrChaos__SimEvent:
    deliver_ms: int
    seq: int
    kind: str
    src: str
    dst: str
    payload: str

# Dispatches preserve exact application payload bytes; fault records serialize their control arguments.
@dataclass(frozen=True)
class AcrChaos__TraceEntry:
    step: int
    virtual_ms: int
    kind: str
    src: str
    dst: str
    payload: str

# Chronological public trace, stored reversed inside worlds for O(1) recording.
type AcrChaos__SimTrace = list[AcrChaos__TraceEntry]

# Persistent complete simulator state. No map iteration or host entropy influences dispatch.
@dataclass(frozen=True)
class AcrChaos__SimWorld:
    now_ms: int
    step: int
    next_seq: int
    rng: AcrChaos__ChaosRng
    cfg: AcrChaos__FaultConfig
    queue: list[AcrChaos__SimEvent]
    partitions: dict[str, bool]
    crashed: dict[str, bool]
    clock_skew: dict[str, int]
    trace_rev: AcrChaos__SimTrace

# Exact first failure, or ok with sentinel seed -1 when every checked run passes.
@dataclass(frozen=True)
class AcrChaos__CheckResult:
    ok: bool
    seed: int
    step: int
    trace: AcrChaos__SimTrace
    detail: str

# Length framing avoids link collisions when node names themselves contain arrows or delimiters.
# local
def acr_chaos__link_key(a: str, b: str) -> str:
    return (str(al_len(a)) + ":" + a + b)

# Clamp percent parameters at their public boundary.
# local
def acr_chaos__pct(x: int) -> int:
    if (x < 0):
        return 0
    elif (x > 100):
        return 100
    else:
        return x

# Fault-free fixed one-millisecond transport.
def acr_chaos__fault_config_default() -> AcrChaos__FaultConfig:
    return acr_chaos__make_faultconfig(0, 0, 1, 1, 0)

# Canonicalize public probabilities and negative/reversed latency bounds.
def acr_chaos__fault_config_make(drop: int, dup: int, min_ms: int, max_ms: int, reorder: int) -> AcrChaos__FaultConfig:
    lo = (0 if (min_ms < 0) else min_ms)
    return acr_chaos__make_faultconfig(
        acr_chaos__pct(drop),
        acr_chaos__pct(dup),
        lo,
        (lo if (max_ms < lo) else max_ms),
        acr_chaos__pct(reorder)
    )

# Seed a fresh persistent network without external entropy.
def acr_chaos__sim_world_new(seed: int, cfg: AcrChaos__FaultConfig) -> AcrChaos__SimWorld:
    return acr_chaos__make_simworld(0, 0, 0, acr_chaos__chaos_rng_new(seed), cfg, None, {}, {}, {}, None)

# Expose global virtual time, unaffected by node skew.
def acr_chaos__sim_world_now(w: AcrChaos__SimWorld) -> int:
    return acr_chaos__simworld_now_ms(w)

# Count dispatched queue entries, including blocked arrivals.
def acr_chaos__sim_world_step_count(w: AcrChaos__SimWorld) -> int:
    return acr_chaos__simworld_step(w)

# Count queued messages and timers.
def acr_chaos__sim_world_pending(w: AcrChaos__SimWorld) -> int:
    return al_len(acr_chaos__simworld_queue(w))

# Return chronological immutable records.
def acr_chaos__sim_world_trace(w: AcrChaos__SimWorld) -> AcrChaos__SimTrace:
    return reverse(acr_chaos__simworld_trace_rev(w))

# Record control faults and dispatches without advancing the dispatch step.
# local
def acr_chaos__record(w: AcrChaos__SimWorld, kind: str, a: str, b: str, payload: str) -> AcrChaos__SimWorld:
    return acr_chaos__make_simworld(
        acr_chaos__simworld_now_ms(w),
        acr_chaos__simworld_step(w),
        acr_chaos__simworld_next_seq(w),
        acr_chaos__simworld_rng(w),
        acr_chaos__simworld_cfg(w),
        acr_chaos__simworld_queue(w),
        acr_chaos__simworld_partitions(w),
        acr_chaos__simworld_crashed(w),
        acr_chaos__simworld_clock_skew(w),
        cons(
            acr_chaos__make_traceentry(
                acr_chaos__simworld_step(w),
                acr_chaos__simworld_now_ms(w),
                kind,
                a,
                b,
                payload
            ),
            acr_chaos__simworld_trace_rev(w)
        )
    )

# Replace network partitions while retaining every other world component.
# local
def acr_chaos__set_parts(w: AcrChaos__SimWorld, parts: dict[str, bool]) -> AcrChaos__SimWorld:
    return acr_chaos__make_simworld(
        acr_chaos__simworld_now_ms(w),
        acr_chaos__simworld_step(w),
        acr_chaos__simworld_next_seq(w),
        acr_chaos__simworld_rng(w),
        acr_chaos__simworld_cfg(w),
        acr_chaos__simworld_queue(w),
        parts,
        acr_chaos__simworld_crashed(w),
        acr_chaos__simworld_clock_skew(w),
        acr_chaos__simworld_trace_rev(w)
    )

# Set and trace local skew; it never changes the global scheduler's monotonic ordering.
def acr_chaos__sim_world_set_skew(w: AcrChaos__SimWorld, node: str, skew: int) -> AcrChaos__SimWorld:
    return acr_chaos__record(acr_chaos__make_simworld(
        acr_chaos__simworld_now_ms(w),
        acr_chaos__simworld_step(w),
        acr_chaos__simworld_next_seq(w),
        acr_chaos__simworld_rng(w),
        acr_chaos__simworld_cfg(w),
        acr_chaos__simworld_queue(w),
        acr_chaos__simworld_partitions(w),
        acr_chaos__simworld_crashed(w),
        map_put(acr_chaos__simworld_clock_skew(w), node, skew),
        acr_chaos__simworld_trace_rev(w)
    ), sym("skew"), node, node, str(skew))

# Local perceived time may be negative; positive overflow saturates at i64 max.
def acr_chaos__sim_world_node_time(w: AcrChaos__SimWorld, node: str) -> int:
    return acr_chaos__sat_add_signed(acr_chaos__sim_world_now(w), al_map_get_or(acr_chaos__simworld_clock_skew(w), node, 0))

# Block a directed link, without blocking reverse traffic.
def acr_chaos__chaos_partition_oneway(w: AcrChaos__SimWorld, a: str, b: str) -> AcrChaos__SimWorld:
    return acr_chaos__record(acr_chaos__set_parts(w, map_put(acr_chaos__simworld_partitions(w), acr_chaos__link_key(a, b), True)), sym("partition-oneway"), a, b, "")

# Block both directed links atomically.
def acr_chaos__chaos_partition(w: AcrChaos__SimWorld, a: str, b: str) -> AcrChaos__SimWorld:
    return acr_chaos__record(acr_chaos__set_parts(w, map_put(map_put(acr_chaos__simworld_partitions(w), acr_chaos__link_key(a, b), True), acr_chaos__link_key(b, a), True)), sym("partition"), a, b, "")

# Heal only the selected direction, retaining reverse-link isolation.
def acr_chaos__chaos_heal_oneway(w: AcrChaos__SimWorld, a: str, b: str) -> AcrChaos__SimWorld:
    return acr_chaos__record(acr_chaos__set_parts(w, map_del(acr_chaos__simworld_partitions(w), acr_chaos__link_key(a, b))), sym("heal-oneway"), a, b, "")

# Heal both directed links without affecting unrelated partitions.
def acr_chaos__chaos_heal(w: AcrChaos__SimWorld, a: str, b: str) -> AcrChaos__SimWorld:
    return acr_chaos__record(acr_chaos__set_parts(w, map_del(map_del(acr_chaos__simworld_partitions(w), acr_chaos__link_key(a, b)), acr_chaos__link_key(b, a))), sym("heal"), a, b, "")

# Heal every link explicitly, recording the transition.
def acr_chaos__chaos_heal_all(w: AcrChaos__SimWorld) -> AcrChaos__SimWorld:
    return acr_chaos__record(acr_chaos__set_parts(w, {}), sym("heal-all"), "", "", "")

# Query a directed partition using a collision-free key.
def acr_chaos__chaos_is_partitioned(w: AcrChaos__SimWorld, a: str, b: str) -> bool:
    return al_map_get_or(acr_chaos__simworld_partitions(w), acr_chaos__link_key(a, b), None)

# Tail-recursively purge all pending timers destined for a crashed node.
# local
def acr_chaos__purge_node_timers(node: str, q: list[AcrChaos__SimEvent], acc: list[AcrChaos__SimEvent]) -> list[AcrChaos__SimEvent]:
    if (q is None):
        return reverse(acc)
    elif (al_eq(acr_chaos__simevent_kind(head(q)), sym("timer")) and
        al_equal(acr_chaos__simevent_dst(head(q)), node)):
        return acr_chaos__purge_node_timers(node, tail(q), acc)
    else:
        return acr_chaos__purge_node_timers(node, tail(q), cons(head(q), acc))

# Purge volatile timers on crash and queue lifecycle notifications for the workload callback.
# local
def acr_chaos__node_status(w: AcrChaos__SimWorld, node: str, down: bool) -> AcrChaos__SimWorld:
    q = (
        acr_chaos__purge_node_timers(node, acr_chaos__simworld_queue(w), None)
        if al_truthy(down)
        else acr_chaos__simworld_queue(w)
    )
    seq = acr_chaos__simworld_next_seq(w)
    kind = (sym("crash") if al_truthy(down) else sym("restart"))
    return acr_chaos__record(acr_chaos__make_simworld(
        acr_chaos__simworld_now_ms(w),
        acr_chaos__simworld_step(w),
        (seq + 1),
        acr_chaos__simworld_rng(w),
        acr_chaos__simworld_cfg(w),
        acr_chaos__event_insert(acr_chaos__make_simevent(acr_chaos__sim_world_now(w), seq, kind, node, node, ""), q, None),
        acr_chaos__simworld_partitions(w),
        map_put(acr_chaos__simworld_crashed(w), node, down),
        acr_chaos__simworld_clock_skew(w),
        acr_chaos__simworld_trace_rev(w)
    ), kind, node, node, "")

# Crash purges this node's timers; in-flight packets to other nodes retain their transport semantics.
def acr_chaos__chaos_crash(w: AcrChaos__SimWorld, node: str) -> AcrChaos__SimWorld:
    return acr_chaos__node_status(w, node, True)

# Restart notifies the workload to initialize fresh volatile state, without resurrecting old timers.
def acr_chaos__chaos_restart(w: AcrChaos__SimWorld, node: str) -> AcrChaos__SimWorld:
    return acr_chaos__node_status(w, node, None)

# Query virtual liveness.
def acr_chaos__chaos_is_crashed(w: AcrChaos__SimWorld, node: str) -> bool:
    return al_map_get_or(acr_chaos__simworld_crashed(w), node, None)

# Compare priority by deadline and immutable event sequence.
# local
def acr_chaos__event_before(a: AcrChaos__SimEvent, b: AcrChaos__SimEvent) -> bool:
    return (
        al_bool((acr_chaos__simevent_deliver_ms(a) < acr_chaos__simevent_deliver_ms(b))) or
        (
            al_bool(al_num_eq(acr_chaos__simevent_deliver_ms(a), acr_chaos__simevent_deliver_ms(b))) and
            al_bool((acr_chaos__simevent_seq(a) < acr_chaos__simevent_seq(b)))
        )
    )

# Stable sorted insertion supports jitter, duplicates, and explicit queue delay faults.
# local
def acr_chaos__event_insert(ev: AcrChaos__SimEvent, q: list[AcrChaos__SimEvent], acc: list[AcrChaos__SimEvent]) -> list[AcrChaos__SimEvent]:
    if (q is None):
        return acr_chaos__rev_append(acc, [ev])
    elif al_truthy(acr_chaos__event_before(ev, head(q))):
        return acr_chaos__rev_append(acc, cons(ev, q))
    else:
        return acr_chaos__event_insert(ev, tail(q), cons(head(q), acc))

# Replace queue, RNG, and next sequence together after scheduling.
# local
def acr_chaos__set_queue(w: AcrChaos__SimWorld, q: list[AcrChaos__SimEvent], rng: AcrChaos__ChaosRng, seq: int) -> AcrChaos__SimWorld:
    return acr_chaos__make_simworld(
        acr_chaos__simworld_now_ms(w),
        acr_chaos__simworld_step(w),
        seq,
        rng,
        acr_chaos__simworld_cfg(w),
        q,
        acr_chaos__simworld_partitions(w),
        acr_chaos__simworld_crashed(w),
        acr_chaos__simworld_clock_skew(w),
        acr_chaos__simworld_trace_rev(w)
    )

# Sample transport jitter; reorder extends a subset of deadlines by up to four jitter spans,
# clamping span products and sums to 61-bit i64 max so extreme FaultConfigs never overflow.
# local
def acr_chaos__sample_delay(rng: AcrChaos__ChaosRng, cfg: AcrChaos__FaultConfig) -> tuple[int, AcrChaos__ChaosRng]:
    lo = acr_chaos__faultconfig_min_delay_ms(cfg)
    hi0 = acr_chaos__faultconfig_max_delay_ms(cfg)
    hi = (al_wrap((hi0 - 1)) if (al_wrap((hi0 - lo)) >= 1152921504606846975) else hi0)
    p = acr_chaos__chaos_rng_range(rng, lo, hi)
    r = acr_chaos__chaos_rng_prob(tail(p), acr_chaos__faultconfig_reorder_pct(cfg))
    if al_truthy(head(r)):
        span = al_wrap((al_wrap((hi - lo)) + 1))
        extra_hi = (1152921504606846975 if (span > 288230376151711743) else al_wrap((span * 4)))
        extra = acr_chaos__chaos_rng_range(tail(r), span, extra_hi)
        return cons(acr_chaos__sat_add_nonneg(head(p), head(extra)), tail(extra))
    else:
        return cons(head(p), tail(r))

# Enqueue a message at an absolute deadline with a fresh deterministic identity.
# local
def acr_chaos__enqueue_msg(w: AcrChaos__SimWorld, a: str, b: str, payload: str, delay: int, rng: AcrChaos__ChaosRng) -> AcrChaos__SimWorld:
    seq = acr_chaos__simworld_next_seq(w)
    return acr_chaos__set_queue(w, acr_chaos__event_insert(acr_chaos__make_simevent(
        acr_chaos__sat_add_nonneg(acr_chaos__sim_world_now(w), (0 if (delay < 0) else delay)),
        seq,
        sym("msg"),
        a,
        b,
        payload
    ), acr_chaos__simworld_queue(w), None), rng, (seq + 1))

# Apply send-time faults and independently jitter duplicates; blocked sends are traced and consume no RNG draws.
def acr_chaos__sim_world_send(w: AcrChaos__SimWorld, a: str, b: str, payload: str) -> AcrChaos__SimWorld:
    if (al_truthy(acr_chaos__chaos_is_crashed(w, a)) or
        al_truthy(acr_chaos__chaos_is_crashed(w, b)) or
        al_truthy(acr_chaos__chaos_is_partitioned(w, a, b))):
        return acr_chaos__record(w, sym("drop"), a, b, payload)
    else:
        cfg = acr_chaos__simworld_cfg(w)
        drop = acr_chaos__chaos_rng_prob(acr_chaos__simworld_rng(w), acr_chaos__faultconfig_drop_pct(cfg))
        if al_truthy(head(drop)):
            return acr_chaos__record(acr_chaos__set_queue(w, acr_chaos__simworld_queue(w), tail(drop), acr_chaos__simworld_next_seq(w)), sym("drop"), a, b, payload)
        else:
            delay = acr_chaos__sample_delay(tail(drop), cfg)
            dup = acr_chaos__chaos_rng_prob(tail(delay), acr_chaos__faultconfig_dup_pct(cfg))
            w1 = acr_chaos__enqueue_msg(w, a, b, payload, head(delay), tail(dup))
            if al_truthy(head(dup)):
                d2 = acr_chaos__sample_delay(tail(dup), cfg)
                return acr_chaos__record(acr_chaos__enqueue_msg(w1, a, b, payload, head(d2), tail(d2)), sym("dup"), a, b, payload)
            else:
                return w1

# Node timers bypass partitions; attempts to schedule while crashed are dropped immediately.
def acr_chaos__sim_world_schedule_timer(w: AcrChaos__SimWorld, delay: int, node: str, payload: str) -> AcrChaos__SimWorld:
    if al_truthy(acr_chaos__chaos_is_crashed(w, node)):
        return acr_chaos__record(w, sym("drop"), node, node, payload)
    else:
        seq = acr_chaos__simworld_next_seq(w)
        return acr_chaos__set_queue(w, acr_chaos__event_insert(acr_chaos__make_simevent(
            acr_chaos__sat_add_nonneg(acr_chaos__sim_world_now(w), (0 if (delay < 0) else delay)),
            seq,
            sym("timer"),
            node,
            node,
            payload
        ), acr_chaos__simworld_queue(w), None), acr_chaos__simworld_rng(w), (seq + 1))

# Dispatch exactly one queue entry. nil means empty OR blocked; callers inspect pending count to continue.
def acr_chaos__sim_world_step(w: AcrChaos__SimWorld) -> tuple[AcrChaos__SimEvent | None, AcrChaos__SimWorld]:
    q = acr_chaos__simworld_queue(w)
    if (q is None):
        return cons(None, w)
    else:
        ev = head(q)
        at_ms = acr_chaos__simevent_deliver_ms(ev)
        now = acr_chaos__sim_world_now(w)
        w1 = acr_chaos__make_simworld(
            (at_ms if (at_ms > now) else now),
            (acr_chaos__simworld_step(w) + 1),
            acr_chaos__simworld_next_seq(w),
            acr_chaos__simworld_rng(w),
            acr_chaos__simworld_cfg(w),
            tail(q),
            acr_chaos__simworld_partitions(w),
            acr_chaos__simworld_crashed(w),
            acr_chaos__simworld_clock_skew(w),
            acr_chaos__simworld_trace_rev(w)
        )
        blocked = (
            al_or(
                acr_chaos__chaos_is_crashed(w, acr_chaos__simevent_dst(ev)),
                lambda: (
                    acr_chaos__chaos_is_partitioned(w, acr_chaos__simevent_src(ev), acr_chaos__simevent_dst(ev))
                    if al_eq(acr_chaos__simevent_kind(ev), sym("msg"))
                    else None
                )
            )
            if (not (al_eq(acr_chaos__simevent_kind(ev), sym("crash")) or
                al_eq(acr_chaos__simevent_kind(ev), sym("restart"))))
            else None
        )
        return cons(
            (None if al_truthy(blocked) else ev),
            acr_chaos__record(w1, (sym("drop") if al_truthy(blocked) else acr_chaos__simevent_kind(ev)), acr_chaos__simevent_src(ev), acr_chaos__simevent_dst(ev), acr_chaos__simevent_payload(ev))
        )

# Compare all record fields, including payload bytes and fault transitions.
def acr_chaos__sim_trace_equal(a: AcrChaos__SimTrace, b: AcrChaos__SimTrace) -> bool:
    return al_equal(a, b)

# Canonical S-expression serialization is unambiguous even for newlines, arrows, and quotes in payloads.
def acr_chaos__sim_trace_format(tr: AcrChaos__SimTrace) -> str:
    return str(tr)

# Check initial state and every dispatch, bounding dropped arrivals as well as delivered events.
# local
def acr_chaos__run_seed[S](seed: int, rem: int, state: S, w: AcrChaos__SimWorld, step_fn: Callable[[AcrChaos__SimEvent, S, AcrChaos__SimWorld], tuple[S, AcrChaos__SimWorld]], inv: Callable[[S, AcrChaos__SimWorld], str | None]) -> AcrChaos__CheckResult | None:
    err = inv(state, w)
    if (not (err is None)):
        return acr_chaos__make_checkresult(
            None,
            seed,
            acr_chaos__simworld_step(w),
            acr_chaos__sim_world_trace(w),
            err
        )
    elif ((rem <= 0) or al_num_eq(acr_chaos__sim_world_pending(w), 0)):
        return None
    else:
        p = acr_chaos__sim_world_step(w)
        ev = head(p)
        w1 = tail(p)
        if (ev is None):
            return acr_chaos__run_seed(seed, (rem - 1), state, w1, step_fn, inv)
        else:
            res = step_fn(ev, state, w1)
            return acr_chaos__run_seed(seed, (rem - 1), head(res), tail(res), step_fn, inv)

# Stop at the first failing seed and retain its exact diagnostic and trace.
# local
def acr_chaos__seeds_loop[S](seed: int, n: int, steps: int, cfg: AcrChaos__FaultConfig, init: Callable[[int, AcrChaos__SimWorld], tuple[S, AcrChaos__SimWorld]], step_fn: Callable[[AcrChaos__SimEvent, S, AcrChaos__SimWorld], tuple[S, AcrChaos__SimWorld]], inv: Callable[[S, AcrChaos__SimWorld], str | None]) -> AcrChaos__CheckResult:
    if (n <= 0):
        return acr_chaos__make_checkresult(True, -1, 0, None, "")
    else:
        p = init(seed, acr_chaos__sim_world_new(seed, cfg))
        fail = acr_chaos__run_seed(seed, steps, head(p), tail(p), step_fn, inv)
        next_seed = (-1152921504606846976 if al_num_eq(seed, 1152921504606846975) else al_wrap((seed + 1)))
        if (fail is None):
            return acr_chaos__seeds_loop(next_seed, (n - 1), steps, cfg, init, step_fn, inv)
        else:
            return fail

# Workload transitions and invariant are pure callbacks; nil diagnostic means invariant holds.
def acr_chaos__chaos_check_seeds[S](seed: int, n: int, steps: int, cfg: AcrChaos__FaultConfig, init: Callable[[int, AcrChaos__SimWorld], tuple[S, AcrChaos__SimWorld]], step_fn: Callable[[AcrChaos__SimEvent, S, AcrChaos__SimWorld], tuple[S, AcrChaos__SimWorld]], inv: Callable[[S, AcrChaos__SimWorld], str | None]) -> AcrChaos__CheckResult:
    return acr_chaos__seeds_loop(seed, n, steps, cfg, init, step_fn, inv)

# Faults apply before dispatch at-step; delay/drop select queued messages by directed link.
@dataclass(frozen=True)
class AcrChaos__FaultOp:
    at_step: int
    kind: str
    a: str
    b: str
    param: int

# Replay schedules use nonnegative nondecreasing dispatch indexes, not stable event identities.
type AcrChaos__FaultSchedule = list[AcrChaos__FaultOp]

# Shrinker result reports reproduction and predicate evaluations, never claiming global minimality.
@dataclass(frozen=True)
class AcrChaos__ShrinkResult:
    reproduced: bool
    orig_len: int
    min_len: int
    evals: int
    schedule: AcrChaos__FaultSchedule

# Rebuild a sorted event queue after delaying or dropping every queued message on a directed link.
# local
def acr_chaos__fault_queue(q: list[AcrChaos__SimEvent], op: AcrChaos__FaultOp, out: list[AcrChaos__SimEvent]) -> list[AcrChaos__SimEvent]:
    if (q is None):
        return out
    else:
        ev = head(q)
        hit = (
            al_eq(acr_chaos__simevent_kind(ev), sym("msg")) and
            (
                al_equal(acr_chaos__simevent_src(ev), acr_chaos__faultop_a(op)) and
                al_equal(acr_chaos__simevent_dst(ev), acr_chaos__faultop_b(op))
            )
        )
        if (al_truthy(hit) and al_eq(acr_chaos__faultop_kind(op), sym("drop"))):
            return acr_chaos__fault_queue(tail(q), op, out)
        elif (al_truthy(hit) and al_eq(acr_chaos__faultop_kind(op), sym("delay"))):
            d = acr_chaos__faultop_param(op)
            return acr_chaos__fault_queue(tail(q), op, acr_chaos__event_insert(acr_chaos__make_simevent(
                acr_chaos__sat_add_nonneg(acr_chaos__simevent_deliver_ms(ev), (0 if (d < 0) else d)),
                acr_chaos__simevent_seq(ev),
                acr_chaos__simevent_kind(ev),
                acr_chaos__simevent_src(ev),
                acr_chaos__simevent_dst(ev),
                acr_chaos__simevent_payload(ev)
            ), out, None))
        else:
            return acr_chaos__fault_queue(tail(q), op, acr_chaos__event_insert(ev, out, None))

# Apply one explicit injection now; schedule timing belongs to chaos-schedule-step, not this primitive.
def acr_chaos__chaos_apply_fault(w: AcrChaos__SimWorld, op: AcrChaos__FaultOp) -> AcrChaos__SimWorld:
    k = acr_chaos__faultop_kind(op)
    a = acr_chaos__faultop_a(op)
    b = acr_chaos__faultop_b(op)
    p = acr_chaos__faultop_param(op)
    if al_eq(k, sym("partition")):
        return acr_chaos__chaos_partition(w, a, b)
    elif al_eq(k, sym("partition-oneway")):
        return acr_chaos__chaos_partition_oneway(w, a, b)
    elif al_eq(k, sym("heal-oneway")):
        return acr_chaos__chaos_heal_oneway(w, a, b)
    elif al_eq(k, sym("heal")):
        return acr_chaos__chaos_heal(w, a, b)
    elif al_eq(k, sym("heal-all")):
        return acr_chaos__chaos_heal_all(w)
    elif al_eq(k, sym("crash")):
        return acr_chaos__chaos_crash(w, a)
    elif al_eq(k, sym("restart")):
        return acr_chaos__chaos_restart(w, a)
    elif al_eq(k, sym("skew")):
        return acr_chaos__sim_world_set_skew(w, a, p)
    elif al_eq(k, sym("inject")):
        return acr_chaos__record(acr_chaos__sim_world_schedule_timer(w, p, a, b), sym("inject"), a, a, str([p, b]))
    elif (al_eq(k, sym("drop")) or al_eq(k, sym("delay"))):
        return acr_chaos__record(acr_chaos__set_queue(w, acr_chaos__fault_queue(acr_chaos__simworld_queue(w), op, None), acr_chaos__simworld_rng(w), acr_chaos__simworld_next_seq(w)), k, a, b, str(p))
    else:
        raise RuntimeError(("chaos-apply-fault: unknown kind " + str(k)))

# Reject malformed ordering rather than silently re-timing a fault hidden behind a later index.
# local
def acr_chaos__validate_schedule(sched: AcrChaos__FaultSchedule, previous: int) -> bool:
    if (sched is None):
        return True
    else:
        at_step = acr_chaos__faultop_at_step(head(sched))
        if (at_step < previous):
            raise RuntimeError("chaos schedule: indexes must be nonnegative and nondecreasing")
        else:
            return acr_chaos__validate_schedule(tail(sched), at_step)

# Apply the validated due prefix, preserving order for equal dispatch indexes.
# local
def acr_chaos__apply_due(w: AcrChaos__SimWorld, sched: AcrChaos__FaultSchedule) -> tuple[AcrChaos__FaultSchedule, AcrChaos__SimWorld]:
    if ((sched is None) or (acr_chaos__faultop_at_step(head(sched)) > acr_chaos__simworld_step(w))):
        return cons(sched, w)
    else:
        return acr_chaos__apply_due(acr_chaos__chaos_apply_fault(w, head(sched)), tail(sched))

# Apply all due faults without dispatching; retained indexes refer to the reduced run's dispatch count.
def acr_chaos__chaos_schedule_step(w: AcrChaos__SimWorld, sched: AcrChaos__FaultSchedule) -> tuple[AcrChaos__FaultSchedule, AcrChaos__SimWorld]:
    acr_chaos__validate_schedule(sched, 0)
    return acr_chaos__apply_due(w, sched)

# Remove a contiguous list interval without changing retained fault dispatch indexes.
# local
def acr_chaos__remove_range(xs: AcrChaos__FaultSchedule, lo: int, hi: int, idx: int, acc: AcrChaos__FaultSchedule) -> AcrChaos__FaultSchedule:
    if (xs is None):
        return reverse(acc)
    else:
        return acr_chaos__remove_range(tail(xs), lo, hi, (idx + 1), (acc if ((idx >= lo) and (idx < hi)) else cons(head(xs), acc)))

# Extract a contiguous chunk for the subset phase of ddmin.
# local
def acr_chaos__take_range(xs: AcrChaos__FaultSchedule, lo: int, hi: int, idx: int, acc: AcrChaos__FaultSchedule) -> AcrChaos__FaultSchedule:
    if ((xs is None) or (idx >= hi)):
        return reverse(acc)
    else:
        return acr_chaos__take_range(tail(xs), lo, hi, (idx + 1), (cons(head(xs), acc) if (idx >= lo) else acc))

# Test subsets then complements; nil is only a miss because empty failure is checked before ddmin.
# local
def acr_chaos__try_chunks(xs: AcrChaos__FaultSchedule, n: int, idx: int, subset: bool, evals: int, pred: Callable[[AcrChaos__FaultSchedule], bool]) -> tuple[AcrChaos__FaultSchedule | None, int]:
    if (idx >= n):
        return cons(None, evals)
    else:
        total = al_len(xs)
        lo = al_div((total * idx), n)
        hi = al_div((total * (idx + 1)), n)
        cand = (
            acr_chaos__take_range(xs, lo, hi, 0, None)
            if al_truthy(subset)
            else acr_chaos__remove_range(xs, lo, hi, 0, None)
        )
        if al_truthy(pred(cand)):
            return cons(cand, (evals + 1))
        else:
            return acr_chaos__try_chunks(xs, n, (idx + 1), subset, (evals + 1), pred)

# Refine binary partitions until every single deletion is tested on the final failing sequence.
# local
def acr_chaos__ddmin(xs: AcrChaos__FaultSchedule, n: int, orig: int, evals: int, pred: Callable[[AcrChaos__FaultSchedule], bool]) -> AcrChaos__ShrinkResult:
    total = al_len(xs)
    if (total <= 1):
        return acr_chaos__make_shrinkresult(True, orig, total, evals, xs)
    else:
        gran = (total if (n > total) else n)
        sub = acr_chaos__try_chunks(xs, gran, 0, True, evals, pred)
        if (not (head(sub) is None)):
            return acr_chaos__ddmin(head(sub), 2, orig, tail(sub), pred)
        else:
            comp = (
                cons(None, tail(sub))
                if al_num_eq(gran, 2)
                else acr_chaos__try_chunks(xs, gran, 0, None, tail(sub), pred)
            )
            if (not (head(comp) is None)):
                return acr_chaos__ddmin(head(comp), ((gran - 1) if (gran > 2) else 2), orig, tail(comp), pred)
            elif (gran < total):
                return acr_chaos__ddmin(xs, (gran * 2), orig, tail(comp), pred)
            else:
                return acr_chaos__make_shrinkresult(True, orig, total, tail(comp), xs)

# The pure predicate must identify the SAME violation, not just any failure. Result is 1-minimal.
def acr_chaos__chaos_shrink(sched: AcrChaos__FaultSchedule, pred: Callable[[AcrChaos__FaultSchedule], bool]) -> AcrChaos__ShrinkResult:
    acr_chaos__validate_schedule(sched, 0)
    orig = al_len(sched)
    if (not al_truthy(pred(sched))):
        return acr_chaos__make_shrinkresult(None, orig, orig, 1, sched)
    elif (sched is None):
        return acr_chaos__make_shrinkresult(True, 0, 0, 1, None)
    elif al_truthy(pred(None)):
        return acr_chaos__make_shrinkresult(True, orig, 0, 2, None)
    else:
        return acr_chaos__ddmin(sched, 2, orig, 2, pred)

# Routed application envelope shared by all registered actors.
@dataclass(frozen=True)
class AcrChaos__ChaosEnvelope:
    from_: str
    to: str
    payload: str

# Wave-T9A typed target mailbox, never an erased pid.
type AcrChaos__ChaosNodePid = Pid[AcrChaos__ChaosEnvelope]

# Live routing counters count attempted delivery, drops, partition blocks, delayed sends, and dead targets.
@dataclass(frozen=True)
class AcrChaos__ChaosProxyStats:
    delivered: int
    dropped: int
    partitioned: int
    delayed: int
    dropped_dead: int

# Correlated control acknowledgement carrying the caller's request ref and status tag.
@dataclass(frozen=True)
class AcrChaos__ChaosProxyAck:
    ref: int
    status: str

# Correlated stats response carrying the caller's request ref and counter snapshot.
@dataclass(frozen=True)
class AcrChaos__ChaosProxyStatsReply:
    ref: int
    stats: AcrChaos__ChaosProxyStats

# Control response mailbox is separate from the target application mailbox.
type AcrChaos__ChaosProxyReply = AcrChaos__ChaosProxyAck | AcrChaos__ChaosProxyStatsReply

# Typed live proxy protocol; serialized controls form barriers for earlier sends from the same caller.
@dataclass(frozen=True)
class AcrChaos__ProxyRegister:
    name: str
    target: AcrChaos__ChaosNodePid
    ref: int
    reply_to: Pid[AcrChaos__ChaosProxyReply]

@dataclass(frozen=True)
class AcrChaos__ProxySend:
    from_: str
    to: str
    payload: str

@dataclass(frozen=True)
class AcrChaos__ProxyPartition:
    a: str
    b: str
    ref: int
    reply_to: Pid[AcrChaos__ChaosProxyReply]

@dataclass(frozen=True)
class AcrChaos__ProxyPartitionOneway:
    a: str
    b: str
    ref: int
    reply_to: Pid[AcrChaos__ChaosProxyReply]

@dataclass(frozen=True)
class AcrChaos__ProxyHeal:
    a: str
    b: str
    ref: int
    reply_to: Pid[AcrChaos__ChaosProxyReply]

@dataclass(frozen=True)
class AcrChaos__ProxyHealOneway:
    a: str
    b: str
    ref: int
    reply_to: Pid[AcrChaos__ChaosProxyReply]

@dataclass(frozen=True)
class AcrChaos__ProxyStats:
    ref: int
    reply_to: Pid[AcrChaos__ChaosProxyReply]

@dataclass(frozen=True)
class AcrChaos__ProxyStop:
    ref: int
    reply_to: Pid[AcrChaos__ChaosProxyReply]

AcrChaos__ChaosProxyMsg = AcrChaos__ProxyRegister | AcrChaos__ProxySend | AcrChaos__ProxyPartition | AcrChaos__ProxyPartitionOneway | AcrChaos__ProxyHeal | AcrChaos__ProxyHealOneway | AcrChaos__ProxyStats | AcrChaos__ProxyStop

# Typed proxy actor mailbox.
type AcrChaos__ChaosProxyPid = Pid[AcrChaos__ChaosProxyMsg]

# Pending live envelope priority; wall deadlines are not a deterministic replay guarantee.
@dataclass(frozen=True)
class AcrChaos__ProxyPending:
    due_ms: int
    seq: int
    from_: str
    to: str
    payload: str

# Isolate host time at the live adapter boundary.
# local
# !caps: !io
def acr_chaos__wall_ms() -> int:
    return al_div(sys_time_ns(), 1000000)

# Mint a monotonic positive fixnum correlation token for synchronous proxy controls.
# local
# !caps: !io
def acr_chaos__fresh_ref() -> int:
    v = (sys_time_ns() & 1152921504606846975)
    if al_num_eq(v, 0):
        return 1
    else:
        return v

# Stable deadline insertion for seeded delays.
# local
def acr_chaos__pending_insert(ev: AcrChaos__ProxyPending, q: list[AcrChaos__ProxyPending], acc: list[AcrChaos__ProxyPending]) -> list[AcrChaos__ProxyPending]:
    if (q is None):
        return acr_chaos__rev_append(acc, [ev])
    elif (acr_chaos__proxypending_due_ms(ev) < acr_chaos__proxypending_due_ms(head(q))):
        return acr_chaos__rev_append(acc, cons(ev, q))
    else:
        return acr_chaos__pending_insert(ev, tail(q), cons(head(q), acc))

# Evict every node alias pointing to a dead pid and mark those names as dead.
# local
def acr_chaos__evict_dead_keys[M](ks: list[str], dead_pid: Pid[M], nodes: dict[str, AcrChaos__ChaosNodePid], dead: dict[str, bool]) -> tuple[dict[str, AcrChaos__ChaosNodePid], dict[str, bool]]:
    if (ks is None):
        return cons(nodes, dead)
    else:
        k = head(ks)
        if al_equal(nodes.get(k), dead_pid):
            return acr_chaos__evict_dead_keys(tail(ks), dead_pid, map_del(nodes, k), map_put(dead, k, True))
        else:
            return acr_chaos__evict_dead_keys(tail(ks), dead_pid, nodes, dead)

# Non-blockingly process all queued monitor DOWN notices before routing or flushing messages.
# local
# !caps: !actors
def acr_chaos__drain_downs(nodes: dict[str, AcrChaos__ChaosNodePid], dead: dict[str, bool]) -> tuple[dict[str, AcrChaos__ChaosNodePid], dict[str, bool]]:
    __xar_msg = recv_timeout(0)  # recv-match
    if __xar_msg is None:
        return cons(nodes, dead)
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case [_xa_m0, p, _reason] if (_xa_m0 == sym("down") and al_truthy(pidp(p))):
                next = acr_chaos__evict_dead_keys(map_keys(nodes), p, nodes, dead)
                return acr_chaos__drain_downs(head(next), tail(next))
            case [_xa_m0, _ref, p, _reason] if (_xa_m0 == sym(":down") and al_truthy(pidp(p))):
                next = acr_chaos__evict_dead_keys(map_keys(nodes), p, nodes, dead)
                return acr_chaos__drain_downs(head(next), tail(next))

# Attempt delivery only to live, unpartitioned targets; dead targets increment dropped-dead.
# local
# !caps: (!actors !try)
def acr_chaos__deliver(nodes: dict[str, AcrChaos__ChaosNodePid], dead: dict[str, bool], parts: dict[str, bool], st: AcrChaos__ChaosProxyStats, a: str, b: str, payload: str) -> AcrChaos__ChaosProxyStats:
    d = acr_chaos__chaosproxystats_delivered(st)
    dr = acr_chaos__chaosproxystats_dropped(st)
    p = acr_chaos__chaosproxystats_partitioned(st)
    dl = acr_chaos__chaosproxystats_delayed(st)
    dd = acr_chaos__chaosproxystats_dropped_dead(st)
    if al_truthy(al_map_get_or(parts, acr_chaos__link_key(a, b), None)):
        return acr_chaos__make_chaosproxystats(d, dr, (p + 1), dl, dd)
    elif (not (b in nodes)):
        if al_truthy(al_map_get_or(dead, b, None)):
            return acr_chaos__make_chaosproxystats(d, dr, p, dl, (dd + 1))
        else:
            return acr_chaos__make_chaosproxystats(d, (dr + 1), p, dl, dd)
    else:
        res = xa_try((lambda : send(nodes.get(b), acr_chaos__make_chaosenvelope(a, b, payload))))
        if al_eq(al_at(res, 0), sym("ok")):
            return acr_chaos__make_chaosproxystats((d + 1), dr, p, dl, dd)
        else:
            return acr_chaos__make_chaosproxystats(d, dr, p, dl, (dd + 1))

# Flush due envelopes before receiving the next control, rechecking partitions and liveness on arrival.
# local
# !caps: (!actors !try)
def acr_chaos__flush(now: int, q: list[AcrChaos__ProxyPending], nodes: dict[str, AcrChaos__ChaosNodePid], dead: dict[str, bool], parts: dict[str, bool], st: AcrChaos__ChaosProxyStats) -> tuple[list[AcrChaos__ProxyPending], AcrChaos__ChaosProxyStats]:
    if ((q is None) or (acr_chaos__proxypending_due_ms(head(q)) > now)):
        return cons(q, st)
    else:
        ev = head(q)
        return acr_chaos__flush(now, tail(q), nodes, dead, parts, acr_chaos__deliver(nodes, dead, parts, st, acr_chaos__proxypending_from(ev), acr_chaos__proxypending_to(ev), acr_chaos__proxypending_payload(ev)))

# Tail-position recv-match loop routes deterministic decisions; live wall-time interleavings are not replayable.
# local
# !caps: (!io !actors !try)
def acr_chaos__proxy_loop(rng: AcrChaos__ChaosRng, cfg: AcrChaos__FaultConfig, nodes: dict[str, AcrChaos__ChaosNodePid], dead: dict[str, bool], parts: dict[str, bool], q: list[AcrChaos__ProxyPending], seq: int, stats: AcrChaos__ChaosProxyStats) -> str:
    drained = acr_chaos__drain_downs(nodes, dead)
    live_nodes = head(drained)
    dead_nodes = tail(drained)
    now = acr_chaos__wall_ms()
    f = acr_chaos__flush(now, q, live_nodes, dead_nodes, parts, stats)
    pending = head(f)
    st = tail(f)
    wait = (
        5000
        if (pending is None)
        else (
            lambda d:
                (1 if (d <= 0) else (5000 if (d > 5000) else d))
        )((acr_chaos__proxypending_due_ms(head(pending)) - now))
    )
    __xar_msg = recv_timeout(wait)  # recv-match
    if __xar_msg is None:
        return acr_chaos__proxy_loop(rng, cfg, live_nodes, dead_nodes, parts, pending, seq, st)
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case [_xa_m0, p, _reason] if (_xa_m0 == sym("down") and al_truthy(pidp(p))):
                next = acr_chaos__evict_dead_keys(map_keys(live_nodes), p, live_nodes, dead_nodes)
                return acr_chaos__proxy_loop(rng, cfg, head(next), tail(next), parts, pending, seq, st)
            case [_xa_m0, _ref, p, _reason] if (_xa_m0 == sym(":down") and al_truthy(pidp(p))):
                next = acr_chaos__evict_dead_keys(map_keys(live_nodes), p, live_nodes, dead_nodes)
                return acr_chaos__proxy_loop(rng, cfg, head(next), tail(next), parts, pending, seq, st)
            case AcrChaos__ProxyRegister(name, target, ref, reply):
                if ((name in live_nodes) and al_equal(live_nodes.get(name), target)):
                    None
                else:
                    monitor(target)
                next = acr_chaos__drain_downs(map_put(live_nodes, name, target), map_del(dead_nodes, name))
                send(reply, acr_chaos__make_chaosproxyack(ref, sym("ok")))
                return acr_chaos__proxy_loop(rng, cfg, head(next), tail(next), parts, pending, seq, st)
            case AcrChaos__ProxyPartition(a, b, ref, reply):
                send(reply, acr_chaos__make_chaosproxyack(ref, sym("ok")))
                return acr_chaos__proxy_loop(rng, cfg, live_nodes, dead_nodes, map_put(map_put(parts, acr_chaos__link_key(a, b), True), acr_chaos__link_key(b, a), True), pending, seq, st)
            case AcrChaos__ProxyPartitionOneway(a, b, ref, reply):
                send(reply, acr_chaos__make_chaosproxyack(ref, sym("ok")))
                return acr_chaos__proxy_loop(rng, cfg, live_nodes, dead_nodes, map_put(parts, acr_chaos__link_key(a, b), True), pending, seq, st)
            case AcrChaos__ProxyHeal(a, b, ref, reply):
                send(reply, acr_chaos__make_chaosproxyack(ref, sym("ok")))
                return acr_chaos__proxy_loop(rng, cfg, live_nodes, dead_nodes, map_del(map_del(parts, acr_chaos__link_key(a, b)), acr_chaos__link_key(b, a)), pending, seq, st)
            case AcrChaos__ProxyHealOneway(a, b, ref, reply):
                send(reply, acr_chaos__make_chaosproxyack(ref, sym("ok")))
                return acr_chaos__proxy_loop(rng, cfg, live_nodes, dead_nodes, map_del(parts, acr_chaos__link_key(a, b)), pending, seq, st)
            case AcrChaos__ProxyStats(ref, reply):
                send(reply, acr_chaos__make_chaosproxystatsreply(ref, st))
                return acr_chaos__proxy_loop(rng, cfg, live_nodes, dead_nodes, parts, pending, seq, st)
            case AcrChaos__ProxyStop(ref, reply):
                send(reply, acr_chaos__make_chaosproxyack(ref, sym("stopped")))
                return sym("stopped")
            case AcrChaos__ProxySend(a, b, payload):
                if al_truthy(al_map_get_or(parts, acr_chaos__link_key(a, b), None)):
                    return acr_chaos__proxy_loop(rng, cfg, live_nodes, dead_nodes, parts, pending, seq, acr_chaos__make_chaosproxystats(
                        acr_chaos__chaosproxystats_delivered(st),
                        acr_chaos__chaosproxystats_dropped(st),
                        (acr_chaos__chaosproxystats_partitioned(st) + 1),
                        acr_chaos__chaosproxystats_delayed(st),
                        acr_chaos__chaosproxystats_dropped_dead(st)
                    ))
                else:
                    dr = acr_chaos__chaos_rng_prob(rng, acr_chaos__faultconfig_drop_pct(cfg))
                    if al_truthy(head(dr)):
                        return acr_chaos__proxy_loop(tail(dr), cfg, live_nodes, dead_nodes, parts, pending, seq, acr_chaos__make_chaosproxystats(
                            acr_chaos__chaosproxystats_delivered(st),
                            (acr_chaos__chaosproxystats_dropped(st) + 1),
                            acr_chaos__chaosproxystats_partitioned(st),
                            acr_chaos__chaosproxystats_delayed(st),
                            acr_chaos__chaosproxystats_dropped_dead(st)
                        ))
                    else:
                        delay = acr_chaos__sample_delay(tail(dr), cfg)
                        if (head(delay) <= 0):
                            return acr_chaos__proxy_loop(tail(delay), cfg, live_nodes, dead_nodes, parts, pending, seq, acr_chaos__deliver(live_nodes, dead_nodes, parts, st, a, b, payload))
                        else:
                            return acr_chaos__proxy_loop(tail(delay), cfg, live_nodes, dead_nodes, parts, acr_chaos__pending_insert(acr_chaos__make_proxypending(
                                acr_chaos__sat_add_nonneg(acr_chaos__wall_ms(), head(delay)),
                                seq,
                                a,
                                b,
                                payload
                            ), pending, None), (seq + 1), acr_chaos__make_chaosproxystats(
                                acr_chaos__chaosproxystats_delivered(st),
                                acr_chaos__chaosproxystats_dropped(st),
                                acr_chaos__chaosproxystats_partitioned(st),
                                (acr_chaos__chaosproxystats_delayed(st) + 1),
                                acr_chaos__chaosproxystats_dropped_dead(st)
                            ))

# Spawn a typed live green-actor proxy. Duplicate probability is simulator-only in this adapter.
# !caps: (!io !actors !try)
def acr_chaos__chaos_proxy_start(seed: int, cfg: AcrChaos__FaultConfig) -> AcrChaos__ChaosProxyPid:
    return spawn(
        (lambda : acr_chaos__proxy_loop(acr_chaos__chaos_rng_new(seed), cfg, {}, {}, {}, None, 0, acr_chaos__make_chaosproxystats(0, 0, 0, 0, 0))),
        None
    )

# Await a correlated control acknowledgement matching both the minted ref and expected status tag.
# local
# !caps: !actors
def acr_chaos__await_ack(ref: int, expected: str) -> bool:
    __xar_msg = recv_timeout(5000)  # recv-match
    if __xar_msg is None:
        return None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrChaos__ChaosProxyAck(r, status) if (al_num_eq(r, ref) and al_eq(status, expected)):
                return True

# Register or replace a typed target; correlates the reply with a fresh monotonic ref.
# !caps: (!io !actors)
def acr_chaos__chaos_proxy_register(proxy: AcrChaos__ChaosProxyPid, name: str, target: AcrChaos__ChaosNodePid) -> bool:
    ref = acr_chaos__fresh_ref()
    send(proxy, AcrChaos__ProxyRegister(name, target, ref, self()))
    return acr_chaos__await_ack(ref, sym("ok"))

# Submit an envelope; true reflects runtime send invocation, not proxy liveness or target receipt.
# !caps: !actors
def acr_chaos__chaos_proxy_send(proxy: AcrChaos__ChaosProxyPid, a: str, b: str, payload: str) -> bool:
    send(proxy, AcrChaos__ProxySend(a, b, payload))
    return True

# Acknowledge installation of a bidirectional live partition using a correlated ref.
# !caps: (!io !actors)
def acr_chaos__chaos_proxy_partition(proxy: AcrChaos__ChaosProxyPid, a: str, b: str) -> bool:
    ref = acr_chaos__fresh_ref()
    send(proxy, AcrChaos__ProxyPartition(a, b, ref, self()))
    return acr_chaos__await_ack(ref, sym("ok"))

# Acknowledge installation of a one-way live partition (a -> b only) using a correlated ref.
# !caps: (!io !actors)
def acr_chaos__chaos_proxy_partition_oneway(proxy: AcrChaos__ChaosProxyPid, a: str, b: str) -> bool:
    ref = acr_chaos__fresh_ref()
    send(proxy, AcrChaos__ProxyPartitionOneway(a, b, ref, self()))
    return acr_chaos__await_ack(ref, sym("ok"))

# Acknowledge healing both directed live links using a correlated ref.
# !caps: (!io !actors)
def acr_chaos__chaos_proxy_heal(proxy: AcrChaos__ChaosProxyPid, a: str, b: str) -> bool:
    ref = acr_chaos__fresh_ref()
    send(proxy, AcrChaos__ProxyHeal(a, b, ref, self()))
    return acr_chaos__await_ack(ref, sym("ok"))

# Acknowledge healing a single directed live link (a -> b only) using a correlated ref.
# !caps: (!io !actors)
def acr_chaos__chaos_proxy_heal_oneway(proxy: AcrChaos__ChaosProxyPid, a: str, b: str) -> bool:
    ref = acr_chaos__fresh_ref()
    send(proxy, AcrChaos__ProxyHealOneway(a, b, ref, self()))
    return acr_chaos__await_ack(ref, sym("ok"))

# Read current counters via correlated ref; negative counters signal a control timeout.
# !caps: (!io !actors)
def acr_chaos__chaos_proxy_stats(proxy: AcrChaos__ChaosProxyPid) -> AcrChaos__ChaosProxyStats:
    ref = acr_chaos__fresh_ref()
    send(proxy, AcrChaos__ProxyStats(ref, self()))
    __xar_msg = recv_timeout(5000)  # recv-match
    if __xar_msg is None:
        return acr_chaos__make_chaosproxystats(-1, -1, -1, -1, -1)
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrChaos__ChaosProxyStatsReply(r, st) if al_num_eq(r, ref):
                return st

# Stop drops outstanding delayed messages and acknowledges loop termination via correlated ref.
# !caps: (!io !actors)
def acr_chaos__chaos_proxy_stop(proxy: AcrChaos__ChaosProxyPid) -> bool:
    ref = acr_chaos__fresh_ref()
    send(proxy, AcrChaos__ProxyStop(ref, self()))
    return acr_chaos__await_ack(ref, sym("stopped"))

