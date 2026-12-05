// [Alien pure view (ts) | 91 fns, 16 structs | 16 effectful]
// effects: spawn=1
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a: any, b: any) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a: any, b: any): any { // equal: structural; returns true or null
  if (a === b) return true;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a && b && typeof a === "object" && typeof b === "object") {
    if (a.constructor !== b.constructor) return null;
    const ka = Object.keys(a), kb = Object.keys(b);
    return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
  }
  return null;
}
function al_bytes(s: any): any { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out: number[] = [];
  for (const ch of s) {
    const c = ch.codePointAt(0)!;
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_idx(i: any): number { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_at(v: any, i: any): any { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_len(v: any): any { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_map_get_or(m: any, k: any, d: any): any { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
function al_div(a: any, b: any): any { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}
function al_mod(a: any, b: any): any { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/**
 * Deterministic concurrency simulation and schedule reduction, with an opt-in live ACR proxy.
 * Pure simulation has no host dependencies. Live routing requires --acr and !actors/!io.
 */
export namespace acr_chaos {
  // export: chaosrng, chaosrng-hi, chaosrng-lo, chaos-rng-splitmix, chaos-rng-new, chaos-rng-next64, chaos-rng-next, chaos-rng-range, chaos-rng-prob, chaos-rng-chance, simtimer, simclock, simtimer-fire-ms, simtimer-seq, simtimer-node, simtimer-tag, simtimer-payload, simclock-next-seq, sim-clock-new, sim-clock-now, sim-clock-pending, sim-clock-schedule, sim-clock-schedule-at, sim-clock-pop, sim-clock-advance, chaos-clock-cancel, faultconfig, simevent, traceentry, simtrace, simworld, checkresult, simevent-deliver-ms, simevent-seq, simevent-kind, simevent-src, simevent-dst, simevent-payload, traceentry-step, traceentry-virtual-ms, traceentry-kind, traceentry-src, traceentry-dst, traceentry-payload, checkresult-ok, checkresult-seed, checkresult-step, checkresult-trace, checkresult-detail, fault-config-default, fault-config-make, sim-world-new, sim-world-now, sim-world-step-count, sim-world-pending, sim-world-trace, sim-world-set-skew, sim-world-node-time, sim-world-send, sim-world-schedule-timer, sim-world-step, chaos-partition, chaos-partition-oneway, chaos-heal, chaos-heal-oneway, chaos-heal-all, chaos-is-partitioned, chaos-crash, chaos-restart, chaos-is-crashed, sim-trace-equal, sim-trace-format, chaos-check-seeds, faultop, faultschedule, shrinkresult, make-faultop, faultop-at-step, faultop-kind, faultop-a, faultop-b, faultop-param, shrinkresult-reproduced, shrinkresult-orig-len, shrinkresult-min-len, shrinkresult-evals, shrinkresult-schedule, chaos-apply-fault, chaos-schedule-step, chaos-shrink, chaosenvelope, make-chaosenvelope, chaosnodepid, chaosproxystats, chaosproxyack, chaosproxystatsreply, chaosproxyreply, chaosproxymsg, chaosproxypid, chaosenvelope-from, chaosenvelope-to, chaosenvelope-payload, chaosproxystats-delivered, chaosproxystats-dropped, chaosproxystats-partitioned, chaosproxystats-delayed, chaosproxystats-dropped-dead, chaos-proxy-start, chaos-proxy-register, chaos-proxy-send, chaos-proxy-partition, chaos-proxy-partition-oneway, chaos-proxy-heal, chaos-proxy-heal-oneway, chaos-proxy-stats, chaos-proxy-stop

  /** SplitMix64 state uses two unsigned 32-bit limbs, avoiding raw-i64 struct range guards. */
  export interface ChaosRng {
    readonly hi: bigint;
    readonly lo: bigint;
  }

  /** XOR two unsigned 64-bit words, keeping each limb fixnum-safe. */
  // local
  function xor64(a: ChaosRng, b: ChaosRng): ChaosRng {
    return makeChaosrng((chaosrngHi(a) ^ chaosrngHi(b)), (chaosrngLo(a) ^ chaosrngLo(b)));
  }

  /** Logical right shift by 1..31 bits across the unsigned limb boundary. */
  // local
  function shr64(a: ChaosRng, n: bigint): ChaosRng {
    return makeChaosrng(
      (chaosrngHi(a) >> (n & 63n)),
      ((chaosrngLo(a) >> (n & 63n)) | (al_wrap((chaosrngHi(a) << (al_wrap((32n - n)) & 63n))) & 4294967295n))
    );
  }

  /** Multiply modulo 2^64 using 16-bit schoolbook limbs; intermediates fit in 34 bits. */
  // local
  function mul64(a: ChaosRng, b: ChaosRng): ChaosRng {
    const a0 = (chaosrngLo(a) & 65535n);
    const a1 = (chaosrngLo(a) >> 16n);
    const a2 = (chaosrngHi(a) & 65535n);
    const a3 = (chaosrngHi(a) >> 16n);
    const b0 = (chaosrngLo(b) & 65535n);
    const b1 = (chaosrngLo(b) >> 16n);
    const b2 = (chaosrngHi(b) & 65535n);
    const b3 = (chaosrngHi(b) >> 16n);
    const c0 = (a0 * b0);
    const c1 = ((a1 * b0) + (a0 * b1) + (c0 >> 16n));
    const c2 = ((a2 * b0) + (a1 * b1) + (a0 * b2) + (c1 >> 16n));
    const c3 = ((a3 * b0) + (a2 * b1) + (a1 * b2) + (a0 * b3) + (c2 >> 16n));
    return makeChaosrng(
      ((c2 & 65535n) | al_wrap(((c3 & 65535n) << 16n))),
      ((c0 & 65535n) | al_wrap(((c1 & 65535n) << 16n)))
    );
  }

  /** Standard SplitMix64 avalanche with the published multipliers and logical shifts. */
  // local
  function mix64(z: ChaosRng): ChaosRng {
    const a = mul64(xor64(z, shr64(z, 30n)), makeChaosrng(3210233709n, 484763065n));
    const b = mul64(xor64(a, shr64(a, 27n)), makeChaosrng(2496678331n, 321982955n));
    return xor64(b, shr64(b, 31n));
  }

  /** Preserve signed seed bits, sign-extending negative guarded Alien i64 seeds into 64-bit state. */
  export function chaosRngNew(seed: bigint): ChaosRng {
    return makeChaosrng(((seed >> 32n) & 4294967295n), (seed & 4294967295n));
  }

  /** Add the SplitMix64 Weyl increment with explicit carry and modulo-32-bit limb masking. */
  // local
  function advance64(rng: ChaosRng): ChaosRng {
    const lo = (chaosrngLo(rng) + 2135587861n);
    return makeChaosrng(((chaosrngHi(rng) + 2654435769n + (lo >> 32n)) & 4294967295n), (lo & 4294967295n));
  }

  /** Expose the exact first standard unsigned SplitMix64 output as (hi, lo) limbs. */
  export function chaosRngSplitmix(seed: bigint): ChaosRng {
    return mix64(advance64(chaosRngNew(seed)));
  }

  /** Return the exact unsigned 64-bit output limbs plus next state, without losing low output bits. */
  export function chaosRngNext64(rng: ChaosRng): [ChaosRng, ChaosRng] {
    const s = advance64(rng);
    return cons(mix64(s), s);
  }

  /** Advance the full 64-bit stream; return its top 60 bits as a guarded fixnum sample plus next state. */
  export function chaosRngNext(rng: ChaosRng): [bigint, ChaosRng] {
    const p = chaosRngNext64(rng);
    const out = head(p);
    return cons((al_wrap((chaosrngHi(out) << 28n)) | (chaosrngLo(out) >> 4n)), tail(p));
  }

  /** Reject the short modulo tail so bounded fixnum samples are unbiased. */
  // local
  function rangeLoop(rng: ChaosRng, lo: bigint, span: bigint, limit: bigint): [bigint, ChaosRng] {
    const p = chaosRngNext(rng);
    if ((head(p) <= limit)) {
      return cons((lo + al_mod(head(p), span)), tail(p));
    } else {
      return rangeLoop(tail(p), lo, span, limit);
    }
  }

  /** Sample inclusive fixnum bounds; spans exceeding the guarded fixnum maximum fail explicitly. */
  export function chaosRngRange(rng: ChaosRng, lo: bigint, hi: bigint): [bigint, ChaosRng] {
    if ((hi <= lo)) {
      return cons(lo, rng);
    } else {
      const span = ((hi - lo) + 1n);
      if ((span > 1152921504606846975n)) {
        throw new Error("chaos-rng-range: span exceeds fixnum maximum");
      } else {
        return rangeLoop(rng, lo, span, ((al_div(1152921504606846976n, span) * span) - 1n));
      }
    }
  }

  /** Sample a clamped percent probability; endpoints consume no randomness. */
  export function chaosRngProb(rng: ChaosRng, pct: bigint): [boolean, ChaosRng] {
    if ((pct <= 0n)) {
      return cons(null, rng);
    } else if ((pct >= 100n)) {
      return cons(true, rng);
    } else {
      const p = chaosRngRange(rng, 0n, 99n);
      return cons(al_bool((head(p) < pct)), tail(p));
    }
  }

  /** Sample a clamped per-thousand probability; endpoints consume no randomness. */
  export function chaosRngChance(rng: ChaosRng, permille: bigint): [boolean, ChaosRng] {
    if ((permille <= 0n)) {
      return cons(null, rng);
    } else if ((permille >= 1000n)) {
      return cons(true, rng);
    } else {
      const p = chaosRngRange(rng, 0n, 999n);
      return cons(al_bool((head(p) < permille)), tail(p));
    }
  }

  /** Stable priority timer entry; seq breaks equal-deadline ties in insertion order. */
  export interface SimTimer {
    readonly fireMs: bigint;
    readonly seq: bigint;
    readonly node: string;
    readonly tag: string;
    readonly payload: string;
  }

  /** Immutable monotonic time and sorted timer queue, advancing directly to the next deadline. */
  export interface SimClock {
    readonly nowMs: bigint;
    readonly nextSeq: bigint;
    readonly queue: readonly SimTimer[];
  }

  /** Restore a scanned reverse prefix without non-tail recursion. */
  // local
  function revAppend<A>(pre: readonly A[], xs: readonly A[]): readonly A[] {
    if ((pre === null)) {
      return xs;
    } else {
      return revAppend(tail(pre), cons(head(pre), xs));
    }
  }

  /** Stable priority insertion keeps all timer deadlines ordered. */
  // local
  function timerInsert(item: SimTimer, q: readonly SimTimer[], acc: readonly SimTimer[]): readonly SimTimer[] {
    if ((q === null)) {
      return revAppend(acc, [item]);
    } else if ((simtimerFireMs(item) < simtimerFireMs(head(q)))) {
      return revAppend(acc, cons(item, q));
    } else {
      return timerInsert(item, tail(q), cons(head(q), acc));
    }
  }

  /** Add two nonnegative 61-bit fixnums, saturating at i64 max (2^60 - 1) so virtual clocks never overflow. */
  // local
  function satAddNonneg(a: bigint, b: bigint): bigint {
    if ((b > al_wrap((1152921504606846975n - a)))) {
      return 1152921504606846975n;
    } else {
      return al_wrap((a + b));
    }
  }

  /** Add a nonnegative virtual clock and a signed skew, saturating at i64 max without BigInt promotion. */
  // local
  function satAddSigned(a: bigint, b: bigint): bigint {
    if ((b >= 0n)) {
      return satAddNonneg(a, b);
    } else {
      return al_wrap((a + b));
    }
  }

  /** Start at a nonnegative virtual millisecond timestamp. */
  export function simClockNew(start: bigint): SimClock {
    return makeSimclock(((start < 0n) ? 0n : start), 0n, null);
  }

  /** Expose the monotonic timestamp, not wall time. */
  export function simClockNow(clk: SimClock): bigint {
    return simclockNowMs(clk);
  }

  /** Count queued timers, including deadlines already passed by explicit advance. */
  export function simClockPending(clk: SimClock): bigint {
    return al_len(simclockQueue(clk));
  }

  /** Clamp past deadlines to now and preserve FIFO order for ties. */
  export function simClockScheduleAt(clk: SimClock, atMs: bigint, node: string, tag: string, payload: string): SimClock {
    const now = simclockNowMs(clk);
    const fire = ((atMs < now) ? now : atMs);
    const seq = simclockNextSeq(clk);
    return makeSimclock(
      now,
      (seq + 1n),
      timerInsert(makeSimtimer(fire, seq, node, tag, payload), simclockQueue(clk), null)
    );
  }

  /** Schedule relative to now; negative delays are immediate and huge delays saturate at i64 max. */
  export function simClockSchedule(clk: SimClock, delay: bigint, node: string, tag: string, payload: string): SimClock {
    return simClockScheduleAt(clk, satAddNonneg(simClockNow(clk), ((delay < 0n) ? 0n : delay)), node, tag, payload);
  }

  /** Pop one timer and jump to its deadline; empty queues return nil without changing time. */
  export function simClockPop(clk: SimClock): [SimTimer | null, SimClock] {
    const q = simclockQueue(clk);
    if ((q === null)) {
      return cons(null, clk);
    } else {
      const fire = simtimerFireMs(head(q));
      const now = simClockNow(clk);
      return cons(head(q), makeSimclock(((fire > now) ? fire : now), simclockNextSeq(clk), tail(q)));
    }
  }

  /** Tail-recursively remove all timers matching seq while preserving deadline order. */
  // local
  function timerRemoveSeq(seq: bigint, q: readonly SimTimer[], acc: readonly SimTimer[]): readonly SimTimer[] {
    if ((q === null)) {
      return reverse(acc);
    } else if ((simtimerSeq(head(q)) === seq)) {
      return timerRemoveSeq(seq, tail(q), acc);
    } else {
      return timerRemoveSeq(seq, tail(q), cons(head(q), acc));
    }
  }

  /** Cancel exactly the timer identity returned by simtimer-seq; unknown identities leave the clock unchanged. */
  export function chaosClockCancel(clk: SimClock, seq: bigint): SimClock {
    return makeSimclock(
      simclockNowMs(clk),
      simclockNextSeq(clk),
      timerRemoveSeq(seq, simclockQueue(clk), null)
    );
  }

  /** Advance monotonically without discarding overdue timers, saturating at i64 max. */
  export function simClockAdvance(clk: SimClock, delta: bigint): SimClock {
    return makeSimclock(
      satAddNonneg(simClockNow(clk), ((delta < 0n) ? 0n : delta)),
      simclockNextSeq(clk),
      simclockQueue(clk)
    );
  }

  /** Percent probabilities and inclusive latency bounds; reorder adds extra latency. */
  export interface FaultConfig {
    readonly dropPct: bigint;
    readonly dupPct: bigint;
    readonly minDelayMs: bigint;
    readonly maxDelayMs: bigint;
    readonly reorderPct: bigint;
  }

  /** Virtual event identity survives delays and determines FIFO ties. */
  export interface SimEvent {
    readonly deliverMs: bigint;
    readonly seq: bigint;
    readonly kind: string;
    readonly src: string;
    readonly dst: string;
    readonly payload: string;
  }

  /** Dispatches preserve exact application payload bytes; fault records serialize their control arguments. */
  export interface TraceEntry {
    readonly step: bigint;
    readonly virtualMs: bigint;
    readonly kind: string;
    readonly src: string;
    readonly dst: string;
    readonly payload: string;
  }

  /** Chronological public trace, stored reversed inside worlds for O(1) recording. */
  export type SimTrace = readonly TraceEntry[];

  /** Persistent complete simulator state. No map iteration or host entropy influences dispatch. */
  export interface SimWorld {
    readonly nowMs: bigint;
    readonly step: bigint;
    readonly nextSeq: bigint;
    readonly rng: ChaosRng;
    readonly cfg: FaultConfig;
    readonly queue: readonly SimEvent[];
    readonly partitions: ReadonlyMap<string, boolean>;
    readonly crashed: ReadonlyMap<string, boolean>;
    readonly clockSkew: ReadonlyMap<string, bigint>;
    readonly traceRev: SimTrace;
  }

  /** Exact first failure, or ok with sentinel seed -1 when every checked run passes. */
  export interface CheckResult {
    readonly ok: boolean;
    readonly seed: bigint;
    readonly step: bigint;
    readonly trace: SimTrace;
    readonly detail: string;
  }

  /** Length framing avoids link collisions when node names themselves contain arrows or delimiters. */
  // local
  function linkKey(a: string, b: string): string {
    return (al_str(al_len(a)) + ":" + a + b);
  }

  /** Clamp percent parameters at their public boundary. */
  // local
  function pct(x: bigint): bigint {
    if ((x < 0n)) {
      return 0n;
    } else if ((x > 100n)) {
      return 100n;
    } else {
      return x;
    }
  }

  /** Fault-free fixed one-millisecond transport. */
  export function faultConfigDefault(): FaultConfig {
    return makeFaultconfig(0n, 0n, 1n, 1n, 0n);
  }

  /** Canonicalize public probabilities and negative/reversed latency bounds. */
  export function faultConfigMake(drop: bigint, dup: bigint, minMs: bigint, maxMs: bigint, reorder: bigint): FaultConfig {
    const lo = ((minMs < 0n) ? 0n : minMs);
    return makeFaultconfig(pct(drop), pct(dup), lo, ((maxMs < lo) ? lo : maxMs), pct(reorder));
  }

  /** Seed a fresh persistent network without external entropy. */
  export function simWorldNew(seed: bigint, cfg: FaultConfig): SimWorld {
    return makeSimworld(0n, 0n, 0n, chaosRngNew(seed), cfg, null, new Map(), new Map(), new Map(), null);
  }

  /** Expose global virtual time, unaffected by node skew. */
  export function simWorldNow(w: SimWorld): bigint {
    return simworldNowMs(w);
  }

  /** Count dispatched queue entries, including blocked arrivals. */
  export function simWorldStepCount(w: SimWorld): bigint {
    return simworldStep(w);
  }

  /** Count queued messages and timers. */
  export function simWorldPending(w: SimWorld): bigint {
    return al_len(simworldQueue(w));
  }

  /** Return chronological immutable records. */
  export function simWorldTrace(w: SimWorld): SimTrace {
    return reverse(simworldTraceRev(w));
  }

  /** Record control faults and dispatches without advancing the dispatch step. */
  // local
  function record(w: SimWorld, kind: string, a: string, b: string, payload: string): SimWorld {
    return makeSimworld(
      simworldNowMs(w),
      simworldStep(w),
      simworldNextSeq(w),
      simworldRng(w),
      simworldCfg(w),
      simworldQueue(w),
      simworldPartitions(w),
      simworldCrashed(w),
      simworldClockSkew(w),
      cons(makeTraceentry(simworldStep(w), simworldNowMs(w), kind, a, b, payload), simworldTraceRev(w))
    );
  }

  /** Replace network partitions while retaining every other world component. */
  // local
  function setParts(w: SimWorld, parts: ReadonlyMap<string, boolean>): SimWorld {
    return makeSimworld(
      simworldNowMs(w),
      simworldStep(w),
      simworldNextSeq(w),
      simworldRng(w),
      simworldCfg(w),
      simworldQueue(w),
      parts,
      simworldCrashed(w),
      simworldClockSkew(w),
      simworldTraceRev(w)
    );
  }

  /** Set and trace local skew; it never changes the global scheduler's monotonic ordering. */
  export function simWorldSetSkew(w: SimWorld, node: string, skew: bigint): SimWorld {
    return record(makeSimworld(
      simworldNowMs(w),
      simworldStep(w),
      simworldNextSeq(w),
      simworldRng(w),
      simworldCfg(w),
      simworldQueue(w),
      simworldPartitions(w),
      simworldCrashed(w),
      mapPut(simworldClockSkew(w), node, skew),
      simworldTraceRev(w)
    ), sym("skew"), node, node, al_str(skew));
  }

  /** Local perceived time may be negative; positive overflow saturates at i64 max. */
  export function simWorldNodeTime(w: SimWorld, node: string): bigint {
    return satAddSigned(simWorldNow(w), al_map_get_or(simworldClockSkew(w), node, 0n));
  }

  /** Block a directed link, without blocking reverse traffic. */
  export function chaosPartitionOneway(w: SimWorld, a: string, b: string): SimWorld {
    return record(setParts(w, mapPut(simworldPartitions(w), linkKey(a, b), true)), sym("partition-oneway"), a, b, "");
  }

  /** Block both directed links atomically. */
  export function chaosPartition(w: SimWorld, a: string, b: string): SimWorld {
    return record(setParts(w, mapPut(mapPut(simworldPartitions(w), linkKey(a, b), true), linkKey(b, a), true)), sym("partition"), a, b, "");
  }

  /** Heal only the selected direction, retaining reverse-link isolation. */
  export function chaosHealOneway(w: SimWorld, a: string, b: string): SimWorld {
    return record(setParts(w, mapDel(simworldPartitions(w), linkKey(a, b))), sym("heal-oneway"), a, b, "");
  }

  /** Heal both directed links without affecting unrelated partitions. */
  export function chaosHeal(w: SimWorld, a: string, b: string): SimWorld {
    return record(setParts(w, mapDel(mapDel(simworldPartitions(w), linkKey(a, b)), linkKey(b, a))), sym("heal"), a, b, "");
  }

  /** Heal every link explicitly, recording the transition. */
  export function chaosHealAll(w: SimWorld): SimWorld {
    return record(setParts(w, new Map()), sym("heal-all"), "", "", "");
  }

  /** Query a directed partition using a collision-free key. */
  export function chaosIsPartitioned(w: SimWorld, a: string, b: string): boolean {
    return al_map_get_or(simworldPartitions(w), linkKey(a, b), null);
  }

  /** Tail-recursively purge all pending timers destined for a crashed node. */
  // local
  function purgeNodeTimers(node: string, q: readonly SimEvent[], acc: readonly SimEvent[]): readonly SimEvent[] {
    if ((q === null)) {
      return reverse(acc);
    } else if ((al_eq(simeventKind(head(q)), sym("timer")) && al_equal(simeventDst(head(q)), node))) {
      return purgeNodeTimers(node, tail(q), acc);
    } else {
      return purgeNodeTimers(node, tail(q), cons(head(q), acc));
    }
  }

  /** Purge volatile timers on crash and queue lifecycle notifications for the workload callback. */
  // local
  function nodeStatus(w: SimWorld, node: string, down: boolean): SimWorld {
    const q = (al_truthy(down) ? purgeNodeTimers(node, simworldQueue(w), null) : simworldQueue(w));
    const seq = simworldNextSeq(w);
    const kind = (al_truthy(down) ? sym("crash") : sym("restart"));
    return record(makeSimworld(
      simworldNowMs(w),
      simworldStep(w),
      (seq + 1n),
      simworldRng(w),
      simworldCfg(w),
      eventInsert(makeSimevent(simWorldNow(w), seq, kind, node, node, ""), q, null),
      simworldPartitions(w),
      mapPut(simworldCrashed(w), node, down),
      simworldClockSkew(w),
      simworldTraceRev(w)
    ), kind, node, node, "");
  }

  /** Crash purges this node's timers; in-flight packets to other nodes retain their transport semantics. */
  export function chaosCrash(w: SimWorld, node: string): SimWorld {
    return nodeStatus(w, node, true);
  }

  /** Restart notifies the workload to initialize fresh volatile state, without resurrecting old timers. */
  export function chaosRestart(w: SimWorld, node: string): SimWorld {
    return nodeStatus(w, node, null);
  }

  /** Query virtual liveness. */
  export function chaosIsCrashed(w: SimWorld, node: string): boolean {
    return al_map_get_or(simworldCrashed(w), node, null);
  }

  /** Compare priority by deadline and immutable event sequence. */
  // local
  function eventBefore(a: SimEvent, b: SimEvent): boolean {
    return (
      al_bool((simeventDeliverMs(a) < simeventDeliverMs(b))) ||
      (
        al_bool((simeventDeliverMs(a) === simeventDeliverMs(b))) &&
        al_bool((simeventSeq(a) < simeventSeq(b)))
      )
    );
  }

  /** Stable sorted insertion supports jitter, duplicates, and explicit queue delay faults. */
  // local
  function eventInsert(ev: SimEvent, q: readonly SimEvent[], acc: readonly SimEvent[]): readonly SimEvent[] {
    if ((q === null)) {
      return revAppend(acc, [ev]);
    } else if (al_truthy(eventBefore(ev, head(q)))) {
      return revAppend(acc, cons(ev, q));
    } else {
      return eventInsert(ev, tail(q), cons(head(q), acc));
    }
  }

  /** Replace queue, RNG, and next sequence together after scheduling. */
  // local
  function setQueue(w: SimWorld, q: readonly SimEvent[], rng: ChaosRng, seq: bigint): SimWorld {
    return makeSimworld(
      simworldNowMs(w),
      simworldStep(w),
      seq,
      rng,
      simworldCfg(w),
      q,
      simworldPartitions(w),
      simworldCrashed(w),
      simworldClockSkew(w),
      simworldTraceRev(w)
    );
  }

  /**
   * Sample transport jitter; reorder extends a subset of deadlines by up to four jitter spans,
   * clamping span products and sums to 61-bit i64 max so extreme FaultConfigs never overflow.
   */
  // local
  function sampleDelay(rng: ChaosRng, cfg: FaultConfig): [bigint, ChaosRng] {
    const lo = faultconfigMinDelayMs(cfg);
    const hi0 = faultconfigMaxDelayMs(cfg);
    const hi = ((al_wrap((hi0 - lo)) >= 1152921504606846975n) ? al_wrap((hi0 - 1n)) : hi0);
    const p = chaosRngRange(rng, lo, hi);
    const r = chaosRngProb(tail(p), faultconfigReorderPct(cfg));
    if (al_truthy(head(r))) {
      const span = al_wrap((al_wrap((hi - lo)) + 1n));
      const extraHi = ((span > 288230376151711743n) ? 1152921504606846975n : al_wrap((span * 4n)));
      const extra = chaosRngRange(tail(r), span, extraHi);
      return cons(satAddNonneg(head(p), head(extra)), tail(extra));
    } else {
      return cons(head(p), tail(r));
    }
  }

  /** Enqueue a message at an absolute deadline with a fresh deterministic identity. */
  // local
  function enqueueMsg(w: SimWorld, a: string, b: string, payload: string, delay: bigint, rng: ChaosRng): SimWorld {
    const seq = simworldNextSeq(w);
    return setQueue(w, eventInsert(makeSimevent(
      satAddNonneg(simWorldNow(w), ((delay < 0n) ? 0n : delay)),
      seq,
      sym("msg"),
      a,
      b,
      payload
    ), simworldQueue(w), null), rng, (seq + 1n));
  }

  /** Apply send-time faults and independently jitter duplicates; blocked sends are traced and consume no RNG draws. */
  export function simWorldSend(w: SimWorld, a: string, b: string, payload: string): SimWorld {
    if ((al_truthy(chaosIsCrashed(w, a)) ||
      al_truthy(chaosIsCrashed(w, b)) ||
      al_truthy(chaosIsPartitioned(w, a, b)))) {
      return record(w, sym("drop"), a, b, payload);
    } else {
      const cfg = simworldCfg(w);
      const drop = chaosRngProb(simworldRng(w), faultconfigDropPct(cfg));
      if (al_truthy(head(drop))) {
        return record(setQueue(w, simworldQueue(w), tail(drop), simworldNextSeq(w)), sym("drop"), a, b, payload);
      } else {
        const delay = sampleDelay(tail(drop), cfg);
        const dup = chaosRngProb(tail(delay), faultconfigDupPct(cfg));
        const w1 = enqueueMsg(w, a, b, payload, head(delay), tail(dup));
        if (al_truthy(head(dup))) {
          const d2 = sampleDelay(tail(dup), cfg);
          return record(enqueueMsg(w1, a, b, payload, head(d2), tail(d2)), sym("dup"), a, b, payload);
        } else {
          return w1;
        }
      }
    }
  }

  /** Node timers bypass partitions; attempts to schedule while crashed are dropped immediately. */
  export function simWorldScheduleTimer(w: SimWorld, delay: bigint, node: string, payload: string): SimWorld {
    if (al_truthy(chaosIsCrashed(w, node))) {
      return record(w, sym("drop"), node, node, payload);
    } else {
      const seq = simworldNextSeq(w);
      return setQueue(w, eventInsert(makeSimevent(
        satAddNonneg(simWorldNow(w), ((delay < 0n) ? 0n : delay)),
        seq,
        sym("timer"),
        node,
        node,
        payload
      ), simworldQueue(w), null), simworldRng(w), (seq + 1n));
    }
  }

  /** Dispatch exactly one queue entry. nil means empty OR blocked; callers inspect pending count to continue. */
  export function simWorldStep(w: SimWorld): [SimEvent | null, SimWorld] {
    const q = simworldQueue(w);
    if ((q === null)) {
      return cons(null, w);
    } else {
      const ev = head(q);
      const atMs = simeventDeliverMs(ev);
      const now = simWorldNow(w);
      const w1 = makeSimworld(
        ((atMs > now) ? atMs : now),
        (simworldStep(w) + 1n),
        simworldNextSeq(w),
        simworldRng(w),
        simworldCfg(w),
        tail(q),
        simworldPartitions(w),
        simworldCrashed(w),
        simworldClockSkew(w),
        simworldTraceRev(w)
      );
      const blocked = (
        (!(al_eq(simeventKind(ev), sym("crash")) || al_eq(simeventKind(ev), sym("restart"))))
          ? al_or(
            chaosIsCrashed(w, simeventDst(ev)),
            () => (
              al_eq(simeventKind(ev), sym("msg"))
                ? chaosIsPartitioned(w, simeventSrc(ev), simeventDst(ev))
                : null
            )
          )
          : null
      );
      return cons(
        (al_truthy(blocked) ? null : ev),
        record(w1, (al_truthy(blocked) ? sym("drop") : simeventKind(ev)), simeventSrc(ev), simeventDst(ev), simeventPayload(ev))
      );
    }
  }

  /** Compare all record fields, including payload bytes and fault transitions. */
  export function simTraceEqual(a: SimTrace, b: SimTrace): boolean {
    return al_equal(a, b);
  }

  /** Canonical S-expression serialization is unambiguous even for newlines, arrows, and quotes in payloads. */
  export function simTraceFormat(tr: SimTrace): string {
    return al_str(tr);
  }

  /** Check initial state and every dispatch, bounding dropped arrivals as well as delivered events. */
  // local
  function runSeed<S>(seed: bigint, rem: bigint, state: S, w: SimWorld, stepFn: ((a0: SimEvent, a1: S, a2: SimWorld) => [S, SimWorld]), inv: ((a0: S, a1: SimWorld) => string | null)): CheckResult | null {
    const err = inv(state, w);
    if ((!(err === null))) {
      return makeCheckresult(null, seed, simworldStep(w), simWorldTrace(w), err);
    } else if (((rem <= 0n) || (simWorldPending(w) === 0n))) {
      return null;
    } else {
      const p = simWorldStep(w);
      const ev = head(p);
      const w1 = tail(p);
      if ((ev === null)) {
        return runSeed(seed, (rem - 1n), state, w1, stepFn, inv);
      } else {
        const res = stepFn(ev, state, w1);
        return runSeed(seed, (rem - 1n), head(res), tail(res), stepFn, inv);
      }
    }
  }

  /** Stop at the first failing seed and retain its exact diagnostic and trace. */
  // local
  function seedsLoop<S>(seed: bigint, n: bigint, steps: bigint, cfg: FaultConfig, init: ((a0: bigint, a1: SimWorld) => [S, SimWorld]), stepFn: ((a0: SimEvent, a1: S, a2: SimWorld) => [S, SimWorld]), inv: ((a0: S, a1: SimWorld) => string | null)): CheckResult {
    if ((n <= 0n)) {
      return makeCheckresult(true, -1n, 0n, null, "");
    } else {
      const p = init(seed, simWorldNew(seed, cfg));
      const fail = runSeed(seed, steps, head(p), tail(p), stepFn, inv);
      const nextSeed = ((seed === 1152921504606846975n) ? -1152921504606846976n : al_wrap((seed + 1n)));
      if ((fail === null)) {
        return seedsLoop(nextSeed, (n - 1n), steps, cfg, init, stepFn, inv);
      } else {
        return fail;
      }
    }
  }

  /** Workload transitions and invariant are pure callbacks; nil diagnostic means invariant holds. */
  export function chaosCheckSeeds<S>(seed: bigint, n: bigint, steps: bigint, cfg: FaultConfig, init: ((a0: bigint, a1: SimWorld) => [S, SimWorld]), stepFn: ((a0: SimEvent, a1: S, a2: SimWorld) => [S, SimWorld]), inv: ((a0: S, a1: SimWorld) => string | null)): CheckResult {
    return seedsLoop(seed, n, steps, cfg, init, stepFn, inv);
  }

  /** Faults apply before dispatch at-step; delay/drop select queued messages by directed link. */
  export interface FaultOp {
    readonly atStep: bigint;
    readonly kind: string;
    readonly a: string;
    readonly b: string;
    readonly param: bigint;
  }

  /** Replay schedules use nonnegative nondecreasing dispatch indexes, not stable event identities. */
  export type FaultSchedule = readonly FaultOp[];

  /** Shrinker result reports reproduction and predicate evaluations, never claiming global minimality. */
  export interface ShrinkResult {
    readonly reproduced: boolean;
    readonly origLen: bigint;
    readonly minLen: bigint;
    readonly evals: bigint;
    readonly schedule: FaultSchedule;
  }

  /** Rebuild a sorted event queue after delaying or dropping every queued message on a directed link. */
  // local
  function faultQueue(q: readonly SimEvent[], op: FaultOp, out: readonly SimEvent[]): readonly SimEvent[] {
    if ((q === null)) {
      return out;
    } else {
      const ev = head(q);
      const hit = (
        al_eq(simeventKind(ev), sym("msg")) &&
        (al_equal(simeventSrc(ev), faultopA(op)) && al_equal(simeventDst(ev), faultopB(op)))
      );
      if ((al_truthy(hit) && al_eq(faultopKind(op), sym("drop")))) {
        return faultQueue(tail(q), op, out);
      } else if ((al_truthy(hit) && al_eq(faultopKind(op), sym("delay")))) {
        const d = faultopParam(op);
        return faultQueue(tail(q), op, eventInsert(makeSimevent(
          satAddNonneg(simeventDeliverMs(ev), ((d < 0n) ? 0n : d)),
          simeventSeq(ev),
          simeventKind(ev),
          simeventSrc(ev),
          simeventDst(ev),
          simeventPayload(ev)
        ), out, null));
      } else {
        return faultQueue(tail(q), op, eventInsert(ev, out, null));
      }
    }
  }

  /** Apply one explicit injection now; schedule timing belongs to chaos-schedule-step, not this primitive. */
  export function chaosApplyFault(w: SimWorld, op: FaultOp): SimWorld {
    const k = faultopKind(op);
    const a = faultopA(op);
    const b = faultopB(op);
    const p = faultopParam(op);
    if (al_eq(k, sym("partition"))) {
      return chaosPartition(w, a, b);
    } else if (al_eq(k, sym("partition-oneway"))) {
      return chaosPartitionOneway(w, a, b);
    } else if (al_eq(k, sym("heal-oneway"))) {
      return chaosHealOneway(w, a, b);
    } else if (al_eq(k, sym("heal"))) {
      return chaosHeal(w, a, b);
    } else if (al_eq(k, sym("heal-all"))) {
      return chaosHealAll(w);
    } else if (al_eq(k, sym("crash"))) {
      return chaosCrash(w, a);
    } else if (al_eq(k, sym("restart"))) {
      return chaosRestart(w, a);
    } else if (al_eq(k, sym("skew"))) {
      return simWorldSetSkew(w, a, p);
    } else if (al_eq(k, sym("inject"))) {
      return record(simWorldScheduleTimer(w, p, a, b), sym("inject"), a, a, al_str([p, b]));
    } else if ((al_eq(k, sym("drop")) || al_eq(k, sym("delay")))) {
      return record(setQueue(w, faultQueue(simworldQueue(w), op, null), simworldRng(w), simworldNextSeq(w)), k, a, b, al_str(p));
    } else {
      throw new Error(("chaos-apply-fault: unknown kind " + al_str(k)));
    }
  }

  /** Reject malformed ordering rather than silently re-timing a fault hidden behind a later index. */
  // local
  function validateSchedule(sched: FaultSchedule, previous: bigint): boolean {
    if ((sched === null)) {
      return true;
    } else {
      const atStep = faultopAtStep(head(sched));
      if ((atStep < previous)) {
        throw new Error("chaos schedule: indexes must be nonnegative and nondecreasing");
      } else {
        return validateSchedule(tail(sched), atStep);
      }
    }
  }

  /** Apply the validated due prefix, preserving order for equal dispatch indexes. */
  // local
  function applyDue(w: SimWorld, sched: FaultSchedule): [FaultSchedule, SimWorld] {
    if (((sched === null) || (faultopAtStep(head(sched)) > simworldStep(w)))) {
      return cons(sched, w);
    } else {
      return applyDue(chaosApplyFault(w, head(sched)), tail(sched));
    }
  }

  /** Apply all due faults without dispatching; retained indexes refer to the reduced run's dispatch count. */
  export function chaosScheduleStep(w: SimWorld, sched: FaultSchedule): [FaultSchedule, SimWorld] {
    validateSchedule(sched, 0n);
    return applyDue(w, sched);
  }

  /** Remove a contiguous list interval without changing retained fault dispatch indexes. */
  // local
  function removeRange(xs: FaultSchedule, lo: bigint, hi: bigint, idx: bigint, acc: FaultSchedule): FaultSchedule {
    if ((xs === null)) {
      return reverse(acc);
    } else {
      return removeRange(tail(xs), lo, hi, (idx + 1n), (((idx >= lo) && (idx < hi)) ? acc : cons(head(xs), acc)));
    }
  }

  /** Extract a contiguous chunk for the subset phase of ddmin. */
  // local
  function takeRange(xs: FaultSchedule, lo: bigint, hi: bigint, idx: bigint, acc: FaultSchedule): FaultSchedule {
    if (((xs === null) || (idx >= hi))) {
      return reverse(acc);
    } else {
      return takeRange(tail(xs), lo, hi, (idx + 1n), ((idx >= lo) ? cons(head(xs), acc) : acc));
    }
  }

  /** Test subsets then complements; nil is only a miss because empty failure is checked before ddmin. */
  // local
  function tryChunks(xs: FaultSchedule, n: bigint, idx: bigint, subset: boolean, evals: bigint, pred: ((a0: FaultSchedule) => boolean)): [FaultSchedule | null, bigint] {
    if ((idx >= n)) {
      return cons(null, evals);
    } else {
      const total = al_len(xs);
      const lo = al_div((total * idx), n);
      const hi = al_div((total * (idx + 1n)), n);
      const cand = (al_truthy(subset) ? takeRange(xs, lo, hi, 0n, null) : removeRange(xs, lo, hi, 0n, null));
      if (al_truthy(pred(cand))) {
        return cons(cand, (evals + 1n));
      } else {
        return tryChunks(xs, n, (idx + 1n), subset, (evals + 1n), pred);
      }
    }
  }

  /** Refine binary partitions until every single deletion is tested on the final failing sequence. */
  // local
  function ddmin(xs: FaultSchedule, n: bigint, orig: bigint, evals: bigint, pred: ((a0: FaultSchedule) => boolean)): ShrinkResult {
    const total = al_len(xs);
    if ((total <= 1n)) {
      return makeShrinkresult(true, orig, total, evals, xs);
    } else {
      const gran = ((n > total) ? total : n);
      const sub = tryChunks(xs, gran, 0n, true, evals, pred);
      if ((!(head(sub) === null))) {
        return ddmin(head(sub), 2n, orig, tail(sub), pred);
      } else {
        const comp = ((gran === 2n) ? cons(null, tail(sub)) : tryChunks(xs, gran, 0n, null, tail(sub), pred));
        if ((!(head(comp) === null))) {
          return ddmin(head(comp), ((gran > 2n) ? (gran - 1n) : 2n), orig, tail(comp), pred);
        } else if ((gran < total)) {
          return ddmin(xs, (gran * 2n), orig, tail(comp), pred);
        } else {
          return makeShrinkresult(true, orig, total, tail(comp), xs);
        }
      }
    }
  }

  /** The pure predicate must identify the SAME violation, not just any failure. Result is 1-minimal. */
  export function chaosShrink(sched: FaultSchedule, pred: ((a0: FaultSchedule) => boolean)): ShrinkResult {
    validateSchedule(sched, 0n);
    const orig = al_len(sched);
    if ((!al_truthy(pred(sched)))) {
      return makeShrinkresult(null, orig, orig, 1n, sched);
    } else if ((sched === null)) {
      return makeShrinkresult(true, 0n, 0n, 1n, null);
    } else if (al_truthy(pred(null))) {
      return makeShrinkresult(true, orig, 0n, 2n, null);
    } else {
      return ddmin(sched, 2n, orig, 2n, pred);
    }
  }

  /** Routed application envelope shared by all registered actors. */
  export interface ChaosEnvelope {
    readonly from: string;
    readonly to_2: string;
    readonly payload: string;
  }

  /** Wave-T9A typed target mailbox, never an erased pid. */
  export type ChaosNodePid = Pid<ChaosEnvelope>;

  /** Live routing counters count attempted delivery, drops, partition blocks, delayed sends, and dead targets. */
  export interface ChaosProxyStats {
    readonly delivered: bigint;
    readonly dropped: bigint;
    readonly partitioned: bigint;
    readonly delayed: bigint;
    readonly droppedDead: bigint;
  }

  /** Correlated control acknowledgement carrying the caller's request ref and status tag. */
  export interface ChaosProxyAck {
    readonly ref: bigint;
    readonly status: string;
  }

  /** Correlated stats response carrying the caller's request ref and counter snapshot. */
  export interface ChaosProxyStatsReply {
    readonly ref: bigint;
    readonly stats: ChaosProxyStats;
  }

  /** Control response mailbox is separate from the target application mailbox. */
  export type ChaosProxyReply = ChaosProxyAck | ChaosProxyStatsReply;

  /** Typed live proxy protocol; serialized controls form barriers for earlier sends from the same caller. */
  export type ChaosProxyMsg = { tag: "ProxyRegister"; name: string; target: ChaosNodePid; ref: bigint; replyTo: Pid<ChaosProxyReply> } | { tag: "ProxySend"; from: string; to_2: string; payload: string } | { tag: "ProxyPartition"; a: string; b: string; ref: bigint; replyTo: Pid<ChaosProxyReply> } | { tag: "ProxyPartitionOneway"; a: string; b: string; ref: bigint; replyTo: Pid<ChaosProxyReply> } | { tag: "ProxyHeal"; a: string; b: string; ref: bigint; replyTo: Pid<ChaosProxyReply> } | { tag: "ProxyHealOneway"; a: string; b: string; ref: bigint; replyTo: Pid<ChaosProxyReply> } | { tag: "ProxyStats"; ref: bigint; replyTo: Pid<ChaosProxyReply> } | { tag: "ProxyStop"; ref: bigint; replyTo: Pid<ChaosProxyReply> };
  export function ProxyRegister(name: string, target: ChaosNodePid, ref: bigint, replyTo: Pid<ChaosProxyReply>): ChaosProxyMsg { return { tag: "ProxyRegister", name, target, ref, replyTo }; }
  export function ProxySend(from: string, to_2: string, payload: string): ChaosProxyMsg { return { tag: "ProxySend", from, to_2, payload }; }
  export function ProxyPartition(a: string, b: string, ref: bigint, replyTo: Pid<ChaosProxyReply>): ChaosProxyMsg { return { tag: "ProxyPartition", a, b, ref, replyTo }; }
  export function ProxyPartitionOneway(a: string, b: string, ref: bigint, replyTo: Pid<ChaosProxyReply>): ChaosProxyMsg { return { tag: "ProxyPartitionOneway", a, b, ref, replyTo }; }
  export function ProxyHeal(a: string, b: string, ref: bigint, replyTo: Pid<ChaosProxyReply>): ChaosProxyMsg { return { tag: "ProxyHeal", a, b, ref, replyTo }; }
  export function ProxyHealOneway(a: string, b: string, ref: bigint, replyTo: Pid<ChaosProxyReply>): ChaosProxyMsg { return { tag: "ProxyHealOneway", a, b, ref, replyTo }; }
  export function ProxyStats(ref: bigint, replyTo: Pid<ChaosProxyReply>): ChaosProxyMsg { return { tag: "ProxyStats", ref, replyTo }; }
  export function ProxyStop(ref: bigint, replyTo: Pid<ChaosProxyReply>): ChaosProxyMsg { return { tag: "ProxyStop", ref, replyTo }; }

  /** Typed proxy actor mailbox. */
  export type ChaosProxyPid = Pid<ChaosProxyMsg>;

  /** Pending live envelope priority; wall deadlines are not a deterministic replay guarantee. */
  export interface ProxyPending {
    readonly dueMs: bigint;
    readonly seq: bigint;
    readonly from: string;
    readonly to_2: string;
    readonly payload: string;
  }

  /** Isolate host time at the live adapter boundary. */
  // local
  /** @caps !io */
  function wallMs(): bigint {
    return al_div(sysTimeNs(), 1000000n);
  }

  /** Mint a monotonic positive fixnum correlation token for synchronous proxy controls. */
  // local
  /** @caps !io */
  function freshRef(): bigint {
    const v = (sysTimeNs() & 1152921504606846975n);
    if ((v === 0n)) {
      return 1n;
    } else {
      return v;
    }
  }

  /** Stable deadline insertion for seeded delays. */
  // local
  function pendingInsert(ev: ProxyPending, q: readonly ProxyPending[], acc: readonly ProxyPending[]): readonly ProxyPending[] {
    if ((q === null)) {
      return revAppend(acc, [ev]);
    } else if ((proxypendingDueMs(ev) < proxypendingDueMs(head(q)))) {
      return revAppend(acc, cons(ev, q));
    } else {
      return pendingInsert(ev, tail(q), cons(head(q), acc));
    }
  }

  /** Evict every node alias pointing to a dead pid and mark those names as dead. */
  // local
  function evictDeadKeys<M>(ks: readonly string[], deadPid: Pid<M>, nodes: ReadonlyMap<string, ChaosNodePid>, dead: ReadonlyMap<string, boolean>): [ReadonlyMap<string, ChaosNodePid>, ReadonlyMap<string, boolean>] {
    if ((ks === null)) {
      return cons(nodes, dead);
    } else {
      const k = head(ks);
      if (al_equal(nodes.get(k), deadPid)) {
        return evictDeadKeys(tail(ks), deadPid, mapDel(nodes, k), mapPut(dead, k, true));
      } else {
        return evictDeadKeys(tail(ks), deadPid, nodes, dead);
      }
    }
  }

  /** Non-blockingly process all queued monitor DOWN notices before routing or flushing messages. */
  // local
  /** @caps !actors */
  function drainDowns(nodes: ReadonlyMap<string, ChaosNodePid>, dead: ReadonlyMap<string, boolean>): [ReadonlyMap<string, ChaosNodePid>, ReadonlyMap<string, boolean>] {
    const __xar_msg = recvTimeout(0n); // recv-match
    if (__xar_msg === null) {
      return cons(nodes, dead);
    } else {
      const __xar_m = __xar_msg[1];
      if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
        const p = head(tail(__xar_m));
        const _reason = head(tail(tail(__xar_m)));
        if (al_truthy(pidp(p))) {
          const next = evictDeadKeys(mapKeys(nodes), p, nodes, dead);
          return drainDowns(head(next), tail(next));
        }
      }
      if ((isPair(__xar_m) && (head(__xar_m) === sym(":down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (isPair(tail(tail(tail(__xar_m)))) && true && (tail(tail(tail(tail(__xar_m)))) === null)))))) {
        const _ref = head(tail(__xar_m));
        const p = head(tail(tail(__xar_m)));
        const _reason = head(tail(tail(tail(__xar_m))));
        if (al_truthy(pidp(p))) {
          const next = evictDeadKeys(mapKeys(nodes), p, nodes, dead);
          return drainDowns(head(next), tail(next));
        }
      }
      return null;
    }
  }

  /** Attempt delivery only to live, unpartitioned targets; dead targets increment dropped-dead. */
  // local
  /** @caps (!actors !try) */
  function deliver(nodes: ReadonlyMap<string, ChaosNodePid>, dead: ReadonlyMap<string, boolean>, parts: ReadonlyMap<string, boolean>, st: ChaosProxyStats, a: string, b: string, payload: string): ChaosProxyStats {
    const d = chaosproxystatsDelivered(st);
    const dr = chaosproxystatsDropped(st);
    const p = chaosproxystatsPartitioned(st);
    const dl = chaosproxystatsDelayed(st);
    const dd = chaosproxystatsDroppedDead(st);
    if (al_truthy(al_map_get_or(parts, linkKey(a, b), null))) {
      return makeChaosproxystats(d, dr, (p + 1n), dl, dd);
    } else if ((!nodes.has(b))) {
      if (al_truthy(al_map_get_or(dead, b, null))) {
        return makeChaosproxystats(d, dr, p, dl, (dd + 1n));
      } else {
        return makeChaosproxystats(d, (dr + 1n), p, dl, dd);
      }
    } else {
      const res = xaTry(
        (() => {
          return send(nodes.get(b), makeChaosenvelope(a, b, payload));
        })
      );
      if (al_eq(al_at(res, 0n), sym("ok"))) {
        return makeChaosproxystats((d + 1n), dr, p, dl, dd);
      } else {
        return makeChaosproxystats(d, dr, p, dl, (dd + 1n));
      }
    }
  }

  /** Flush due envelopes before receiving the next control, rechecking partitions and liveness on arrival. */
  // local
  /** @caps (!actors !try) */
  function flush(now: bigint, q: readonly ProxyPending[], nodes: ReadonlyMap<string, ChaosNodePid>, dead: ReadonlyMap<string, boolean>, parts: ReadonlyMap<string, boolean>, st: ChaosProxyStats): [readonly ProxyPending[], ChaosProxyStats] {
    if (((q === null) || (proxypendingDueMs(head(q)) > now))) {
      return cons(q, st);
    } else {
      const ev = head(q);
      return flush(now, tail(q), nodes, dead, parts, deliver(nodes, dead, parts, st, proxypendingFrom(ev), proxypendingTo(ev), proxypendingPayload(ev)));
    }
  }

  /** Tail-position recv-match loop routes deterministic decisions; live wall-time interleavings are not replayable. */
  // local
  /** @caps (!io !actors !try) */
  function proxyLoop(rng: ChaosRng, cfg: FaultConfig, nodes: ReadonlyMap<string, ChaosNodePid>, dead: ReadonlyMap<string, boolean>, parts: ReadonlyMap<string, boolean>, q: readonly ProxyPending[], seq: bigint, stats: ChaosProxyStats): string {
    const drained = drainDowns(nodes, dead);
    const liveNodes = head(drained);
    const deadNodes = tail(drained);
    const now = wallMs();
    const f = flush(now, q, liveNodes, deadNodes, parts, stats);
    const pending = head(f);
    const st = tail(f);
    const wait = (
      (pending === null)
        ? 5000n
        : (() => {
          const d = (proxypendingDueMs(head(pending)) - now);
          if ((d <= 0n)) {
            return 1n;
          } else if ((d > 5000n)) {
            return 5000n;
          } else {
            return d;
          }
        })()
    );
    const __xar_msg = recvTimeout(wait); // recv-match
    if (__xar_msg === null) {
      return proxyLoop(rng, cfg, liveNodes, deadNodes, parts, pending, seq, st);
    } else {
      const __xar_m = __xar_msg[1];
      if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
        const p = head(tail(__xar_m));
        const _reason = head(tail(tail(__xar_m)));
        if (al_truthy(pidp(p))) {
          const next = evictDeadKeys(mapKeys(liveNodes), p, liveNodes, deadNodes);
          return proxyLoop(rng, cfg, head(next), tail(next), parts, pending, seq, st);
        }
      }
      if ((isPair(__xar_m) && (head(__xar_m) === sym(":down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (isPair(tail(tail(tail(__xar_m)))) && true && (tail(tail(tail(tail(__xar_m)))) === null)))))) {
        const _ref = head(tail(__xar_m));
        const p = head(tail(tail(__xar_m)));
        const _reason = head(tail(tail(tail(__xar_m))));
        if (al_truthy(pidp(p))) {
          const next = evictDeadKeys(mapKeys(liveNodes), p, liveNodes, deadNodes);
          return proxyLoop(rng, cfg, head(next), tail(next), parts, pending, seq, st);
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ProxyRegister")) {
        const name = __xar_m.name;
        const target = __xar_m.target;
        const ref = __xar_m.ref;
        const reply = __xar_m.replyTo;
        if ((liveNodes.has(name) && al_equal(liveNodes.get(name), target))) {
          null;
        } else {
          monitor(target);
        }
        const next = drainDowns(mapPut(liveNodes, name, target), mapDel(deadNodes, name));
        send(reply, makeChaosproxyack(ref, sym("ok")));
        return proxyLoop(rng, cfg, head(next), tail(next), parts, pending, seq, st);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ProxyPartition")) {
        const a = __xar_m.a;
        const b = __xar_m.b;
        const ref = __xar_m.ref;
        const reply = __xar_m.replyTo;
        send(reply, makeChaosproxyack(ref, sym("ok")));
        return proxyLoop(rng, cfg, liveNodes, deadNodes, mapPut(mapPut(parts, linkKey(a, b), true), linkKey(b, a), true), pending, seq, st);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ProxyPartitionOneway")) {
        const a = __xar_m.a;
        const b = __xar_m.b;
        const ref = __xar_m.ref;
        const reply = __xar_m.replyTo;
        send(reply, makeChaosproxyack(ref, sym("ok")));
        return proxyLoop(rng, cfg, liveNodes, deadNodes, mapPut(parts, linkKey(a, b), true), pending, seq, st);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ProxyHeal")) {
        const a = __xar_m.a;
        const b = __xar_m.b;
        const ref = __xar_m.ref;
        const reply = __xar_m.replyTo;
        send(reply, makeChaosproxyack(ref, sym("ok")));
        return proxyLoop(rng, cfg, liveNodes, deadNodes, mapDel(mapDel(parts, linkKey(a, b)), linkKey(b, a)), pending, seq, st);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ProxyHealOneway")) {
        const a = __xar_m.a;
        const b = __xar_m.b;
        const ref = __xar_m.ref;
        const reply = __xar_m.replyTo;
        send(reply, makeChaosproxyack(ref, sym("ok")));
        return proxyLoop(rng, cfg, liveNodes, deadNodes, mapDel(parts, linkKey(a, b)), pending, seq, st);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ProxyStats")) {
        const ref = __xar_m.ref;
        const reply = __xar_m.replyTo;
        send(reply, makeChaosproxystatsreply(ref, st));
        return proxyLoop(rng, cfg, liveNodes, deadNodes, parts, pending, seq, st);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ProxyStop")) {
        const ref = __xar_m.ref;
        const reply = __xar_m.replyTo;
        send(reply, makeChaosproxyack(ref, sym("stopped")));
        return sym("stopped");
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "ProxySend")) {
        const a = __xar_m.from;
        const b = __xar_m.to_2;
        const payload = __xar_m.payload;
        if (al_truthy(al_map_get_or(parts, linkKey(a, b), null))) {
          return proxyLoop(rng, cfg, liveNodes, deadNodes, parts, pending, seq, makeChaosproxystats(
            chaosproxystatsDelivered(st),
            chaosproxystatsDropped(st),
            (chaosproxystatsPartitioned(st) + 1n),
            chaosproxystatsDelayed(st),
            chaosproxystatsDroppedDead(st)
          ));
        } else {
          const dr = chaosRngProb(rng, faultconfigDropPct(cfg));
          if (al_truthy(head(dr))) {
            return proxyLoop(tail(dr), cfg, liveNodes, deadNodes, parts, pending, seq, makeChaosproxystats(
              chaosproxystatsDelivered(st),
              (chaosproxystatsDropped(st) + 1n),
              chaosproxystatsPartitioned(st),
              chaosproxystatsDelayed(st),
              chaosproxystatsDroppedDead(st)
            ));
          } else {
            const delay = sampleDelay(tail(dr), cfg);
            if ((head(delay) <= 0n)) {
              return proxyLoop(tail(delay), cfg, liveNodes, deadNodes, parts, pending, seq, deliver(liveNodes, deadNodes, parts, st, a, b, payload));
            } else {
              return proxyLoop(tail(delay), cfg, liveNodes, deadNodes, parts, pendingInsert(makeProxypending(satAddNonneg(wallMs(), head(delay)), seq, a, b, payload), pending, null), (seq + 1n), makeChaosproxystats(
                chaosproxystatsDelivered(st),
                chaosproxystatsDropped(st),
                chaosproxystatsPartitioned(st),
                (chaosproxystatsDelayed(st) + 1n),
                chaosproxystatsDroppedDead(st)
              ));
            }
          }
        }
      }
      return null;
    }
  }

  /** Spawn a typed live green-actor proxy. Duplicate probability is simulator-only in this adapter. */
  /** @caps (!io !actors !try) */
  export function chaosProxyStart(seed: bigint, cfg: FaultConfig): ChaosProxyPid {
    return spawn(
      (() => {
        return proxyLoop(chaosRngNew(seed), cfg, new Map(), new Map(), new Map(), null, 0n, makeChaosproxystats(0n, 0n, 0n, 0n, 0n));
      }),
      null
    );
  }

  /** Await a correlated control acknowledgement matching both the minted ref and expected status tag. */
  // local
  /** @caps !actors */
  function awaitAck(ref: bigint, expected: string): boolean {
    const __xar_msg = recvTimeout(5000n); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if (isStruct(__xar_m, "ChaosProxyAck")) {
        const r = __xar_m.ref;
        const status = __xar_m.status;
        if (((r === ref) && al_eq(status, expected))) {
          return true;
        }
      }
      return null;
    }
  }

  /** Register or replace a typed target; correlates the reply with a fresh monotonic ref. */
  /** @caps (!io !actors) */
  export function chaosProxyRegister(proxy: ChaosProxyPid, name: string, target: ChaosNodePid): boolean {
    const ref = freshRef();
    send(proxy, ProxyRegister(name, target, ref, self()));
    return awaitAck(ref, sym("ok"));
  }

  /** Submit an envelope; true reflects runtime send invocation, not proxy liveness or target receipt. */
  /** @caps !actors */
  export function chaosProxySend(proxy: ChaosProxyPid, a: string, b: string, payload: string): boolean {
    send(proxy, ProxySend(a, b, payload));
    return true;
  }

  /** Acknowledge installation of a bidirectional live partition using a correlated ref. */
  /** @caps (!io !actors) */
  export function chaosProxyPartition(proxy: ChaosProxyPid, a: string, b: string): boolean {
    const ref = freshRef();
    send(proxy, ProxyPartition(a, b, ref, self()));
    return awaitAck(ref, sym("ok"));
  }

  /** Acknowledge installation of a one-way live partition (a -> b only) using a correlated ref. */
  /** @caps (!io !actors) */
  export function chaosProxyPartitionOneway(proxy: ChaosProxyPid, a: string, b: string): boolean {
    const ref = freshRef();
    send(proxy, ProxyPartitionOneway(a, b, ref, self()));
    return awaitAck(ref, sym("ok"));
  }

  /** Acknowledge healing both directed live links using a correlated ref. */
  /** @caps (!io !actors) */
  export function chaosProxyHeal(proxy: ChaosProxyPid, a: string, b: string): boolean {
    const ref = freshRef();
    send(proxy, ProxyHeal(a, b, ref, self()));
    return awaitAck(ref, sym("ok"));
  }

  /** Acknowledge healing a single directed live link (a -> b only) using a correlated ref. */
  /** @caps (!io !actors) */
  export function chaosProxyHealOneway(proxy: ChaosProxyPid, a: string, b: string): boolean {
    const ref = freshRef();
    send(proxy, ProxyHealOneway(a, b, ref, self()));
    return awaitAck(ref, sym("ok"));
  }

  /** Read current counters via correlated ref; negative counters signal a control timeout. */
  /** @caps (!io !actors) */
  export function chaosProxyStats(proxy: ChaosProxyPid): ChaosProxyStats {
    const ref = freshRef();
    send(proxy, ProxyStats(ref, self()));
    const __xar_msg = recvTimeout(5000n); // recv-match
    if (__xar_msg === null) {
      return makeChaosproxystats(-1n, -1n, -1n, -1n, -1n);
    } else {
      const __xar_m = __xar_msg[1];
      if (isStruct(__xar_m, "ChaosProxyStatsReply")) {
        const r = __xar_m.ref;
        const st = __xar_m.stats;
        if ((r === ref)) {
          return st;
        }
      }
      return null;
    }
  }

  /** Stop drops outstanding delayed messages and acknowledges loop termination via correlated ref. */
  /** @caps (!io !actors) */
  export function chaosProxyStop(proxy: ChaosProxyPid): boolean {
    const ref = freshRef();
    send(proxy, ProxyStop(ref, self()));
    return awaitAck(ref, sym("stopped"));
  }

}

