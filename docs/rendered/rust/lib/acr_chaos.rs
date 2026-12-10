// [Alien pure view (rust) | 91 fns, 16 structs | 16 effectful]
// effects: spawn=1
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T> AlienTruthy for [T] { fn is_alien_truthy(&self) -> bool { true } }
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Deterministic concurrency simulation and schedule reduction, with an opt-in live ACR proxy.
/// Pure simulation has no host dependencies. Live routing requires --acr and !actors/!io.
pub mod acr_chaos {
    // export: chaosrng, chaosrng-hi, chaosrng-lo, chaos-rng-splitmix, chaos-rng-new, chaos-rng-next64, chaos-rng-next, chaos-rng-range, chaos-rng-prob, chaos-rng-chance, simtimer, simclock, simtimer-fire-ms, simtimer-seq, simtimer-node, simtimer-tag, simtimer-payload, simclock-next-seq, sim-clock-new, sim-clock-now, sim-clock-pending, sim-clock-schedule, sim-clock-schedule-at, sim-clock-pop, sim-clock-advance, chaos-clock-cancel, faultconfig, simevent, traceentry, simtrace, simworld, checkresult, simevent-deliver-ms, simevent-seq, simevent-kind, simevent-src, simevent-dst, simevent-payload, traceentry-step, traceentry-virtual-ms, traceentry-kind, traceentry-src, traceentry-dst, traceentry-payload, checkresult-ok, checkresult-seed, checkresult-step, checkresult-trace, checkresult-detail, fault-config-default, fault-config-make, sim-world-new, sim-world-now, sim-world-step-count, sim-world-pending, sim-world-trace, sim-world-set-skew, sim-world-node-time, sim-world-send, sim-world-schedule-timer, sim-world-step, chaos-partition, chaos-partition-oneway, chaos-heal, chaos-heal-oneway, chaos-heal-all, chaos-is-partitioned, chaos-crash, chaos-restart, chaos-is-crashed, sim-trace-equal, sim-trace-format, chaos-check-seeds, faultop, faultschedule, shrinkresult, make-faultop, faultop-at-step, faultop-kind, faultop-a, faultop-b, faultop-param, shrinkresult-reproduced, shrinkresult-orig-len, shrinkresult-min-len, shrinkresult-evals, shrinkresult-schedule, chaos-apply-fault, chaos-schedule-step, chaos-shrink, chaosenvelope, make-chaosenvelope, chaosnodepid, chaosproxystats, chaosproxyack, chaosproxystatsreply, chaosproxyreply, chaosproxymsg, chaosproxypid, chaosenvelope-from, chaosenvelope-to, chaosenvelope-payload, chaosproxystats-delivered, chaosproxystats-dropped, chaosproxystats-partitioned, chaosproxystats-delayed, chaosproxystats-dropped-dead, chaos-proxy-start, chaos-proxy-register, chaos-proxy-send, chaos-proxy-partition, chaos-proxy-partition-oneway, chaos-proxy-heal, chaos-proxy-heal-oneway, chaos-proxy-stats, chaos-proxy-stop

    /// SplitMix64 state uses two unsigned 32-bit limbs, avoiding raw-i64 struct range guards.
    pub struct ChaosRng {
        pub hi: i64,
        pub lo: i64,
    }

    pub fn make_chaosrng(hi: i64, lo: i64) -> ChaosRng {
        ChaosRng { hi, lo }
    }

    /// XOR two unsigned 64-bit words, keeping each limb fixnum-safe.
    // local
    fn xor64(a: ChaosRng, b: ChaosRng) -> ChaosRng {
        make_chaosrng((chaosrng_hi(a) ^ chaosrng_hi(b)), (chaosrng_lo(a) ^ chaosrng_lo(b)))
    }

    /// Logical right shift by 1..31 bits across the unsigned limb boundary.
    // local
    fn shr64(a: ChaosRng, n: i64) -> ChaosRng {
        make_chaosrng(
            (chaosrng_hi(a) >> (n & 63)),
            ((chaosrng_lo(a) >> (n & 63)) | (al_wrap((chaosrng_hi(a) << (al_wrap((32 - n)) & 63))) & 4294967295))
        )
    }

    /// Multiply modulo 2^64 using 16-bit schoolbook limbs; intermediates fit in 34 bits.
    // local
    fn mul64(a: ChaosRng, b: ChaosRng) -> ChaosRng {
        let a0 = (chaosrng_lo(a) & 65535);
        let a1 = (chaosrng_lo(a) >> 16);
        let a2 = (chaosrng_hi(a) & 65535);
        let a3 = (chaosrng_hi(a) >> 16);
        let b0 = (chaosrng_lo(b) & 65535);
        let b1 = (chaosrng_lo(b) >> 16);
        let b2 = (chaosrng_hi(b) & 65535);
        let b3 = (chaosrng_hi(b) >> 16);
        let c0 = (a0 * b0);
        let c1 = ((a1 * b0) + (a0 * b1) + (c0 >> 16));
        let c2 = ((a2 * b0) + (a1 * b1) + (a0 * b2) + (c1 >> 16));
        let c3 = ((a3 * b0) + (a2 * b1) + (a1 * b2) + (a0 * b3) + (c2 >> 16));
        make_chaosrng(
            ((c2 & 65535) | al_wrap(((c3 & 65535) << 16))),
            ((c0 & 65535) | al_wrap(((c1 & 65535) << 16)))
        )
    }

    /// Standard SplitMix64 avalanche with the published multipliers and logical shifts.
    // local
    fn mix64(z: ChaosRng) -> ChaosRng {
        let a = mul64(xor64(z, shr64(z, 30)), make_chaosrng(3210233709, 484763065));
        let b = mul64(xor64(a, shr64(a, 27)), make_chaosrng(2496678331, 321982955));
        xor64(b, shr64(b, 31))
    }

    /// Preserve signed seed bits, sign-extending negative guarded Alien i64 seeds into 64-bit state.
    pub fn chaos_rng_new(seed: i64) -> ChaosRng {
        make_chaosrng(((seed >> 32) & 4294967295), (seed & 4294967295))
    }

    /// Add the SplitMix64 Weyl increment with explicit carry and modulo-32-bit limb masking.
    // local
    fn advance64(rng: ChaosRng) -> ChaosRng {
        let lo = (chaosrng_lo(rng) + 2135587861);
        make_chaosrng(((chaosrng_hi(rng) + 2654435769 + (lo >> 32)) & 4294967295), (lo & 4294967295))
    }

    /// Expose the exact first standard unsigned SplitMix64 output as (hi, lo) limbs.
    pub fn chaos_rng_splitmix(seed: i64) -> ChaosRng {
        mix64(advance64(chaos_rng_new(seed)))
    }

    /// Return the exact unsigned 64-bit output limbs plus next state, without losing low output bits.
    pub fn chaos_rng_next64(rng: ChaosRng) -> (ChaosRng, ChaosRng) {
        let s = advance64(rng);
        cons(mix64(s), s)
    }

    /// Advance the full 64-bit stream; return its top 60 bits as a guarded fixnum sample plus next state.
    pub fn chaos_rng_next(rng: ChaosRng) -> (i64, ChaosRng) {
        let p = chaos_rng_next64(rng);
        let out = head(p);
        cons((al_wrap((chaosrng_hi(out) << 28)) | (chaosrng_lo(out) >> 4)), tail(p))
    }

    /// Reject the short modulo tail so bounded fixnum samples are unbiased.
    // local
    fn range_loop(rng: ChaosRng, lo: i64, span: i64, limit: i64) -> (i64, ChaosRng) {
        let p = chaos_rng_next(rng);
        if (head(p) <= limit) {
            cons((lo + al_mod(head(p), span)), tail(p))
        } else {
            range_loop(tail(p), lo, span, limit)
        }
    }

    /// Sample inclusive fixnum bounds; spans exceeding the guarded fixnum maximum fail explicitly.
    pub fn chaos_rng_range(rng: ChaosRng, lo: i64, hi: i64) -> (i64, ChaosRng) {
        if (hi <= lo) {
            cons(lo, rng)
        } else {
            let span = ((hi - lo) + 1);
            if (span > 1152921504606846975) {
                panic!("{}", "chaos-rng-range: span exceeds fixnum maximum");
            } else {
                range_loop(rng, lo, span, ((al_div(1152921504606846976, span) * span) - 1))
            }
        }
    }

    /// Sample a clamped percent probability; endpoints consume no randomness.
    pub fn chaos_rng_prob(rng: ChaosRng, pct: i64) -> (bool, ChaosRng) {
        if (pct <= 0) {
            cons(None, rng)
        } else if (pct >= 100) {
            cons(true, rng)
        } else {
            let p = chaos_rng_range(rng, 0, 99);
            cons((head(p) < pct), tail(p))
        }
    }

    /// Sample a clamped per-thousand probability; endpoints consume no randomness.
    pub fn chaos_rng_chance(rng: ChaosRng, permille: i64) -> (bool, ChaosRng) {
        if (permille <= 0) {
            cons(None, rng)
        } else if (permille >= 1000) {
            cons(true, rng)
        } else {
            let p = chaos_rng_range(rng, 0, 999);
            cons((head(p) < permille), tail(p))
        }
    }

    /// Stable priority timer entry; seq breaks equal-deadline ties in insertion order.
    pub struct SimTimer {
        pub fire_ms: i64,
        pub seq: i64,
        pub node: String,
        pub tag: Symbol,
        pub payload: String,
    }

    pub fn make_simtimer(fire_ms: i64, seq: i64, node: String, tag: Symbol, payload: String) -> SimTimer {
        SimTimer { fire_ms, seq, node, tag, payload }
    }

    /// Immutable monotonic time and sorted timer queue, advancing directly to the next deadline.
    pub struct SimClock {
        pub now_ms: i64,
        pub next_seq: i64,
        pub queue: Vec<SimTimer>,
    }

    pub fn make_simclock(now_ms: i64, next_seq: i64, queue: Vec<SimTimer>) -> SimClock {
        SimClock { now_ms, next_seq, queue }
    }

    /// Restore a scanned reverse prefix without non-tail recursion.
    // local
    fn rev_append<A>(pre: Vec<A>, xs: Vec<A>) -> Vec<A> {
        if pre.is_none() {
            xs
        } else {
            rev_append(tail(pre), cons(head(pre), xs))
        }
    }

    /// Stable priority insertion keeps all timer deadlines ordered.
    // local
    fn timer_insert(item: SimTimer, q: Vec<SimTimer>, acc: Vec<SimTimer>) -> Vec<SimTimer> {
        if q.is_none() {
            rev_append(acc, vec![item])
        } else if (simtimer_fire_ms(item) < simtimer_fire_ms(head(q))) {
            rev_append(acc, cons(item, q))
        } else {
            timer_insert(item, tail(q), cons(head(q), acc))
        }
    }

    /// Add two nonnegative 61-bit fixnums, saturating at i64 max (2^60 - 1) so virtual clocks never overflow.
    // local
    fn sat_add_nonneg(a: i64, b: i64) -> i64 {
        if (b > al_wrap((1152921504606846975 - a))) {
            1152921504606846975
        } else {
            al_wrap((a + b))
        }
    }

    /// Add a nonnegative virtual clock and a signed skew, saturating at i64 max without BigInt promotion.
    // local
    fn sat_add_signed(a: i64, b: i64) -> i64 {
        if (b >= 0) {
            sat_add_nonneg(a, b)
        } else {
            al_wrap((a + b))
        }
    }

    /// Start at a nonnegative virtual millisecond timestamp.
    pub fn sim_clock_new(start: i64) -> SimClock {
        make_simclock((if (start < 0) { 0 } else { start }), 0, None)
    }

    /// Expose the monotonic timestamp, not wall time.
    pub fn sim_clock_now(clk: SimClock) -> i64 {
        simclock_now_ms(clk)
    }

    /// Count queued timers, including deadlines already passed by explicit advance.
    pub fn sim_clock_pending(clk: SimClock) -> i64 {
        simclock_queue(clk).len()
    }

    /// Clamp past deadlines to now and preserve FIFO order for ties.
    pub fn sim_clock_schedule_at(clk: SimClock, at_ms: i64, node: String, tag: Symbol, payload: String) -> SimClock {
        let now = simclock_now_ms(clk);
        let fire = (if (at_ms < now) { now } else { at_ms });
        let seq = simclock_next_seq(clk);
        make_simclock(
            now,
            (seq + 1),
            timer_insert(make_simtimer(fire, seq, node, tag, payload), simclock_queue(clk), None)
        )
    }

    /// Schedule relative to now; negative delays are immediate and huge delays saturate at i64 max.
    pub fn sim_clock_schedule(clk: SimClock, delay: i64, node: String, tag: Symbol, payload: String) -> SimClock {
        sim_clock_schedule_at(clk, sat_add_nonneg(sim_clock_now(clk), (if (delay < 0) { 0 } else { delay })), node, tag, payload)
    }

    /// Pop one timer and jump to its deadline; empty queues return nil without changing time.
    pub fn sim_clock_pop(clk: SimClock) -> (Option<SimTimer>, SimClock) {
        let q = simclock_queue(clk);
        if q.is_none() {
            cons(None, clk)
        } else {
            let fire = simtimer_fire_ms(head(q));
            let now = sim_clock_now(clk);
            cons(
                head(q),
                make_simclock((if (fire > now) { fire } else { now }), simclock_next_seq(clk), tail(q))
            )
        }
    }

    /// Tail-recursively remove all timers matching seq while preserving deadline order.
    // local
    fn timer_remove_seq(seq: i64, q: Vec<SimTimer>, acc: Vec<SimTimer>) -> Vec<SimTimer> {
        if q.is_none() {
            reverse(acc)
        } else if (simtimer_seq(head(q)) == seq) {
            timer_remove_seq(seq, tail(q), acc)
        } else {
            timer_remove_seq(seq, tail(q), cons(head(q), acc))
        }
    }

    /// Cancel exactly the timer identity returned by simtimer-seq; unknown identities leave the clock unchanged.
    pub fn chaos_clock_cancel(clk: SimClock, seq: i64) -> SimClock {
        make_simclock(
            simclock_now_ms(clk),
            simclock_next_seq(clk),
            timer_remove_seq(seq, simclock_queue(clk), None)
        )
    }

    /// Advance monotonically without discarding overdue timers, saturating at i64 max.
    pub fn sim_clock_advance(clk: SimClock, delta: i64) -> SimClock {
        make_simclock(
            sat_add_nonneg(sim_clock_now(clk), (if (delta < 0) { 0 } else { delta })),
            simclock_next_seq(clk),
            simclock_queue(clk)
        )
    }

    /// Percent probabilities and inclusive latency bounds; reorder adds extra latency.
    pub struct FaultConfig {
        pub drop_pct: i64,
        pub dup_pct: i64,
        pub min_delay_ms: i64,
        pub max_delay_ms: i64,
        pub reorder_pct: i64,
    }

    pub fn make_faultconfig(drop_pct: i64, dup_pct: i64, min_delay_ms: i64, max_delay_ms: i64, reorder_pct: i64) -> FaultConfig {
        FaultConfig { drop_pct, dup_pct, min_delay_ms, max_delay_ms, reorder_pct }
    }

    /// Virtual event identity survives delays and determines FIFO ties.
    pub struct SimEvent {
        pub deliver_ms: i64,
        pub seq: i64,
        pub kind: Symbol,
        pub src: String,
        pub dst: String,
        pub payload: String,
    }

    pub fn make_simevent(deliver_ms: i64, seq: i64, kind: Symbol, src: String, dst: String, payload: String) -> SimEvent {
        SimEvent { deliver_ms, seq, kind, src, dst, payload }
    }

    /// Dispatches preserve exact application payload bytes; fault records serialize their control arguments.
    pub struct TraceEntry {
        pub step: i64,
        pub virtual_ms: i64,
        pub kind: Symbol,
        pub src: String,
        pub dst: String,
        pub payload: String,
    }

    pub fn make_traceentry(step: i64, virtual_ms: i64, kind: Symbol, src: String, dst: String, payload: String) -> TraceEntry {
        TraceEntry { step, virtual_ms, kind, src, dst, payload }
    }

    /// Chronological public trace, stored reversed inside worlds for O(1) recording.
    pub type SimTrace = Vec<TraceEntry>;

    /// Persistent complete simulator state. No map iteration or host entropy influences dispatch.
    pub struct SimWorld {
        pub now_ms: i64,
        pub step: i64,
        pub next_seq: i64,
        pub rng: ChaosRng,
        pub cfg: FaultConfig,
        pub queue: Vec<SimEvent>,
        pub partitions: HashMap<String, bool>,
        pub crashed: HashMap<String, bool>,
        pub clock_skew: HashMap<String, i64>,
        pub trace_rev: SimTrace,
    }

    pub fn make_simworld(now_ms: i64, step: i64, next_seq: i64, rng: ChaosRng, cfg: FaultConfig, queue: Vec<SimEvent>, partitions: HashMap<String, bool>, crashed: HashMap<String, bool>, clock_skew: HashMap<String, i64>, trace_rev: SimTrace) -> SimWorld {
        SimWorld { now_ms, step, next_seq, rng, cfg, queue, partitions, crashed, clock_skew, trace_rev }
    }

    /// Exact first failure, or ok with sentinel seed -1 when every checked run passes.
    pub struct CheckResult {
        pub ok: bool,
        pub seed: i64,
        pub step: i64,
        pub trace: SimTrace,
        pub detail: String,
    }

    pub fn make_checkresult(ok: bool, seed: i64, step: i64, trace: SimTrace, detail: String) -> CheckResult {
        CheckResult { ok, seed, step, trace, detail }
    }

    /// Length framing avoids link collisions when node names themselves contain arrows or delimiters.
    // local
    fn link_key(a: String, b: String) -> String {
        concat(a.len().to_string(), ":", a, b)
    }

    /// Clamp percent parameters at their public boundary.
    // local
    fn pct(x: i64) -> i64 {
        if (x < 0) {
            0
        } else if (x > 100) {
            100
        } else {
            x
        }
    }

    /// Fault-free fixed one-millisecond transport.
    pub fn fault_config_default() -> FaultConfig {
        make_faultconfig(0, 0, 1, 1, 0)
    }

    /// Canonicalize public probabilities and negative/reversed latency bounds.
    pub fn fault_config_make(drop: i64, dup: i64, min_ms: i64, max_ms: i64, reorder: i64) -> FaultConfig {
        let lo = (if (min_ms < 0) { 0 } else { min_ms });
        make_faultconfig(pct(drop), pct(dup), lo, (if (max_ms < lo) { lo } else { max_ms }), pct(reorder))
    }

    /// Seed a fresh persistent network without external entropy.
    pub fn sim_world_new(seed: i64, cfg: FaultConfig) -> SimWorld {
        make_simworld(0, 0, 0, chaos_rng_new(seed), cfg, None, Map::new(), Map::new(), Map::new(), None)
    }

    /// Expose global virtual time, unaffected by node skew.
    pub fn sim_world_now(w: SimWorld) -> i64 {
        simworld_now_ms(w)
    }

    /// Count dispatched queue entries, including blocked arrivals.
    pub fn sim_world_step_count(w: SimWorld) -> i64 {
        simworld_step(w)
    }

    /// Count queued messages and timers.
    pub fn sim_world_pending(w: SimWorld) -> i64 {
        simworld_queue(w).len()
    }

    /// Return chronological immutable records.
    pub fn sim_world_trace(w: SimWorld) -> SimTrace {
        reverse(simworld_trace_rev(w))
    }

    /// Copy a named world with only the specified (:field expression) overrides.
    // macro
    pub fn chaos_world_with(w: Val, changes: Val) -> Val {
        let field = (|key, keep| {
            let change = assoc(key, changes);
            if al_truthy(&(change)) {
                head(tail(change))
            } else {
                keep
            }
        });
        vec![
            sym("make-simworld"),
            field(sym(":now-ms"), vec![sym("simworld-now-ms"), w]),
            field(sym(":step"), vec![sym("simworld-step"), w]),
            field(sym(":next-seq"), vec![sym("simworld-next-seq"), w]),
            field(sym(":rng"), vec![sym("simworld-rng"), w]),
            field(sym(":cfg"), vec![sym("simworld-cfg"), w]),
            field(sym(":queue"), vec![sym("simworld-queue"), w]),
            field(sym(":partitions"), vec![sym("simworld-partitions"), w]),
            field(sym(":crashed"), vec![sym("simworld-crashed"), w]),
            field(sym(":clock-skew"), vec![sym("simworld-clock-skew"), w]),
            field(sym(":trace-rev"), vec![sym("simworld-trace-rev"), w])
        ]
    }

    /// Record control faults and dispatches without advancing the dispatch step.
    // local
    fn record(w: SimWorld, kind: Symbol, a: String, b: String, payload: String) -> SimWorld {
        chaos_world_with(w, _trace_rev(
            cons(
                make_traceentry(simworld_step(w), simworld_now_ms(w), kind, a, b, payload),
                simworld_trace_rev(w)
            )
        ))
    }

    /// Replace network partitions while retaining every other world component.
    // local
    fn set_parts(w: SimWorld, parts: HashMap<String, bool>) -> SimWorld {
        chaos_world_with(w, _partitions(parts))
    }

    /// Set and trace local skew; it never changes the global scheduler's monotonic ordering.
    pub fn sim_world_set_skew(w: SimWorld, node: String, skew: i64) -> SimWorld {
        record(chaos_world_with(w, _clock_skew(map_put(simworld_clock_skew(w), node, skew))), sym("skew"), node, node, skew.to_string())
    }

    /// Local perceived time may be negative; positive overflow saturates at i64 max.
    pub fn sim_world_node_time(w: SimWorld, node: String) -> i64 {
        sat_add_signed(sim_world_now(w), al_map_get_or(simworld_clock_skew(w), node, 0))
    }

    /// Block a directed link, without blocking reverse traffic.
    pub fn chaos_partition_oneway(w: SimWorld, a: String, b: String) -> SimWorld {
        record(set_parts(w, map_put(simworld_partitions(w), link_key(a, b), true)), sym("partition-oneway"), a, b, "")
    }

    /// Block both directed links atomically.
    pub fn chaos_partition(w: SimWorld, a: String, b: String) -> SimWorld {
        record(set_parts(w, map_put(map_put(simworld_partitions(w), link_key(a, b), true), link_key(b, a), true)), sym("partition"), a, b, "")
    }

    /// Heal only the selected direction, retaining reverse-link isolation.
    pub fn chaos_heal_oneway(w: SimWorld, a: String, b: String) -> SimWorld {
        record(set_parts(w, map_del(simworld_partitions(w), link_key(a, b))), sym("heal-oneway"), a, b, "")
    }

    /// Heal both directed links without affecting unrelated partitions.
    pub fn chaos_heal(w: SimWorld, a: String, b: String) -> SimWorld {
        record(set_parts(w, map_del(map_del(simworld_partitions(w), link_key(a, b)), link_key(b, a))), sym("heal"), a, b, "")
    }

    /// Heal every link explicitly, recording the transition.
    pub fn chaos_heal_all(w: SimWorld) -> SimWorld {
        record(set_parts(w, Map::new()), sym("heal-all"), "", "", "")
    }

    /// Query a directed partition using a collision-free key.
    pub fn chaos_is_partitioned(w: SimWorld, a: String, b: String) -> bool {
        al_map_get_or(simworld_partitions(w), link_key(a, b), None)
    }

    /// Tail-recursively purge all pending timers destined for a crashed node.
    // local
    fn purge_node_timers(node: String, q: Vec<SimEvent>, acc: Vec<SimEvent>) -> Vec<SimEvent> {
        if q.is_none() {
            reverse(acc)
        } else if (al_eq(simevent_kind(head(q)), sym("timer")) && (simevent_dst(head(q)) == node)) {
            purge_node_timers(node, tail(q), acc)
        } else {
            purge_node_timers(node, tail(q), cons(head(q), acc))
        }
    }

    /// Purge volatile timers on crash and queue lifecycle notifications for the workload callback.
    // local
    fn node_status(w: SimWorld, node: String, down: bool) -> SimWorld {
        let q = if al_truthy(&(down)) {
            purge_node_timers(node, simworld_queue(w), None)
        } else {
            simworld_queue(w)
        };
        let seq = simworld_next_seq(w);
        let kind = (if al_truthy(&(down)) { sym("crash") } else { sym("restart") });
        record(chaos_world_with(w, _next_seq((seq + 1)), _queue(event_insert(make_simevent(sim_world_now(w), seq, kind, node, node, ""), q, None)), _crashed(map_put(simworld_crashed(w), node, down))), kind, node, node, "")
    }

    /// Crash purges this node's timers; in-flight packets to other nodes retain their transport semantics.
    pub fn chaos_crash(w: SimWorld, node: String) -> SimWorld {
        node_status(w, node, true)
    }

    /// Restart notifies the workload to initialize fresh volatile state, without resurrecting old timers.
    pub fn chaos_restart(w: SimWorld, node: String) -> SimWorld {
        node_status(w, node, None)
    }

    /// Query virtual liveness.
    pub fn chaos_is_crashed(w: SimWorld, node: String) -> bool {
        al_map_get_or(simworld_crashed(w), node, None)
    }

    /// Compare priority by deadline and immutable event sequence.
    // local
    fn event_before(a: SimEvent, b: SimEvent) -> bool {
        (
            (simevent_deliver_ms(a) < simevent_deliver_ms(b)) ||
            ((simevent_deliver_ms(a) == simevent_deliver_ms(b)) && (simevent_seq(a) < simevent_seq(b)))
        )
    }

    /// Stable sorted insertion supports jitter, duplicates, and explicit queue delay faults.
    // local
    fn event_insert(ev: SimEvent, q: Vec<SimEvent>, acc: Vec<SimEvent>) -> Vec<SimEvent> {
        if q.is_none() {
            rev_append(acc, vec![ev])
        } else if al_truthy(&(event_before(ev, head(q)))) {
            rev_append(acc, cons(ev, q))
        } else {
            event_insert(ev, tail(q), cons(head(q), acc))
        }
    }

    /// Replace queue, RNG, and next sequence together after scheduling.
    // local
    fn set_queue(w: SimWorld, q: Vec<SimEvent>, rng: ChaosRng, seq: i64) -> SimWorld {
        chaos_world_with(w, _next_seq(seq), _rng(rng), _queue(q))
    }

    /// Sample transport jitter; reorder extends a subset of deadlines by up to four jitter spans,
    /// clamping span products and sums to 61-bit i64 max so extreme FaultConfigs never overflow.
    // local
    fn sample_delay(rng: ChaosRng, cfg: FaultConfig) -> (i64, ChaosRng) {
        let lo = faultconfig_min_delay_ms(cfg);
        let hi0 = faultconfig_max_delay_ms(cfg);
        let hi = (if (al_wrap((hi0 - lo)) >= 1152921504606846975) { al_wrap((hi0 - 1)) } else { hi0 });
        let p = chaos_rng_range(rng, lo, hi);
        let r = chaos_rng_prob(tail(p), faultconfig_reorder_pct(cfg));
        if al_truthy(&(head(r))) {
            let span = al_wrap((al_wrap((hi - lo)) + 1));
            let extra_hi = (if (span > 288230376151711743) { 1152921504606846975 } else { al_wrap((span * 4)) });
            let extra = chaos_rng_range(tail(r), span, extra_hi);
            cons(sat_add_nonneg(head(p), head(extra)), tail(extra))
        } else {
            cons(head(p), tail(r))
        }
    }

    /// Queue a transport message or timer with a clamped deadline and a fresh sequence number.
    // local
    fn enqueue_event(w: SimWorld, kind: Symbol, a: String, b: String, payload: String, delay: i64, rng: ChaosRng) -> SimWorld {
        let seq = simworld_next_seq(w);
        let due = sat_add_nonneg(sim_world_now(w), (if (delay < 0) { 0 } else { delay }));
        let ev = make_simevent(due, seq, kind, a, b, payload);
        set_queue(w, event_insert(ev, simworld_queue(w), None), rng, (seq + 1))
    }

    /// Apply send-time faults and independently jitter duplicates; blocked sends are traced and consume no RNG draws.
    pub fn sim_world_send(w: SimWorld, a: String, b: String, payload: String) -> SimWorld {
        if (al_truthy(&(chaos_is_crashed(w, a))) ||
            al_truthy(&(chaos_is_crashed(w, b))) ||
            al_truthy(&(chaos_is_partitioned(w, a, b)))) {
            record(w, sym("drop"), a, b, payload)
        } else {
            let cfg = simworld_cfg(w);
            let drop = chaos_rng_prob(simworld_rng(w), faultconfig_drop_pct(cfg));
            if al_truthy(&(head(drop))) {
                record(set_queue(w, simworld_queue(w), tail(drop), simworld_next_seq(w)), sym("drop"), a, b, payload)
            } else {
                let delay = sample_delay(tail(drop), cfg);
                let dup = chaos_rng_prob(tail(delay), faultconfig_dup_pct(cfg));
                let w1 = enqueue_event(w, sym("msg"), a, b, payload, head(delay), tail(dup));
                if al_truthy(&(head(dup))) {
                    let d2 = sample_delay(tail(dup), cfg);
                    record(enqueue_event(w1, sym("msg"), a, b, payload, head(d2), tail(d2)), sym("dup"), a, b, payload)
                } else {
                    w1
                }
            }
        }
    }

    /// Node timers bypass partitions; attempts to schedule while crashed are dropped immediately.
    pub fn sim_world_schedule_timer(w: SimWorld, delay: i64, node: String, payload: String) -> SimWorld {
        if al_truthy(&(chaos_is_crashed(w, node))) {
            record(w, sym("drop"), node, node, payload)
        } else {
            enqueue_event(w, sym("timer"), node, node, payload, delay, simworld_rng(w))
        }
    }

    /// Dispatch exactly one queue entry. nil means empty OR blocked; callers inspect pending count to continue.
    pub fn sim_world_step(w: SimWorld) -> (Option<SimEvent>, SimWorld) {
        let q = simworld_queue(w);
        if q.is_none() {
            cons(None, w)
        } else {
            let ev = head(q);
            let at_ms = simevent_deliver_ms(ev);
            let now = sim_world_now(w);
            let w1 = chaos_world_with(w, _now_ms((if (at_ms > now) { at_ms } else { now })), _step((simworld_step(w) + 1)), _queue(tail(q)));
            let blocked = if (!(al_eq(simevent_kind(ev), sym("crash")) || al_eq(simevent_kind(ev), sym("restart")))) {
                al_or(
                    chaos_is_crashed(w, simevent_dst(ev)),
                    || if al_eq(simevent_kind(ev), sym("msg")) {
                        chaos_is_partitioned(w, simevent_src(ev), simevent_dst(ev))
                    } else {
                        None
                    }
                )
            } else {
                None
            };
            cons(
                (if al_truthy(&(blocked)) { None } else { ev }),
                record(w1, (if al_truthy(&(blocked)) { sym("drop") } else { simevent_kind(ev) }), simevent_src(ev), simevent_dst(ev), simevent_payload(ev))
            )
        }
    }

    /// Compare all record fields, including payload bytes and fault transitions.
    pub fn sim_trace_equal(a: SimTrace, b: SimTrace) -> bool {
        (a == b)
    }

    /// Canonical S-expression serialization is unambiguous even for newlines, arrows, and quotes in payloads.
    pub fn sim_trace_format(tr: SimTrace) -> String {
        tr.to_string()
    }

    /// Check initial state and every dispatch, bounding dropped arrivals as well as delivered events.
    // local
    fn run_seed<S>(seed: i64, rem: i64, state: S, w: SimWorld, step_fn: impl Fn(SimEvent, S, SimWorld) -> (S, SimWorld), inv: impl Fn(S, SimWorld) -> Option<String>) -> Option<CheckResult> {
        let err = inv(state, w);
        if (!err.is_none()) {
            make_checkresult(None, seed, simworld_step(w), sim_world_trace(w), err)
        } else if ((rem <= 0) || (sim_world_pending(w) == 0)) {
            None
        } else {
            let p = sim_world_step(w);
            let ev = head(p);
            let w1 = tail(p);
            if ev.is_none() {
                run_seed(seed, (rem - 1), state, w1, step_fn, inv)
            } else {
                let res = step_fn(ev, state, w1);
                run_seed(seed, (rem - 1), head(res), tail(res), step_fn, inv)
            }
        }
    }

    /// Stop at the first failing seed and retain its exact diagnostic and trace.
    // local
    fn seeds_loop<S>(seed: i64, n: i64, steps: i64, cfg: FaultConfig, init: impl Fn(i64, SimWorld) -> (S, SimWorld), step_fn: impl Fn(SimEvent, S, SimWorld) -> (S, SimWorld), inv: impl Fn(S, SimWorld) -> Option<String>) -> CheckResult {
        if (n <= 0) {
            make_checkresult(true, -1, 0, None, "")
        } else {
            let p = init(seed, sim_world_new(seed, cfg));
            let fail = run_seed(seed, steps, head(p), tail(p), step_fn, inv);
            let next_seed = (if (seed == 1152921504606846975) { -1152921504606846976 } else { al_wrap((seed + 1)) });
            if fail.is_none() {
                seeds_loop(next_seed, (n - 1), steps, cfg, init, step_fn, inv)
            } else {
                fail
            }
        }
    }

    /// Workload transitions and invariant are pure callbacks; nil diagnostic means invariant holds.
    pub fn chaos_check_seeds<S>(seed: i64, n: i64, steps: i64, cfg: FaultConfig, init: impl Fn(i64, SimWorld) -> (S, SimWorld), step_fn: impl Fn(SimEvent, S, SimWorld) -> (S, SimWorld), inv: impl Fn(S, SimWorld) -> Option<String>) -> CheckResult {
        seeds_loop(seed, n, steps, cfg, init, step_fn, inv)
    }

    /// Faults apply before dispatch at-step; delay/drop select queued messages by directed link.
    pub struct FaultOp {
        pub at_step: i64,
        pub kind: Symbol,
        pub a: String,
        pub b: String,
        pub param: i64,
    }

    pub fn make_faultop(at_step: i64, kind: Symbol, a: String, b: String, param: i64) -> FaultOp {
        FaultOp { at_step, kind, a, b, param }
    }

    /// Replay schedules use nonnegative nondecreasing dispatch indexes, not stable event identities.
    pub type FaultSchedule = Vec<FaultOp>;

    /// Shrinker result reports reproduction and predicate evaluations, never claiming global minimality.
    pub struct ShrinkResult {
        pub reproduced: bool,
        pub orig_len: i64,
        pub min_len: i64,
        pub evals: i64,
        pub schedule: FaultSchedule,
    }

    pub fn make_shrinkresult(reproduced: bool, orig_len: i64, min_len: i64, evals: i64, schedule: FaultSchedule) -> ShrinkResult {
        ShrinkResult { reproduced, orig_len, min_len, evals, schedule }
    }

    /// Rebuild a sorted event queue after delaying or dropping every queued message on a directed link.
    // local
    fn fault_queue(q: Vec<SimEvent>, op: FaultOp, out: Vec<SimEvent>) -> Vec<SimEvent> {
        if q.is_none() {
            out
        } else {
            let ev = head(q);
            let hit = (
                al_eq(simevent_kind(ev), sym("msg")) &&
                ((simevent_src(ev) == faultop_a(op)) && (simevent_dst(ev) == faultop_b(op)))
            );
            if (al_truthy(&(hit)) && al_eq(faultop_kind(op), sym("drop"))) {
                fault_queue(tail(q), op, out)
            } else if (al_truthy(&(hit)) && al_eq(faultop_kind(op), sym("delay"))) {
                let d = faultop_param(op);
                fault_queue(tail(q), op, event_insert(make_simevent(
                    sat_add_nonneg(simevent_deliver_ms(ev), (if (d < 0) { 0 } else { d })),
                    simevent_seq(ev),
                    simevent_kind(ev),
                    simevent_src(ev),
                    simevent_dst(ev),
                    simevent_payload(ev)
                ), out, None))
            } else {
                fault_queue(tail(q), op, event_insert(ev, out, None))
            }
        }
    }

    /// Apply one explicit injection now; schedule timing belongs to chaos-schedule-step, not this primitive.
    pub fn chaos_apply_fault(w: SimWorld, op: FaultOp) -> SimWorld {
        let k = faultop_kind(op);
        let a = faultop_a(op);
        let b = faultop_b(op);
        let p = faultop_param(op);
        if al_eq(k, sym("partition")) {
            chaos_partition(w, a, b)
        } else if al_eq(k, sym("partition-oneway")) {
            chaos_partition_oneway(w, a, b)
        } else if al_eq(k, sym("heal-oneway")) {
            chaos_heal_oneway(w, a, b)
        } else if al_eq(k, sym("heal")) {
            chaos_heal(w, a, b)
        } else if al_eq(k, sym("heal-all")) {
            chaos_heal_all(w)
        } else if al_eq(k, sym("crash")) {
            chaos_crash(w, a)
        } else if al_eq(k, sym("restart")) {
            chaos_restart(w, a)
        } else if al_eq(k, sym("skew")) {
            sim_world_set_skew(w, a, p)
        } else if al_eq(k, sym("inject")) {
            record(sim_world_schedule_timer(w, p, a, b), sym("inject"), a, a, (vec![p, b]).to_string())
        } else if (al_eq(k, sym("drop")) || al_eq(k, sym("delay"))) {
            record(set_queue(w, fault_queue(simworld_queue(w), op, None), simworld_rng(w), simworld_next_seq(w)), k, a, b, p.to_string())
        } else {
            panic!("{}", concat("chaos-apply-fault: unknown kind ", k.to_string()));
        }
    }

    /// Reject malformed ordering rather than silently re-timing a fault hidden behind a later index.
    // local
    fn validate_schedule(sched: FaultSchedule, previous: i64) -> bool {
        if sched.is_none() {
            true
        } else {
            let at_step = faultop_at_step(head(sched));
            if (at_step < previous) {
                panic!("{}", "chaos schedule: indexes must be nonnegative and nondecreasing");
            } else {
                validate_schedule(tail(sched), at_step)
            }
        }
    }

    /// Apply the validated due prefix, preserving order for equal dispatch indexes.
    // local
    fn apply_due(w: SimWorld, sched: FaultSchedule) -> (FaultSchedule, SimWorld) {
        if (sched.is_none() || (faultop_at_step(head(sched)) > simworld_step(w))) {
            cons(sched, w)
        } else {
            apply_due(chaos_apply_fault(w, head(sched)), tail(sched))
        }
    }

    /// Apply all due faults without dispatching; retained indexes refer to the reduced run's dispatch count.
    pub fn chaos_schedule_step(w: SimWorld, sched: FaultSchedule) -> (FaultSchedule, SimWorld) {
        validate_schedule(sched, 0);
        apply_due(w, sched)
    }

    /// Remove a contiguous list interval without changing retained fault dispatch indexes.
    // local
    fn remove_range(xs: FaultSchedule, lo: i64, hi: i64, idx: i64, acc: FaultSchedule) -> FaultSchedule {
        if xs.is_none() {
            reverse(acc)
        } else {
            remove_range(tail(xs), lo, hi, (idx + 1), (if ((idx >= lo) && (idx < hi)) { acc } else { cons(head(xs), acc) }))
        }
    }

    /// Extract a contiguous chunk for the subset phase of ddmin.
    // local
    fn take_range(xs: FaultSchedule, lo: i64, hi: i64, idx: i64, acc: FaultSchedule) -> FaultSchedule {
        if (xs.is_none() || (idx >= hi)) {
            reverse(acc)
        } else {
            take_range(tail(xs), lo, hi, (idx + 1), (if (idx >= lo) { cons(head(xs), acc) } else { acc }))
        }
    }

    /// Test subsets then complements; nil is only a miss because empty failure is checked before ddmin.
    // local
    fn try_chunks(xs: FaultSchedule, n: i64, idx: i64, subset: bool, evals: i64, pred: impl Fn(FaultSchedule) -> bool) -> (Option<FaultSchedule>, i64) {
        if (idx >= n) {
            cons(None, evals)
        } else {
            let total = xs.len();
            let lo = al_div((total * idx), n);
            let hi = al_div((total * (idx + 1)), n);
            let cand = if al_truthy(&(subset)) {
                take_range(xs, lo, hi, 0, None)
            } else {
                remove_range(xs, lo, hi, 0, None)
            };
            if al_truthy(&(pred(cand))) {
                cons(cand, (evals + 1))
            } else {
                try_chunks(xs, n, (idx + 1), subset, (evals + 1), pred)
            }
        }
    }

    /// Refine binary partitions until every single deletion is tested on the final failing sequence.
    // local
    fn ddmin(xs: FaultSchedule, n: i64, orig: i64, evals: i64, pred: impl Fn(FaultSchedule) -> bool) -> ShrinkResult {
        let total = xs.len();
        if (total <= 1) {
            make_shrinkresult(true, orig, total, evals, xs)
        } else {
            let gran = (if (n > total) { total } else { n });
            let sub = try_chunks(xs, gran, 0, true, evals, pred);
            if (!head(sub).is_none()) {
                ddmin(head(sub), 2, orig, tail(sub), pred)
            } else {
                let comp = if (gran == 2) {
                    cons(None, tail(sub))
                } else {
                    try_chunks(xs, gran, 0, None, tail(sub), pred)
                };
                if (!head(comp).is_none()) {
                    ddmin(head(comp), (if (gran > 2) { (gran - 1) } else { 2 }), orig, tail(comp), pred)
                } else if (gran < total) {
                    ddmin(xs, (gran * 2), orig, tail(comp), pred)
                } else {
                    make_shrinkresult(true, orig, total, tail(comp), xs)
                }
            }
        }
    }

    /// The pure predicate must identify the SAME violation, not just any failure. Result is 1-minimal.
    pub fn chaos_shrink(sched: FaultSchedule, pred: impl Fn(FaultSchedule) -> bool) -> ShrinkResult {
        validate_schedule(sched, 0);
        let orig = sched.len();
        if (!al_truthy(&(pred(sched)))) {
            make_shrinkresult(None, orig, orig, 1, sched)
        } else if sched.is_none() {
            make_shrinkresult(true, 0, 0, 1, None)
        } else if al_truthy(&(pred(None))) {
            make_shrinkresult(true, orig, 0, 2, None)
        } else {
            ddmin(sched, 2, orig, 2, pred)
        }
    }

    /// Routed application envelope shared by all registered actors.
    pub struct ChaosEnvelope {
        pub from: String,
        pub to: String,
        pub payload: String,
    }

    pub fn make_chaosenvelope(from: String, to: String, payload: String) -> ChaosEnvelope {
        ChaosEnvelope { from, to, payload }
    }

    /// Wave-T9A typed target mailbox, never an erased pid.
    pub type ChaosNodePid = Pid<ChaosEnvelope>;

    /// Live routing counters count attempted delivery, drops, partition blocks, delayed sends, and dead targets.
    pub struct ChaosProxyStats {
        pub delivered: i64,
        pub dropped: i64,
        pub partitioned: i64,
        pub delayed: i64,
        pub dropped_dead: i64,
    }

    pub fn make_chaosproxystats(delivered: i64, dropped: i64, partitioned: i64, delayed: i64, dropped_dead: i64) -> ChaosProxyStats {
        ChaosProxyStats { delivered, dropped, partitioned, delayed, dropped_dead }
    }

    /// Correlated control acknowledgement carrying the caller's request ref and status tag.
    pub struct ChaosProxyAck {
        pub ref_: i64,
        pub status: Symbol,
    }

    pub fn make_chaosproxyack(ref_: i64, status: Symbol) -> ChaosProxyAck {
        ChaosProxyAck { ref_, status }
    }

    /// Correlated stats response carrying the caller's request ref and counter snapshot.
    pub struct ChaosProxyStatsReply {
        pub ref_: i64,
        pub stats: ChaosProxyStats,
    }

    pub fn make_chaosproxystatsreply(ref_: i64, stats: ChaosProxyStats) -> ChaosProxyStatsReply {
        ChaosProxyStatsReply { ref_, stats }
    }

    /// Control response mailbox is separate from the target application mailbox.
    pub type ChaosProxyReply = AlienVal<(ChaosProxyAck, ChaosProxyStatsReply)>;

    /// Typed live proxy protocol; serialized controls form barriers for earlier sends from the same caller.
    #[derive(Debug, Clone, PartialEq)]
    pub enum ChaosProxyMsg {
        ProxyRegister(String, ChaosNodePid, i64, Pid<ChaosProxyReply>),
        ProxySend(String, String, String),
        ProxyPartition(String, String, i64, Pid<ChaosProxyReply>),
        ProxyPartitionOneway(String, String, i64, Pid<ChaosProxyReply>),
        ProxyHeal(String, String, i64, Pid<ChaosProxyReply>),
        ProxyHealOneway(String, String, i64, Pid<ChaosProxyReply>),
        ProxyStats(i64, Pid<ChaosProxyReply>),
        ProxyStop(i64, Pid<ChaosProxyReply>),
    }

    /// Typed proxy actor mailbox.
    pub type ChaosProxyPid = Pid<ChaosProxyMsg>;

    /// Pending live envelope priority; wall deadlines are not a deterministic replay guarantee.
    pub struct ProxyPending {
        pub due_ms: i64,
        pub seq: i64,
        pub from: String,
        pub to: String,
        pub payload: String,
    }

    pub fn make_proxypending(due_ms: i64, seq: i64, from: String, to: String, payload: String) -> ProxyPending {
        ProxyPending { due_ms, seq, from, to, payload }
    }

    /// Isolate host time at the live adapter boundary.
    // local
    // !caps: !io
    fn wall_ms() -> i64 {
        al_div(sys_time_ns(), 1000000)
    }

    /// Mint a monotonic positive fixnum correlation token for synchronous proxy controls.
    // local
    // !caps: !io
    fn fresh_ref() -> i64 {
        let v = (sys_time_ns() & 1152921504606846975);
        if (v == 0) {
            1
        } else {
            v
        }
    }

    /// Stable deadline insertion for seeded delays.
    // local
    fn pending_insert(ev: ProxyPending, q: Vec<ProxyPending>, acc: Vec<ProxyPending>) -> Vec<ProxyPending> {
        if q.is_none() {
            rev_append(acc, vec![ev])
        } else if (proxypending_due_ms(ev) < proxypending_due_ms(head(q))) {
            rev_append(acc, cons(ev, q))
        } else {
            pending_insert(ev, tail(q), cons(head(q), acc))
        }
    }

    /// Evict every node alias pointing to a dead pid and mark those names as dead.
    // local
    fn evict_dead_keys<M>(ks: Vec<String>, dead_pid: Pid<M>, nodes: HashMap<String, ChaosNodePid>, dead: HashMap<String, bool>) -> (HashMap<String, ChaosNodePid>, HashMap<String, bool>) {
        if ks.is_none() {
            cons(nodes, dead)
        } else {
            let k = head(ks);
            if (nodes.get(k) == dead_pid) {
                evict_dead_keys(tail(ks), dead_pid, map_del(nodes, k), map_put(dead, k, true))
            } else {
                evict_dead_keys(tail(ks), dead_pid, nodes, dead)
            }
        }
    }

    /// Non-blockingly process all queued monitor DOWN notices before routing or flushing messages.
    // local
    // !caps: !actors
    fn drain_downs(nodes: HashMap<String, ChaosNodePid>, dead: HashMap<String, bool>) -> (HashMap<String, ChaosNodePid>, HashMap<String, bool>) {
        let __xar_msg = recv_timeout(0); // recv-match
        match __xar_msg {
            None => {
                cons(nodes, dead)
            }
            Some(__xar_m) => {
                if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                    (|p, _reason| al_truthy(&(pidp(p))))(head(tail(__xar_m)), head(tail(tail(__xar_m))))) {
                    let p = head(tail(__xar_m));
                    let _reason = head(tail(tail(__xar_m)));
                    let next = evict_dead_keys(map_keys(nodes), p, nodes, dead);
                    drain_downs(head(next), tail(next))
                } else if ((is_pair(__xar_m) && (head(__xar_m) == sym(":down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && (is_pair(tail(tail(tail(__xar_m)))) && tail(tail(tail(tail(__xar_m)))).is_none())))) &&
                    (|_ref, p, _reason| al_truthy(&(pidp(p))))(head(tail(__xar_m)), head(tail(tail(__xar_m))), head(tail(tail(tail(__xar_m)))))) {
                    let _ref = head(tail(__xar_m));
                    let p = head(tail(tail(__xar_m)));
                    let _reason = head(tail(tail(tail(__xar_m))));
                    let next = evict_dead_keys(map_keys(nodes), p, nodes, dead);
                    drain_downs(head(next), tail(next))
                } else {
                    None
                }
            }
        }
    }

    /// Attempt delivery only to live, unpartitioned targets; dead targets increment dropped-dead.
    // local
    // !caps: (!actors !try)
    fn deliver(nodes: HashMap<String, ChaosNodePid>, dead: HashMap<String, bool>, parts: HashMap<String, bool>, st: ChaosProxyStats, a: String, b: String, payload: String) -> ChaosProxyStats {
        let d = chaosproxystats_delivered(st);
        let dr = chaosproxystats_dropped(st);
        let p = chaosproxystats_partitioned(st);
        let dl = chaosproxystats_delayed(st);
        let dd = chaosproxystats_dropped_dead(st);
        if al_truthy(&(al_map_get_or(parts, link_key(a, b), None))) {
            make_chaosproxystats(d, dr, (p + 1), dl, dd)
        } else if (!nodes.contains_key(b)) {
            if al_truthy(&(al_map_get_or(dead, b, None))) {
                make_chaosproxystats(d, dr, p, dl, (dd + 1))
            } else {
                make_chaosproxystats(d, (dr + 1), p, dl, dd)
            }
        } else {
            let res = xa_try(
                (|| {
                    send(nodes.get(b), make_chaosenvelope(a, b, payload))
                })
            );
            if al_eq(al_at(res, 0), sym("ok")) {
                make_chaosproxystats((d + 1), dr, p, dl, dd)
            } else {
                make_chaosproxystats(d, dr, p, dl, (dd + 1))
            }
        }
    }

    /// Flush due envelopes before receiving the next control, rechecking partitions and liveness on arrival.
    // local
    // !caps: (!actors !try)
    fn flush(now: i64, q: Vec<ProxyPending>, nodes: HashMap<String, ChaosNodePid>, dead: HashMap<String, bool>, parts: HashMap<String, bool>, st: ChaosProxyStats) -> (Vec<ProxyPending>, ChaosProxyStats) {
        if (q.is_none() || (proxypending_due_ms(head(q)) > now)) {
            cons(q, st)
        } else {
            let ev = head(q);
            flush(now, tail(q), nodes, dead, parts, deliver(nodes, dead, parts, st, proxypending_from(ev), proxypending_to(ev), proxypending_payload(ev)))
        }
    }

    /// Tail-position recv-match loop routes deterministic decisions; live wall-time interleavings are not replayable.
    // local
    // !caps: (!io !actors !try)
    fn proxy_loop(rng: ChaosRng, cfg: FaultConfig, nodes: HashMap<String, ChaosNodePid>, dead: HashMap<String, bool>, parts: HashMap<String, bool>, q: Vec<ProxyPending>, seq: i64, stats: ChaosProxyStats) -> Symbol {
        let drained = drain_downs(nodes, dead);
        let live_nodes = head(drained);
        let dead_nodes = tail(drained);
        let now = wall_ms();
        let f = flush(now, q, live_nodes, dead_nodes, parts, stats);
        let pending = head(f);
        let st = tail(f);
        let wait = if pending.is_none() {
            5000
        } else {
            {
                let d = (proxypending_due_ms(head(pending)) - now);
                if (d <= 0) {
                    1
                } else if (d > 5000) {
                    5000
                } else {
                    d
                }
            }
        };
        let __xar_msg = recv_timeout(wait); // recv-match
        match __xar_msg {
            None => {
                proxy_loop(rng, cfg, live_nodes, dead_nodes, parts, pending, seq, st)
            }
            Some(__xar_m) => {
                if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                    (|p, _reason| al_truthy(&(pidp(p))))(head(tail(__xar_m)), head(tail(tail(__xar_m))))) {
                    let p = head(tail(__xar_m));
                    let _reason = head(tail(tail(__xar_m)));
                    let next = evict_dead_keys(map_keys(live_nodes), p, live_nodes, dead_nodes);
                    proxy_loop(rng, cfg, head(next), tail(next), parts, pending, seq, st)
                } else if ((is_pair(__xar_m) && (head(__xar_m) == sym(":down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && (is_pair(tail(tail(tail(__xar_m)))) && tail(tail(tail(tail(__xar_m)))).is_none())))) &&
                    (|_ref, p, _reason| al_truthy(&(pidp(p))))(head(tail(__xar_m)), head(tail(tail(__xar_m))), head(tail(tail(tail(__xar_m)))))) {
                    let _ref = head(tail(__xar_m));
                    let p = head(tail(tail(__xar_m)));
                    let _reason = head(tail(tail(tail(__xar_m))));
                    let next = evict_dead_keys(map_keys(live_nodes), p, live_nodes, dead_nodes);
                    proxy_loop(rng, cfg, head(next), tail(next), parts, pending, seq, st)
                } else if matches!(__xar_m, acr_chaos::ChaosProxyMsg::ProxyRegister(..)) {
                    let name = __xar_m.name;
                    let target = __xar_m.target;
                    let ref_ = __xar_m.ref_;
                    let reply = __xar_m.reply_to;
                    if (live_nodes.contains_key(name) && (live_nodes.get(name) == target)) {
                        None;
                    } else {
                        monitor(target);
                    }
                    let next = drain_downs(map_put(live_nodes, name, target), map_del(dead_nodes, name));
                    send(reply, make_chaosproxyack(ref_, sym("ok")));
                    proxy_loop(rng, cfg, head(next), tail(next), parts, pending, seq, st)
                } else if matches!(__xar_m, acr_chaos::ChaosProxyMsg::ProxyPartition(..)) {
                    let a = __xar_m.a;
                    let b = __xar_m.b;
                    let ref_ = __xar_m.ref_;
                    let reply = __xar_m.reply_to;
                    send(reply, make_chaosproxyack(ref_, sym("ok")));
                    proxy_loop(rng, cfg, live_nodes, dead_nodes, map_put(map_put(parts, link_key(a, b), true), link_key(b, a), true), pending, seq, st)
                } else if matches!(__xar_m, acr_chaos::ChaosProxyMsg::ProxyPartitionOneway(..)) {
                    let a = __xar_m.a;
                    let b = __xar_m.b;
                    let ref_ = __xar_m.ref_;
                    let reply = __xar_m.reply_to;
                    send(reply, make_chaosproxyack(ref_, sym("ok")));
                    proxy_loop(rng, cfg, live_nodes, dead_nodes, map_put(parts, link_key(a, b), true), pending, seq, st)
                } else if matches!(__xar_m, acr_chaos::ChaosProxyMsg::ProxyHeal(..)) {
                    let a = __xar_m.a;
                    let b = __xar_m.b;
                    let ref_ = __xar_m.ref_;
                    let reply = __xar_m.reply_to;
                    send(reply, make_chaosproxyack(ref_, sym("ok")));
                    proxy_loop(rng, cfg, live_nodes, dead_nodes, map_del(map_del(parts, link_key(a, b)), link_key(b, a)), pending, seq, st)
                } else if matches!(__xar_m, acr_chaos::ChaosProxyMsg::ProxyHealOneway(..)) {
                    let a = __xar_m.a;
                    let b = __xar_m.b;
                    let ref_ = __xar_m.ref_;
                    let reply = __xar_m.reply_to;
                    send(reply, make_chaosproxyack(ref_, sym("ok")));
                    proxy_loop(rng, cfg, live_nodes, dead_nodes, map_del(parts, link_key(a, b)), pending, seq, st)
                } else if matches!(__xar_m, acr_chaos::ChaosProxyMsg::ProxyStats(..)) {
                    let ref_ = __xar_m.ref_;
                    let reply = __xar_m.reply_to;
                    send(reply, make_chaosproxystatsreply(ref_, st));
                    proxy_loop(rng, cfg, live_nodes, dead_nodes, parts, pending, seq, st)
                } else if matches!(__xar_m, acr_chaos::ChaosProxyMsg::ProxyStop(..)) {
                    let ref_ = __xar_m.ref_;
                    let reply = __xar_m.reply_to;
                    send(reply, make_chaosproxyack(ref_, sym("stopped")));
                    sym("stopped")
                } else if matches!(__xar_m, acr_chaos::ChaosProxyMsg::ProxySend(..)) {
                    let a = __xar_m.from;
                    let b = __xar_m.to;
                    let payload = __xar_m.payload;
                    if al_truthy(&(al_map_get_or(parts, link_key(a, b), None))) {
                        proxy_loop(rng, cfg, live_nodes, dead_nodes, parts, pending, seq, make_chaosproxystats(
                            chaosproxystats_delivered(st),
                            chaosproxystats_dropped(st),
                            (chaosproxystats_partitioned(st) + 1),
                            chaosproxystats_delayed(st),
                            chaosproxystats_dropped_dead(st)
                        ))
                    } else {
                        let dr = chaos_rng_prob(rng, faultconfig_drop_pct(cfg));
                        if al_truthy(&(head(dr))) {
                            proxy_loop(tail(dr), cfg, live_nodes, dead_nodes, parts, pending, seq, make_chaosproxystats(
                                chaosproxystats_delivered(st),
                                (chaosproxystats_dropped(st) + 1),
                                chaosproxystats_partitioned(st),
                                chaosproxystats_delayed(st),
                                chaosproxystats_dropped_dead(st)
                            ))
                        } else {
                            let delay = sample_delay(tail(dr), cfg);
                            if (head(delay) <= 0) {
                                proxy_loop(tail(delay), cfg, live_nodes, dead_nodes, parts, pending, seq, deliver(live_nodes, dead_nodes, parts, st, a, b, payload))
                            } else {
                                proxy_loop(tail(delay), cfg, live_nodes, dead_nodes, parts, pending_insert(make_proxypending(sat_add_nonneg(wall_ms(), head(delay)), seq, a, b, payload), pending, None), (seq + 1), make_chaosproxystats(
                                    chaosproxystats_delivered(st),
                                    chaosproxystats_dropped(st),
                                    chaosproxystats_partitioned(st),
                                    (chaosproxystats_delayed(st) + 1),
                                    chaosproxystats_dropped_dead(st)
                                ))
                            }
                        }
                    }
                } else {
                    None
                }
            }
        }
    }

    /// Spawn a typed live green-actor proxy. Duplicate probability is simulator-only in this adapter.
    // !caps: (!io !actors !try)
    pub fn chaos_proxy_start(seed: i64, cfg: FaultConfig) -> ChaosProxyPid {
        spawn(
            (|| {
                proxy_loop(chaos_rng_new(seed), cfg, Map::new(), Map::new(), Map::new(), None, 0, make_chaosproxystats(0, 0, 0, 0, 0))
            }),
            None
        )
    }

    /// Await a correlated control acknowledgement matching both the minted ref and expected status tag.
    // local
    // !caps: !actors
    fn await_ack(ref_: i64, expected: Symbol) -> bool {
        let __xar_msg = recv_timeout(5000); // recv-match
        match __xar_msg {
            None => {
                None
            }
            Some(__xar_m) => {
                match __xar_m {
                    ChaosProxyAck { ref_: r, status } if ((r == ref_) && al_eq(status, expected)) => {
                        true
                    }
                    _ => None
                }
            }
        }
    }

    /// Send a live proxy control command and await its correlated status acknowledgement.
    // macro
    pub fn chaos_proxy_ack_call(proxy: Val, command: Val, status: Val, args: Val) -> Val {
        vec![
            sym("let"),
            vec![vec![sym("ref#"), vec![sym("fresh-ref")]]],
            vec![sym("send"), proxy, cons(command, append(args, vec![sym("ref#"), vec![sym("self")]]))],
            vec![sym("await-ack"), sym("ref#"), status]
        ]
    }

    /// Register or replace a typed target; correlates the reply with a fresh monotonic ref.
    // !caps: (!io !actors)
    pub fn chaos_proxy_register(proxy: ChaosProxyPid, name: String, target: ChaosNodePid) -> bool {
        chaos_proxy_ack_call(proxy, proxyregister, sym("ok"), name, target)
    }

    /// Submit an envelope; true reflects runtime send invocation, not proxy liveness or target receipt.
    // !caps: !actors
    pub fn chaos_proxy_send(proxy: ChaosProxyPid, a: String, b: String, payload: String) -> bool {
        send(proxy, acr_chaos::ChaosProxyMsg::ProxySend(a, b, payload));
        true
    }

    /// Acknowledge installation of a bidirectional live partition using a correlated ref.
    // !caps: (!io !actors)
    pub fn chaos_proxy_partition(proxy: ChaosProxyPid, a: String, b: String) -> bool {
        chaos_proxy_ack_call(proxy, proxypartition, sym("ok"), a, b)
    }

    /// Acknowledge installation of a one-way live partition (a -> b only) using a correlated ref.
    // !caps: (!io !actors)
    pub fn chaos_proxy_partition_oneway(proxy: ChaosProxyPid, a: String, b: String) -> bool {
        chaos_proxy_ack_call(proxy, proxypartitiononeway, sym("ok"), a, b)
    }

    /// Acknowledge healing both directed live links using a correlated ref.
    // !caps: (!io !actors)
    pub fn chaos_proxy_heal(proxy: ChaosProxyPid, a: String, b: String) -> bool {
        chaos_proxy_ack_call(proxy, proxyheal, sym("ok"), a, b)
    }

    /// Acknowledge healing a single directed live link (a -> b only) using a correlated ref.
    // !caps: (!io !actors)
    pub fn chaos_proxy_heal_oneway(proxy: ChaosProxyPid, a: String, b: String) -> bool {
        chaos_proxy_ack_call(proxy, proxyhealoneway, sym("ok"), a, b)
    }

    /// Read current counters via correlated ref; negative counters signal a control timeout.
    // !caps: (!io !actors)
    pub fn chaos_proxy_stats(proxy: ChaosProxyPid) -> ChaosProxyStats {
        let ref_ = fresh_ref();
        send(proxy, acr_chaos::ChaosProxyMsg::ProxyStats(ref_, self_()));
        let __xar_msg = recv_timeout(5000); // recv-match
        match __xar_msg {
            None => {
                make_chaosproxystats(-1, -1, -1, -1, -1)
            }
            Some(__xar_m) => {
                match __xar_m {
                    ChaosProxyStatsReply { ref_: r, stats: st } if (r == ref_) => {
                        st
                    }
                    _ => None
                }
            }
        }
    }

    /// Stop drops outstanding delayed messages and acknowledges loop termination via correlated ref.
    // !caps: (!io !actors)
    pub fn chaos_proxy_stop(proxy: ChaosProxyPid) -> bool {
        chaos_proxy_ack_call(proxy, proxystop, sym("stopped"))
    }

}

