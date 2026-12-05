// [Alien pure view (js) | 91 fns, 16 structs | 16 effectful]
// effects: spawn=1
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a, b) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
const al_eq = (a, b) => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a, b) { // equal: structural; returns true or null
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
function al_bytes(s) { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out = [];
  for (const ch of s) {
    const c = ch.codePointAt(0);
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_idx(i) { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_at(v, i) { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_len(v) { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_map_get_or(m, k, d) { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
function al_div(a, b) { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}
function al_mod(a, b) { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/**
 * Deterministic concurrency simulation and schedule reduction, with an opt-in live ACR proxy.
 * Pure simulation has no host dependencies. Live routing requires --acr and !actors/!io.
 */
// module acr_chaos

// export: chaosrng, chaosrng-hi, chaosrng-lo, chaos-rng-splitmix, chaos-rng-new, chaos-rng-next64, chaos-rng-next, chaos-rng-range, chaos-rng-prob, chaos-rng-chance, simtimer, simclock, simtimer-fire-ms, simtimer-seq, simtimer-node, simtimer-tag, simtimer-payload, simclock-next-seq, sim-clock-new, sim-clock-now, sim-clock-pending, sim-clock-schedule, sim-clock-schedule-at, sim-clock-pop, sim-clock-advance, chaos-clock-cancel, faultconfig, simevent, traceentry, simtrace, simworld, checkresult, simevent-deliver-ms, simevent-seq, simevent-kind, simevent-src, simevent-dst, simevent-payload, traceentry-step, traceentry-virtual-ms, traceentry-kind, traceentry-src, traceentry-dst, traceentry-payload, checkresult-ok, checkresult-seed, checkresult-step, checkresult-trace, checkresult-detail, fault-config-default, fault-config-make, sim-world-new, sim-world-now, sim-world-step-count, sim-world-pending, sim-world-trace, sim-world-set-skew, sim-world-node-time, sim-world-send, sim-world-schedule-timer, sim-world-step, chaos-partition, chaos-partition-oneway, chaos-heal, chaos-heal-oneway, chaos-heal-all, chaos-is-partitioned, chaos-crash, chaos-restart, chaos-is-crashed, sim-trace-equal, sim-trace-format, chaos-check-seeds, faultop, faultschedule, shrinkresult, make-faultop, faultop-at-step, faultop-kind, faultop-a, faultop-b, faultop-param, shrinkresult-reproduced, shrinkresult-orig-len, shrinkresult-min-len, shrinkresult-evals, shrinkresult-schedule, chaos-apply-fault, chaos-schedule-step, chaos-shrink, chaosenvelope, make-chaosenvelope, chaosnodepid, chaosproxystats, chaosproxyack, chaosproxystatsreply, chaosproxyreply, chaosproxymsg, chaosproxypid, chaosenvelope-from, chaosenvelope-to, chaosenvelope-payload, chaosproxystats-delivered, chaosproxystats-dropped, chaosproxystats-partitioned, chaosproxystats-delayed, chaosproxystats-dropped-dead, chaos-proxy-start, chaos-proxy-register, chaos-proxy-send, chaos-proxy-partition, chaos-proxy-partition-oneway, chaos-proxy-heal, chaos-proxy-heal-oneway, chaos-proxy-stats, chaos-proxy-stop

/** SplitMix64 state uses two unsigned 32-bit limbs, avoiding raw-i64 struct range guards. */
class AcrChaos__ChaosRng {
  constructor(hi, lo) {
    this.hi = hi;
    this.lo = lo;
    Object.freeze(this);
  }
}

/** XOR two unsigned 64-bit words, keeping each limb fixnum-safe. */
// local
/** @param {AcrChaos__ChaosRng} a @param {AcrChaos__ChaosRng} b @returns {AcrChaos__ChaosRng} */
function acr_chaos__xor64(a, b) {
  return acr_chaos__makeChaosrng(
    (acr_chaos__chaosrngHi(a) ^ acr_chaos__chaosrngHi(b)),
    (acr_chaos__chaosrngLo(a) ^ acr_chaos__chaosrngLo(b))
  );
}

/** Logical right shift by 1..31 bits across the unsigned limb boundary. */
// local
/** @param {AcrChaos__ChaosRng} a @param {bigint} n @returns {AcrChaos__ChaosRng} */
function acr_chaos__shr64(a, n) {
  return acr_chaos__makeChaosrng(
    (acr_chaos__chaosrngHi(a) >> (n & 63n)),
    ((acr_chaos__chaosrngLo(a) >> (n & 63n)) | (al_wrap((acr_chaos__chaosrngHi(a) << (al_wrap((32n - n)) & 63n))) & 4294967295n))
  );
}

/** Multiply modulo 2^64 using 16-bit schoolbook limbs; intermediates fit in 34 bits. */
// local
/** @param {AcrChaos__ChaosRng} a @param {AcrChaos__ChaosRng} b @returns {AcrChaos__ChaosRng} */
function acr_chaos__mul64(a, b) {
  const a0 = (acr_chaos__chaosrngLo(a) & 65535n);
  const a1 = (acr_chaos__chaosrngLo(a) >> 16n);
  const a2 = (acr_chaos__chaosrngHi(a) & 65535n);
  const a3 = (acr_chaos__chaosrngHi(a) >> 16n);
  const b0 = (acr_chaos__chaosrngLo(b) & 65535n);
  const b1 = (acr_chaos__chaosrngLo(b) >> 16n);
  const b2 = (acr_chaos__chaosrngHi(b) & 65535n);
  const b3 = (acr_chaos__chaosrngHi(b) >> 16n);
  const c0 = (a0 * b0);
  const c1 = ((a1 * b0) + (a0 * b1) + (c0 >> 16n));
  const c2 = ((a2 * b0) + (a1 * b1) + (a0 * b2) + (c1 >> 16n));
  const c3 = ((a3 * b0) + (a2 * b1) + (a1 * b2) + (a0 * b3) + (c2 >> 16n));
  return acr_chaos__makeChaosrng(
    ((c2 & 65535n) | al_wrap(((c3 & 65535n) << 16n))),
    ((c0 & 65535n) | al_wrap(((c1 & 65535n) << 16n)))
  );
}

/** Standard SplitMix64 avalanche with the published multipliers and logical shifts. */
// local
/** @param {AcrChaos__ChaosRng} z @returns {AcrChaos__ChaosRng} */
function acr_chaos__mix64(z) {
  const a = acr_chaos__mul64(acr_chaos__xor64(z, acr_chaos__shr64(z, 30n)), acr_chaos__makeChaosrng(3210233709n, 484763065n));
  const b = acr_chaos__mul64(acr_chaos__xor64(a, acr_chaos__shr64(a, 27n)), acr_chaos__makeChaosrng(2496678331n, 321982955n));
  return acr_chaos__xor64(b, acr_chaos__shr64(b, 31n));
}

/** Preserve signed seed bits, sign-extending negative guarded Alien i64 seeds into 64-bit state. */
/** @param {bigint} seed @returns {AcrChaos__ChaosRng} */
function acr_chaos__chaosRngNew(seed) {
  return acr_chaos__makeChaosrng(((seed >> 32n) & 4294967295n), (seed & 4294967295n));
}

/** Add the SplitMix64 Weyl increment with explicit carry and modulo-32-bit limb masking. */
// local
/** @param {AcrChaos__ChaosRng} rng @returns {AcrChaos__ChaosRng} */
function acr_chaos__advance64(rng) {
  const lo = (acr_chaos__chaosrngLo(rng) + 2135587861n);
  return acr_chaos__makeChaosrng(
    ((acr_chaos__chaosrngHi(rng) + 2654435769n + (lo >> 32n)) & 4294967295n),
    (lo & 4294967295n)
  );
}

/** Expose the exact first standard unsigned SplitMix64 output as (hi, lo) limbs. */
/** @param {bigint} seed @returns {AcrChaos__ChaosRng} */
function acr_chaos__chaosRngSplitmix(seed) {
  return acr_chaos__mix64(acr_chaos__advance64(acr_chaos__chaosRngNew(seed)));
}

/** Return the exact unsigned 64-bit output limbs plus next state, without losing low output bits. */
/** @param {AcrChaos__ChaosRng} rng @returns {[AcrChaos__ChaosRng, AcrChaos__ChaosRng]} */
function acr_chaos__chaosRngNext64(rng) {
  const s = acr_chaos__advance64(rng);
  return cons(acr_chaos__mix64(s), s);
}

/** Advance the full 64-bit stream; return its top 60 bits as a guarded fixnum sample plus next state. */
/** @param {AcrChaos__ChaosRng} rng @returns {[bigint, AcrChaos__ChaosRng]} */
function acr_chaos__chaosRngNext(rng) {
  const p = acr_chaos__chaosRngNext64(rng);
  const out = head(p);
  return cons((al_wrap((acr_chaos__chaosrngHi(out) << 28n)) | (acr_chaos__chaosrngLo(out) >> 4n)), tail(p));
}

/** Reject the short modulo tail so bounded fixnum samples are unbiased. */
// local
/** @param {AcrChaos__ChaosRng} rng @param {bigint} lo @param {bigint} span @param {bigint} limit @returns {[bigint, AcrChaos__ChaosRng]} */
function acr_chaos__rangeLoop(rng, lo, span, limit) {
  const p = acr_chaos__chaosRngNext(rng);
  if ((head(p) <= limit)) {
    return cons((lo + al_mod(head(p), span)), tail(p));
  } else {
    return acr_chaos__rangeLoop(tail(p), lo, span, limit);
  }
}

/** Sample inclusive fixnum bounds; spans exceeding the guarded fixnum maximum fail explicitly. */
/** @param {AcrChaos__ChaosRng} rng @param {bigint} lo @param {bigint} hi @returns {[bigint, AcrChaos__ChaosRng]} */
function acr_chaos__chaosRngRange(rng, lo, hi) {
  if ((hi <= lo)) {
    return cons(lo, rng);
  } else {
    const span = ((hi - lo) + 1n);
    if ((span > 1152921504606846975n)) {
      throw new Error("chaos-rng-range: span exceeds fixnum maximum");
    } else {
      return acr_chaos__rangeLoop(rng, lo, span, ((al_div(1152921504606846976n, span) * span) - 1n));
    }
  }
}

/** Sample a clamped percent probability; endpoints consume no randomness. */
/** @param {AcrChaos__ChaosRng} rng @param {bigint} pct @returns {[boolean, AcrChaos__ChaosRng]} */
function acr_chaos__chaosRngProb(rng, pct) {
  if ((pct <= 0n)) {
    return cons(null, rng);
  } else if ((pct >= 100n)) {
    return cons(true, rng);
  } else {
    const p = acr_chaos__chaosRngRange(rng, 0n, 99n);
    return cons(al_bool((head(p) < pct)), tail(p));
  }
}

/** Sample a clamped per-thousand probability; endpoints consume no randomness. */
/** @param {AcrChaos__ChaosRng} rng @param {bigint} permille @returns {[boolean, AcrChaos__ChaosRng]} */
function acr_chaos__chaosRngChance(rng, permille) {
  if ((permille <= 0n)) {
    return cons(null, rng);
  } else if ((permille >= 1000n)) {
    return cons(true, rng);
  } else {
    const p = acr_chaos__chaosRngRange(rng, 0n, 999n);
    return cons(al_bool((head(p) < permille)), tail(p));
  }
}

/** Stable priority timer entry; seq breaks equal-deadline ties in insertion order. */
class AcrChaos__SimTimer {
  constructor(fireMs, seq, node, tag, payload) {
    this.fireMs = fireMs;
    this.seq = seq;
    this.node = node;
    this.tag = tag;
    this.payload = payload;
    Object.freeze(this);
  }
}

/** Immutable monotonic time and sorted timer queue, advancing directly to the next deadline. */
class AcrChaos__SimClock {
  constructor(nowMs, nextSeq, queue) {
    this.nowMs = nowMs;
    this.nextSeq = nextSeq;
    this.queue = queue;
    Object.freeze(this);
  }
}

/** Restore a scanned reverse prefix without non-tail recursion. */
// local
/** @template A @param {readonly A[]} pre @param {readonly A[]} xs @returns {readonly A[]} */
function acr_chaos__revAppend(pre, xs) {
  if ((pre === null)) {
    return xs;
  } else {
    return acr_chaos__revAppend(tail(pre), cons(head(pre), xs));
  }
}

/** Stable priority insertion keeps all timer deadlines ordered. */
// local
/** @param {AcrChaos__SimTimer} item @param {readonly AcrChaos__SimTimer[]} q @param {readonly AcrChaos__SimTimer[]} acc @returns {readonly AcrChaos__SimTimer[]} */
function acr_chaos__timerInsert(item, q, acc) {
  if ((q === null)) {
    return acr_chaos__revAppend(acc, [item]);
  } else if ((acr_chaos__simtimerFireMs(item) < acr_chaos__simtimerFireMs(head(q)))) {
    return acr_chaos__revAppend(acc, cons(item, q));
  } else {
    return acr_chaos__timerInsert(item, tail(q), cons(head(q), acc));
  }
}

/** Add two nonnegative 61-bit fixnums, saturating at i64 max (2^60 - 1) so virtual clocks never overflow. */
// local
/** @param {bigint} a @param {bigint} b @returns {bigint} */
function acr_chaos__satAddNonneg(a, b) {
  if ((b > al_wrap((1152921504606846975n - a)))) {
    return 1152921504606846975n;
  } else {
    return al_wrap((a + b));
  }
}

/** Add a nonnegative virtual clock and a signed skew, saturating at i64 max without BigInt promotion. */
// local
/** @param {bigint} a @param {bigint} b @returns {bigint} */
function acr_chaos__satAddSigned(a, b) {
  if ((b >= 0n)) {
    return acr_chaos__satAddNonneg(a, b);
  } else {
    return al_wrap((a + b));
  }
}

/** Start at a nonnegative virtual millisecond timestamp. */
/** @param {bigint} start @returns {AcrChaos__SimClock} */
function acr_chaos__simClockNew(start) {
  return acr_chaos__makeSimclock(((start < 0n) ? 0n : start), 0n, null);
}

/** Expose the monotonic timestamp, not wall time. */
/** @param {AcrChaos__SimClock} clk @returns {bigint} */
function acr_chaos__simClockNow(clk) {
  return acr_chaos__simclockNowMs(clk);
}

/** Count queued timers, including deadlines already passed by explicit advance. */
/** @param {AcrChaos__SimClock} clk @returns {bigint} */
function acr_chaos__simClockPending(clk) {
  return al_len(acr_chaos__simclockQueue(clk));
}

/** Clamp past deadlines to now and preserve FIFO order for ties. */
/** @param {AcrChaos__SimClock} clk @param {bigint} atMs @param {string} node @param {string} tag @param {string} payload @returns {AcrChaos__SimClock} */
function acr_chaos__simClockScheduleAt(clk, atMs, node, tag, payload) {
  const now = acr_chaos__simclockNowMs(clk);
  const fire = ((atMs < now) ? now : atMs);
  const seq = acr_chaos__simclockNextSeq(clk);
  return acr_chaos__makeSimclock(
    now,
    (seq + 1n),
    acr_chaos__timerInsert(acr_chaos__makeSimtimer(fire, seq, node, tag, payload), acr_chaos__simclockQueue(clk), null)
  );
}

/** Schedule relative to now; negative delays are immediate and huge delays saturate at i64 max. */
/** @param {AcrChaos__SimClock} clk @param {bigint} delay @param {string} node @param {string} tag @param {string} payload @returns {AcrChaos__SimClock} */
function acr_chaos__simClockSchedule(clk, delay, node, tag, payload) {
  return acr_chaos__simClockScheduleAt(clk, acr_chaos__satAddNonneg(acr_chaos__simClockNow(clk), ((delay < 0n) ? 0n : delay)), node, tag, payload);
}

/** Pop one timer and jump to its deadline; empty queues return nil without changing time. */
/** @param {AcrChaos__SimClock} clk @returns {[(AcrChaos__SimTimer | null), AcrChaos__SimClock]} */
function acr_chaos__simClockPop(clk) {
  const q = acr_chaos__simclockQueue(clk);
  if ((q === null)) {
    return cons(null, clk);
  } else {
    const fire = acr_chaos__simtimerFireMs(head(q));
    const now = acr_chaos__simClockNow(clk);
    return cons(
      head(q),
      acr_chaos__makeSimclock(((fire > now) ? fire : now), acr_chaos__simclockNextSeq(clk), tail(q))
    );
  }
}

/** Tail-recursively remove all timers matching seq while preserving deadline order. */
// local
/** @param {bigint} seq @param {readonly AcrChaos__SimTimer[]} q @param {readonly AcrChaos__SimTimer[]} acc @returns {readonly AcrChaos__SimTimer[]} */
function acr_chaos__timerRemoveSeq(seq, q, acc) {
  if ((q === null)) {
    return reverse(acc);
  } else if ((acr_chaos__simtimerSeq(head(q)) === seq)) {
    return acr_chaos__timerRemoveSeq(seq, tail(q), acc);
  } else {
    return acr_chaos__timerRemoveSeq(seq, tail(q), cons(head(q), acc));
  }
}

/** Cancel exactly the timer identity returned by simtimer-seq; unknown identities leave the clock unchanged. */
/** @param {AcrChaos__SimClock} clk @param {bigint} seq @returns {AcrChaos__SimClock} */
function acr_chaos__chaosClockCancel(clk, seq) {
  return acr_chaos__makeSimclock(
    acr_chaos__simclockNowMs(clk),
    acr_chaos__simclockNextSeq(clk),
    acr_chaos__timerRemoveSeq(seq, acr_chaos__simclockQueue(clk), null)
  );
}

/** Advance monotonically without discarding overdue timers, saturating at i64 max. */
/** @param {AcrChaos__SimClock} clk @param {bigint} delta @returns {AcrChaos__SimClock} */
function acr_chaos__simClockAdvance(clk, delta) {
  return acr_chaos__makeSimclock(
    acr_chaos__satAddNonneg(acr_chaos__simClockNow(clk), ((delta < 0n) ? 0n : delta)),
    acr_chaos__simclockNextSeq(clk),
    acr_chaos__simclockQueue(clk)
  );
}

/** Percent probabilities and inclusive latency bounds; reorder adds extra latency. */
class AcrChaos__FaultConfig {
  constructor(dropPct, dupPct, minDelayMs, maxDelayMs, reorderPct) {
    this.dropPct = dropPct;
    this.dupPct = dupPct;
    this.minDelayMs = minDelayMs;
    this.maxDelayMs = maxDelayMs;
    this.reorderPct = reorderPct;
    Object.freeze(this);
  }
}

/** Virtual event identity survives delays and determines FIFO ties. */
class AcrChaos__SimEvent {
  constructor(deliverMs, seq, kind, src, dst, payload) {
    this.deliverMs = deliverMs;
    this.seq = seq;
    this.kind = kind;
    this.src = src;
    this.dst = dst;
    this.payload = payload;
    Object.freeze(this);
  }
}

/** Dispatches preserve exact application payload bytes; fault records serialize their control arguments. */
class AcrChaos__TraceEntry {
  constructor(step, virtualMs, kind, src, dst, payload) {
    this.step = step;
    this.virtualMs = virtualMs;
    this.kind = kind;
    this.src = src;
    this.dst = dst;
    this.payload = payload;
    Object.freeze(this);
  }
}

/** Chronological public trace, stored reversed inside worlds for O(1) recording. */
/** @typedef {readonly AcrChaos__TraceEntry[]} AcrChaos__SimTrace */

/** Persistent complete simulator state. No map iteration or host entropy influences dispatch. */
class AcrChaos__SimWorld {
  constructor(nowMs, step, nextSeq, rng, cfg, queue, partitions, crashed, clockSkew, traceRev) {
    this.nowMs = nowMs;
    this.step = step;
    this.nextSeq = nextSeq;
    this.rng = rng;
    this.cfg = cfg;
    this.queue = queue;
    this.partitions = partitions;
    this.crashed = crashed;
    this.clockSkew = clockSkew;
    this.traceRev = traceRev;
    Object.freeze(this);
  }
}

/** Exact first failure, or ok with sentinel seed -1 when every checked run passes. */
class AcrChaos__CheckResult {
  constructor(ok, seed, step, trace, detail) {
    this.ok = ok;
    this.seed = seed;
    this.step = step;
    this.trace = trace;
    this.detail = detail;
    Object.freeze(this);
  }
}

/** Length framing avoids link collisions when node names themselves contain arrows or delimiters. */
// local
/** @param {string} a @param {string} b @returns {string} */
function acr_chaos__linkKey(a, b) {
  return (al_str(al_len(a)) + ":" + a + b);
}

/** Clamp percent parameters at their public boundary. */
// local
/** @param {bigint} x @returns {bigint} */
function acr_chaos__pct(x) {
  if ((x < 0n)) {
    return 0n;
  } else if ((x > 100n)) {
    return 100n;
  } else {
    return x;
  }
}

/** Fault-free fixed one-millisecond transport. */
/** @returns {AcrChaos__FaultConfig} */
function acr_chaos__faultConfigDefault() {
  return acr_chaos__makeFaultconfig(0n, 0n, 1n, 1n, 0n);
}

/** Canonicalize public probabilities and negative/reversed latency bounds. */
/** @param {bigint} drop @param {bigint} dup @param {bigint} minMs @param {bigint} maxMs @param {bigint} reorder @returns {AcrChaos__FaultConfig} */
function acr_chaos__faultConfigMake(drop, dup, minMs, maxMs, reorder) {
  const lo = ((minMs < 0n) ? 0n : minMs);
  return acr_chaos__makeFaultconfig(
    acr_chaos__pct(drop),
    acr_chaos__pct(dup),
    lo,
    ((maxMs < lo) ? lo : maxMs),
    acr_chaos__pct(reorder)
  );
}

/** Seed a fresh persistent network without external entropy. */
/** @param {bigint} seed @param {AcrChaos__FaultConfig} cfg @returns {AcrChaos__SimWorld} */
function acr_chaos__simWorldNew(seed, cfg) {
  return acr_chaos__makeSimworld(
    0n,
    0n,
    0n,
    acr_chaos__chaosRngNew(seed),
    cfg,
    null,
    new Map(),
    new Map(),
    new Map(),
    null
  );
}

/** Expose global virtual time, unaffected by node skew. */
/** @param {AcrChaos__SimWorld} w @returns {bigint} */
function acr_chaos__simWorldNow(w) {
  return acr_chaos__simworldNowMs(w);
}

/** Count dispatched queue entries, including blocked arrivals. */
/** @param {AcrChaos__SimWorld} w @returns {bigint} */
function acr_chaos__simWorldStepCount(w) {
  return acr_chaos__simworldStep(w);
}

/** Count queued messages and timers. */
/** @param {AcrChaos__SimWorld} w @returns {bigint} */
function acr_chaos__simWorldPending(w) {
  return al_len(acr_chaos__simworldQueue(w));
}

/** Return chronological immutable records. */
/** @param {AcrChaos__SimWorld} w @returns {AcrChaos__SimTrace} */
function acr_chaos__simWorldTrace(w) {
  return reverse(acr_chaos__simworldTraceRev(w));
}

/** Record control faults and dispatches without advancing the dispatch step. */
// local
/** @param {AcrChaos__SimWorld} w @param {string} kind @param {string} a @param {string} b @param {string} payload @returns {AcrChaos__SimWorld} */
function acr_chaos__record(w, kind, a, b, payload) {
  return acr_chaos__makeSimworld(
    acr_chaos__simworldNowMs(w),
    acr_chaos__simworldStep(w),
    acr_chaos__simworldNextSeq(w),
    acr_chaos__simworldRng(w),
    acr_chaos__simworldCfg(w),
    acr_chaos__simworldQueue(w),
    acr_chaos__simworldPartitions(w),
    acr_chaos__simworldCrashed(w),
    acr_chaos__simworldClockSkew(w),
    cons(
      acr_chaos__makeTraceentry(
        acr_chaos__simworldStep(w),
        acr_chaos__simworldNowMs(w),
        kind,
        a,
        b,
        payload
      ),
      acr_chaos__simworldTraceRev(w)
    )
  );
}

/** Replace network partitions while retaining every other world component. */
// local
/** @param {AcrChaos__SimWorld} w @param {ReadonlyMap<string, boolean>} parts @returns {AcrChaos__SimWorld} */
function acr_chaos__setParts(w, parts) {
  return acr_chaos__makeSimworld(
    acr_chaos__simworldNowMs(w),
    acr_chaos__simworldStep(w),
    acr_chaos__simworldNextSeq(w),
    acr_chaos__simworldRng(w),
    acr_chaos__simworldCfg(w),
    acr_chaos__simworldQueue(w),
    parts,
    acr_chaos__simworldCrashed(w),
    acr_chaos__simworldClockSkew(w),
    acr_chaos__simworldTraceRev(w)
  );
}

/** Set and trace local skew; it never changes the global scheduler's monotonic ordering. */
/** @param {AcrChaos__SimWorld} w @param {string} node @param {bigint} skew @returns {AcrChaos__SimWorld} */
function acr_chaos__simWorldSetSkew(w, node, skew) {
  return acr_chaos__record(acr_chaos__makeSimworld(
    acr_chaos__simworldNowMs(w),
    acr_chaos__simworldStep(w),
    acr_chaos__simworldNextSeq(w),
    acr_chaos__simworldRng(w),
    acr_chaos__simworldCfg(w),
    acr_chaos__simworldQueue(w),
    acr_chaos__simworldPartitions(w),
    acr_chaos__simworldCrashed(w),
    mapPut(acr_chaos__simworldClockSkew(w), node, skew),
    acr_chaos__simworldTraceRev(w)
  ), sym("skew"), node, node, al_str(skew));
}

/** Local perceived time may be negative; positive overflow saturates at i64 max. */
/** @param {AcrChaos__SimWorld} w @param {string} node @returns {bigint} */
function acr_chaos__simWorldNodeTime(w, node) {
  return acr_chaos__satAddSigned(acr_chaos__simWorldNow(w), al_map_get_or(acr_chaos__simworldClockSkew(w), node, 0n));
}

/** Block a directed link, without blocking reverse traffic. */
/** @param {AcrChaos__SimWorld} w @param {string} a @param {string} b @returns {AcrChaos__SimWorld} */
function acr_chaos__chaosPartitionOneway(w, a, b) {
  return acr_chaos__record(acr_chaos__setParts(w, mapPut(acr_chaos__simworldPartitions(w), acr_chaos__linkKey(a, b), true)), sym("partition-oneway"), a, b, "");
}

/** Block both directed links atomically. */
/** @param {AcrChaos__SimWorld} w @param {string} a @param {string} b @returns {AcrChaos__SimWorld} */
function acr_chaos__chaosPartition(w, a, b) {
  return acr_chaos__record(acr_chaos__setParts(w, mapPut(mapPut(acr_chaos__simworldPartitions(w), acr_chaos__linkKey(a, b), true), acr_chaos__linkKey(b, a), true)), sym("partition"), a, b, "");
}

/** Heal only the selected direction, retaining reverse-link isolation. */
/** @param {AcrChaos__SimWorld} w @param {string} a @param {string} b @returns {AcrChaos__SimWorld} */
function acr_chaos__chaosHealOneway(w, a, b) {
  return acr_chaos__record(acr_chaos__setParts(w, mapDel(acr_chaos__simworldPartitions(w), acr_chaos__linkKey(a, b))), sym("heal-oneway"), a, b, "");
}

/** Heal both directed links without affecting unrelated partitions. */
/** @param {AcrChaos__SimWorld} w @param {string} a @param {string} b @returns {AcrChaos__SimWorld} */
function acr_chaos__chaosHeal(w, a, b) {
  return acr_chaos__record(acr_chaos__setParts(w, mapDel(mapDel(acr_chaos__simworldPartitions(w), acr_chaos__linkKey(a, b)), acr_chaos__linkKey(b, a))), sym("heal"), a, b, "");
}

/** Heal every link explicitly, recording the transition. */
/** @param {AcrChaos__SimWorld} w @returns {AcrChaos__SimWorld} */
function acr_chaos__chaosHealAll(w) {
  return acr_chaos__record(acr_chaos__setParts(w, new Map()), sym("heal-all"), "", "", "");
}

/** Query a directed partition using a collision-free key. */
/** @param {AcrChaos__SimWorld} w @param {string} a @param {string} b @returns {boolean} */
function acr_chaos__chaosIsPartitioned(w, a, b) {
  return al_map_get_or(acr_chaos__simworldPartitions(w), acr_chaos__linkKey(a, b), null);
}

/** Tail-recursively purge all pending timers destined for a crashed node. */
// local
/** @param {string} node @param {readonly AcrChaos__SimEvent[]} q @param {readonly AcrChaos__SimEvent[]} acc @returns {readonly AcrChaos__SimEvent[]} */
function acr_chaos__purgeNodeTimers(node, q, acc) {
  if ((q === null)) {
    return reverse(acc);
  } else if ((al_eq(acr_chaos__simeventKind(head(q)), sym("timer")) &&
    al_equal(acr_chaos__simeventDst(head(q)), node))) {
    return acr_chaos__purgeNodeTimers(node, tail(q), acc);
  } else {
    return acr_chaos__purgeNodeTimers(node, tail(q), cons(head(q), acc));
  }
}

/** Purge volatile timers on crash and queue lifecycle notifications for the workload callback. */
// local
/** @param {AcrChaos__SimWorld} w @param {string} node @param {boolean} down @returns {AcrChaos__SimWorld} */
function acr_chaos__nodeStatus(w, node, down) {
  const q = (
    al_truthy(down)
      ? acr_chaos__purgeNodeTimers(node, acr_chaos__simworldQueue(w), null)
      : acr_chaos__simworldQueue(w)
  );
  const seq = acr_chaos__simworldNextSeq(w);
  const kind = (al_truthy(down) ? sym("crash") : sym("restart"));
  return acr_chaos__record(acr_chaos__makeSimworld(
    acr_chaos__simworldNowMs(w),
    acr_chaos__simworldStep(w),
    (seq + 1n),
    acr_chaos__simworldRng(w),
    acr_chaos__simworldCfg(w),
    acr_chaos__eventInsert(acr_chaos__makeSimevent(acr_chaos__simWorldNow(w), seq, kind, node, node, ""), q, null),
    acr_chaos__simworldPartitions(w),
    mapPut(acr_chaos__simworldCrashed(w), node, down),
    acr_chaos__simworldClockSkew(w),
    acr_chaos__simworldTraceRev(w)
  ), kind, node, node, "");
}

/** Crash purges this node's timers; in-flight packets to other nodes retain their transport semantics. */
/** @param {AcrChaos__SimWorld} w @param {string} node @returns {AcrChaos__SimWorld} */
function acr_chaos__chaosCrash(w, node) {
  return acr_chaos__nodeStatus(w, node, true);
}

/** Restart notifies the workload to initialize fresh volatile state, without resurrecting old timers. */
/** @param {AcrChaos__SimWorld} w @param {string} node @returns {AcrChaos__SimWorld} */
function acr_chaos__chaosRestart(w, node) {
  return acr_chaos__nodeStatus(w, node, null);
}

/** Query virtual liveness. */
/** @param {AcrChaos__SimWorld} w @param {string} node @returns {boolean} */
function acr_chaos__chaosIsCrashed(w, node) {
  return al_map_get_or(acr_chaos__simworldCrashed(w), node, null);
}

/** Compare priority by deadline and immutable event sequence. */
// local
/** @param {AcrChaos__SimEvent} a @param {AcrChaos__SimEvent} b @returns {boolean} */
function acr_chaos__eventBefore(a, b) {
  return (
    al_bool((acr_chaos__simeventDeliverMs(a) < acr_chaos__simeventDeliverMs(b))) ||
    (
      al_bool((acr_chaos__simeventDeliverMs(a) === acr_chaos__simeventDeliverMs(b))) &&
      al_bool((acr_chaos__simeventSeq(a) < acr_chaos__simeventSeq(b)))
    )
  );
}

/** Stable sorted insertion supports jitter, duplicates, and explicit queue delay faults. */
// local
/** @param {AcrChaos__SimEvent} ev @param {readonly AcrChaos__SimEvent[]} q @param {readonly AcrChaos__SimEvent[]} acc @returns {readonly AcrChaos__SimEvent[]} */
function acr_chaos__eventInsert(ev, q, acc) {
  if ((q === null)) {
    return acr_chaos__revAppend(acc, [ev]);
  } else if (al_truthy(acr_chaos__eventBefore(ev, head(q)))) {
    return acr_chaos__revAppend(acc, cons(ev, q));
  } else {
    return acr_chaos__eventInsert(ev, tail(q), cons(head(q), acc));
  }
}

/** Replace queue, RNG, and next sequence together after scheduling. */
// local
/** @param {AcrChaos__SimWorld} w @param {readonly AcrChaos__SimEvent[]} q @param {AcrChaos__ChaosRng} rng @param {bigint} seq @returns {AcrChaos__SimWorld} */
function acr_chaos__setQueue(w, q, rng, seq) {
  return acr_chaos__makeSimworld(
    acr_chaos__simworldNowMs(w),
    acr_chaos__simworldStep(w),
    seq,
    rng,
    acr_chaos__simworldCfg(w),
    q,
    acr_chaos__simworldPartitions(w),
    acr_chaos__simworldCrashed(w),
    acr_chaos__simworldClockSkew(w),
    acr_chaos__simworldTraceRev(w)
  );
}

/**
 * Sample transport jitter; reorder extends a subset of deadlines by up to four jitter spans,
 * clamping span products and sums to 61-bit i64 max so extreme FaultConfigs never overflow.
 */
// local
/** @param {AcrChaos__ChaosRng} rng @param {AcrChaos__FaultConfig} cfg @returns {[bigint, AcrChaos__ChaosRng]} */
function acr_chaos__sampleDelay(rng, cfg) {
  const lo = acr_chaos__faultconfigMinDelayMs(cfg);
  const hi0 = acr_chaos__faultconfigMaxDelayMs(cfg);
  const hi = ((al_wrap((hi0 - lo)) >= 1152921504606846975n) ? al_wrap((hi0 - 1n)) : hi0);
  const p = acr_chaos__chaosRngRange(rng, lo, hi);
  const r = acr_chaos__chaosRngProb(tail(p), acr_chaos__faultconfigReorderPct(cfg));
  if (al_truthy(head(r))) {
    const span = al_wrap((al_wrap((hi - lo)) + 1n));
    const extraHi = ((span > 288230376151711743n) ? 1152921504606846975n : al_wrap((span * 4n)));
    const extra = acr_chaos__chaosRngRange(tail(r), span, extraHi);
    return cons(acr_chaos__satAddNonneg(head(p), head(extra)), tail(extra));
  } else {
    return cons(head(p), tail(r));
  }
}

/** Enqueue a message at an absolute deadline with a fresh deterministic identity. */
// local
/** @param {AcrChaos__SimWorld} w @param {string} a @param {string} b @param {string} payload @param {bigint} delay @param {AcrChaos__ChaosRng} rng @returns {AcrChaos__SimWorld} */
function acr_chaos__enqueueMsg(w, a, b, payload, delay, rng) {
  const seq = acr_chaos__simworldNextSeq(w);
  return acr_chaos__setQueue(w, acr_chaos__eventInsert(acr_chaos__makeSimevent(
    acr_chaos__satAddNonneg(acr_chaos__simWorldNow(w), ((delay < 0n) ? 0n : delay)),
    seq,
    sym("msg"),
    a,
    b,
    payload
  ), acr_chaos__simworldQueue(w), null), rng, (seq + 1n));
}

/** Apply send-time faults and independently jitter duplicates; blocked sends are traced and consume no RNG draws. */
/** @param {AcrChaos__SimWorld} w @param {string} a @param {string} b @param {string} payload @returns {AcrChaos__SimWorld} */
function acr_chaos__simWorldSend(w, a, b, payload) {
  if ((al_truthy(acr_chaos__chaosIsCrashed(w, a)) ||
    al_truthy(acr_chaos__chaosIsCrashed(w, b)) ||
    al_truthy(acr_chaos__chaosIsPartitioned(w, a, b)))) {
    return acr_chaos__record(w, sym("drop"), a, b, payload);
  } else {
    const cfg = acr_chaos__simworldCfg(w);
    const drop = acr_chaos__chaosRngProb(acr_chaos__simworldRng(w), acr_chaos__faultconfigDropPct(cfg));
    if (al_truthy(head(drop))) {
      return acr_chaos__record(acr_chaos__setQueue(w, acr_chaos__simworldQueue(w), tail(drop), acr_chaos__simworldNextSeq(w)), sym("drop"), a, b, payload);
    } else {
      const delay = acr_chaos__sampleDelay(tail(drop), cfg);
      const dup = acr_chaos__chaosRngProb(tail(delay), acr_chaos__faultconfigDupPct(cfg));
      const w1 = acr_chaos__enqueueMsg(w, a, b, payload, head(delay), tail(dup));
      if (al_truthy(head(dup))) {
        const d2 = acr_chaos__sampleDelay(tail(dup), cfg);
        return acr_chaos__record(acr_chaos__enqueueMsg(w1, a, b, payload, head(d2), tail(d2)), sym("dup"), a, b, payload);
      } else {
        return w1;
      }
    }
  }
}

/** Node timers bypass partitions; attempts to schedule while crashed are dropped immediately. */
/** @param {AcrChaos__SimWorld} w @param {bigint} delay @param {string} node @param {string} payload @returns {AcrChaos__SimWorld} */
function acr_chaos__simWorldScheduleTimer(w, delay, node, payload) {
  if (al_truthy(acr_chaos__chaosIsCrashed(w, node))) {
    return acr_chaos__record(w, sym("drop"), node, node, payload);
  } else {
    const seq = acr_chaos__simworldNextSeq(w);
    return acr_chaos__setQueue(w, acr_chaos__eventInsert(acr_chaos__makeSimevent(
      acr_chaos__satAddNonneg(acr_chaos__simWorldNow(w), ((delay < 0n) ? 0n : delay)),
      seq,
      sym("timer"),
      node,
      node,
      payload
    ), acr_chaos__simworldQueue(w), null), acr_chaos__simworldRng(w), (seq + 1n));
  }
}

/** Dispatch exactly one queue entry. nil means empty OR blocked; callers inspect pending count to continue. */
/** @param {AcrChaos__SimWorld} w @returns {[(AcrChaos__SimEvent | null), AcrChaos__SimWorld]} */
function acr_chaos__simWorldStep(w) {
  const q = acr_chaos__simworldQueue(w);
  if ((q === null)) {
    return cons(null, w);
  } else {
    const ev = head(q);
    const atMs = acr_chaos__simeventDeliverMs(ev);
    const now = acr_chaos__simWorldNow(w);
    const w1 = acr_chaos__makeSimworld(
      ((atMs > now) ? atMs : now),
      (acr_chaos__simworldStep(w) + 1n),
      acr_chaos__simworldNextSeq(w),
      acr_chaos__simworldRng(w),
      acr_chaos__simworldCfg(w),
      tail(q),
      acr_chaos__simworldPartitions(w),
      acr_chaos__simworldCrashed(w),
      acr_chaos__simworldClockSkew(w),
      acr_chaos__simworldTraceRev(w)
    );
    const blocked = (
      (!(al_eq(acr_chaos__simeventKind(ev), sym("crash")) ||
        al_eq(acr_chaos__simeventKind(ev), sym("restart"))))
        ? al_or(
          acr_chaos__chaosIsCrashed(w, acr_chaos__simeventDst(ev)),
          () => (
            al_eq(acr_chaos__simeventKind(ev), sym("msg"))
              ? acr_chaos__chaosIsPartitioned(w, acr_chaos__simeventSrc(ev), acr_chaos__simeventDst(ev))
              : null
          )
        )
        : null
    );
    return cons(
      (al_truthy(blocked) ? null : ev),
      acr_chaos__record(w1, (al_truthy(blocked) ? sym("drop") : acr_chaos__simeventKind(ev)), acr_chaos__simeventSrc(ev), acr_chaos__simeventDst(ev), acr_chaos__simeventPayload(ev))
    );
  }
}

/** Compare all record fields, including payload bytes and fault transitions. */
/** @param {AcrChaos__SimTrace} a @param {AcrChaos__SimTrace} b @returns {boolean} */
function acr_chaos__simTraceEqual(a, b) {
  return al_equal(a, b);
}

/** Canonical S-expression serialization is unambiguous even for newlines, arrows, and quotes in payloads. */
/** @param {AcrChaos__SimTrace} tr @returns {string} */
function acr_chaos__simTraceFormat(tr) {
  return al_str(tr);
}

/** Check initial state and every dispatch, bounding dropped arrivals as well as delivered events. */
// local
/** @template S @param {bigint} seed @param {bigint} rem @param {S} state @param {AcrChaos__SimWorld} w @param {((a0: AcrChaos__SimEvent, a1: S, a2: AcrChaos__SimWorld) => [S, AcrChaos__SimWorld])} stepFn @param {((a0: S, a1: AcrChaos__SimWorld) => (string | null))} inv @returns {(AcrChaos__CheckResult | null)} */
function acr_chaos__runSeed(seed, rem, state, w, stepFn, inv) {
  const err = inv(state, w);
  if ((!(err === null))) {
    return acr_chaos__makeCheckresult(null, seed, acr_chaos__simworldStep(w), acr_chaos__simWorldTrace(w), err);
  } else if (((rem <= 0n) || (acr_chaos__simWorldPending(w) === 0n))) {
    return null;
  } else {
    const p = acr_chaos__simWorldStep(w);
    const ev = head(p);
    const w1 = tail(p);
    if ((ev === null)) {
      return acr_chaos__runSeed(seed, (rem - 1n), state, w1, stepFn, inv);
    } else {
      const res = stepFn(ev, state, w1);
      return acr_chaos__runSeed(seed, (rem - 1n), head(res), tail(res), stepFn, inv);
    }
  }
}

/** Stop at the first failing seed and retain its exact diagnostic and trace. */
// local
/** @template S @param {bigint} seed @param {bigint} n @param {bigint} steps @param {AcrChaos__FaultConfig} cfg @param {((a0: bigint, a1: AcrChaos__SimWorld) => [S, AcrChaos__SimWorld])} init @param {((a0: AcrChaos__SimEvent, a1: S, a2: AcrChaos__SimWorld) => [S, AcrChaos__SimWorld])} stepFn @param {((a0: S, a1: AcrChaos__SimWorld) => (string | null))} inv @returns {AcrChaos__CheckResult} */
function acr_chaos__seedsLoop(seed, n, steps, cfg, init, stepFn, inv) {
  if ((n <= 0n)) {
    return acr_chaos__makeCheckresult(true, -1n, 0n, null, "");
  } else {
    const p = init(seed, acr_chaos__simWorldNew(seed, cfg));
    const fail = acr_chaos__runSeed(seed, steps, head(p), tail(p), stepFn, inv);
    const nextSeed = ((seed === 1152921504606846975n) ? -1152921504606846976n : al_wrap((seed + 1n)));
    if ((fail === null)) {
      return acr_chaos__seedsLoop(nextSeed, (n - 1n), steps, cfg, init, stepFn, inv);
    } else {
      return fail;
    }
  }
}

/** Workload transitions and invariant are pure callbacks; nil diagnostic means invariant holds. */
/** @template S @param {bigint} seed @param {bigint} n @param {bigint} steps @param {AcrChaos__FaultConfig} cfg @param {((a0: bigint, a1: AcrChaos__SimWorld) => [S, AcrChaos__SimWorld])} init @param {((a0: AcrChaos__SimEvent, a1: S, a2: AcrChaos__SimWorld) => [S, AcrChaos__SimWorld])} stepFn @param {((a0: S, a1: AcrChaos__SimWorld) => (string | null))} inv @returns {AcrChaos__CheckResult} */
function acr_chaos__chaosCheckSeeds(seed, n, steps, cfg, init, stepFn, inv) {
  return acr_chaos__seedsLoop(seed, n, steps, cfg, init, stepFn, inv);
}

/** Faults apply before dispatch at-step; delay/drop select queued messages by directed link. */
class AcrChaos__FaultOp {
  constructor(atStep, kind, a, b, param) {
    this.atStep = atStep;
    this.kind = kind;
    this.a = a;
    this.b = b;
    this.param = param;
    Object.freeze(this);
  }
}

/** Replay schedules use nonnegative nondecreasing dispatch indexes, not stable event identities. */
/** @typedef {readonly AcrChaos__FaultOp[]} AcrChaos__FaultSchedule */

/** Shrinker result reports reproduction and predicate evaluations, never claiming global minimality. */
class AcrChaos__ShrinkResult {
  constructor(reproduced, origLen, minLen, evals, schedule) {
    this.reproduced = reproduced;
    this.origLen = origLen;
    this.minLen = minLen;
    this.evals = evals;
    this.schedule = schedule;
    Object.freeze(this);
  }
}

/** Rebuild a sorted event queue after delaying or dropping every queued message on a directed link. */
// local
/** @param {readonly AcrChaos__SimEvent[]} q @param {AcrChaos__FaultOp} op @param {readonly AcrChaos__SimEvent[]} out @returns {readonly AcrChaos__SimEvent[]} */
function acr_chaos__faultQueue(q, op, out) {
  if ((q === null)) {
    return out;
  } else {
    const ev = head(q);
    const hit = (
      al_eq(acr_chaos__simeventKind(ev), sym("msg")) &&
      (
        al_equal(acr_chaos__simeventSrc(ev), acr_chaos__faultopA(op)) &&
        al_equal(acr_chaos__simeventDst(ev), acr_chaos__faultopB(op))
      )
    );
    if ((al_truthy(hit) && al_eq(acr_chaos__faultopKind(op), sym("drop")))) {
      return acr_chaos__faultQueue(tail(q), op, out);
    } else if ((al_truthy(hit) && al_eq(acr_chaos__faultopKind(op), sym("delay")))) {
      const d = acr_chaos__faultopParam(op);
      return acr_chaos__faultQueue(tail(q), op, acr_chaos__eventInsert(acr_chaos__makeSimevent(
        acr_chaos__satAddNonneg(acr_chaos__simeventDeliverMs(ev), ((d < 0n) ? 0n : d)),
        acr_chaos__simeventSeq(ev),
        acr_chaos__simeventKind(ev),
        acr_chaos__simeventSrc(ev),
        acr_chaos__simeventDst(ev),
        acr_chaos__simeventPayload(ev)
      ), out, null));
    } else {
      return acr_chaos__faultQueue(tail(q), op, acr_chaos__eventInsert(ev, out, null));
    }
  }
}

/** Apply one explicit injection now; schedule timing belongs to chaos-schedule-step, not this primitive. */
/** @param {AcrChaos__SimWorld} w @param {AcrChaos__FaultOp} op @returns {AcrChaos__SimWorld} */
function acr_chaos__chaosApplyFault(w, op) {
  const k = acr_chaos__faultopKind(op);
  const a = acr_chaos__faultopA(op);
  const b = acr_chaos__faultopB(op);
  const p = acr_chaos__faultopParam(op);
  if (al_eq(k, sym("partition"))) {
    return acr_chaos__chaosPartition(w, a, b);
  } else if (al_eq(k, sym("partition-oneway"))) {
    return acr_chaos__chaosPartitionOneway(w, a, b);
  } else if (al_eq(k, sym("heal-oneway"))) {
    return acr_chaos__chaosHealOneway(w, a, b);
  } else if (al_eq(k, sym("heal"))) {
    return acr_chaos__chaosHeal(w, a, b);
  } else if (al_eq(k, sym("heal-all"))) {
    return acr_chaos__chaosHealAll(w);
  } else if (al_eq(k, sym("crash"))) {
    return acr_chaos__chaosCrash(w, a);
  } else if (al_eq(k, sym("restart"))) {
    return acr_chaos__chaosRestart(w, a);
  } else if (al_eq(k, sym("skew"))) {
    return acr_chaos__simWorldSetSkew(w, a, p);
  } else if (al_eq(k, sym("inject"))) {
    return acr_chaos__record(acr_chaos__simWorldScheduleTimer(w, p, a, b), sym("inject"), a, a, al_str([p, b]));
  } else if ((al_eq(k, sym("drop")) || al_eq(k, sym("delay")))) {
    return acr_chaos__record(acr_chaos__setQueue(w, acr_chaos__faultQueue(acr_chaos__simworldQueue(w), op, null), acr_chaos__simworldRng(w), acr_chaos__simworldNextSeq(w)), k, a, b, al_str(p));
  } else {
    throw new Error(("chaos-apply-fault: unknown kind " + al_str(k)));
  }
}

/** Reject malformed ordering rather than silently re-timing a fault hidden behind a later index. */
// local
/** @param {AcrChaos__FaultSchedule} sched @param {bigint} previous @returns {boolean} */
function acr_chaos__validateSchedule(sched, previous) {
  if ((sched === null)) {
    return true;
  } else {
    const atStep = acr_chaos__faultopAtStep(head(sched));
    if ((atStep < previous)) {
      throw new Error("chaos schedule: indexes must be nonnegative and nondecreasing");
    } else {
      return acr_chaos__validateSchedule(tail(sched), atStep);
    }
  }
}

/** Apply the validated due prefix, preserving order for equal dispatch indexes. */
// local
/** @param {AcrChaos__SimWorld} w @param {AcrChaos__FaultSchedule} sched @returns {[AcrChaos__FaultSchedule, AcrChaos__SimWorld]} */
function acr_chaos__applyDue(w, sched) {
  if (((sched === null) || (acr_chaos__faultopAtStep(head(sched)) > acr_chaos__simworldStep(w)))) {
    return cons(sched, w);
  } else {
    return acr_chaos__applyDue(acr_chaos__chaosApplyFault(w, head(sched)), tail(sched));
  }
}

/** Apply all due faults without dispatching; retained indexes refer to the reduced run's dispatch count. */
/** @param {AcrChaos__SimWorld} w @param {AcrChaos__FaultSchedule} sched @returns {[AcrChaos__FaultSchedule, AcrChaos__SimWorld]} */
function acr_chaos__chaosScheduleStep(w, sched) {
  acr_chaos__validateSchedule(sched, 0n);
  return acr_chaos__applyDue(w, sched);
}

/** Remove a contiguous list interval without changing retained fault dispatch indexes. */
// local
/** @param {AcrChaos__FaultSchedule} xs @param {bigint} lo @param {bigint} hi @param {bigint} idx @param {AcrChaos__FaultSchedule} acc @returns {AcrChaos__FaultSchedule} */
function acr_chaos__removeRange(xs, lo, hi, idx, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else {
    return acr_chaos__removeRange(tail(xs), lo, hi, (idx + 1n), (((idx >= lo) && (idx < hi)) ? acc : cons(head(xs), acc)));
  }
}

/** Extract a contiguous chunk for the subset phase of ddmin. */
// local
/** @param {AcrChaos__FaultSchedule} xs @param {bigint} lo @param {bigint} hi @param {bigint} idx @param {AcrChaos__FaultSchedule} acc @returns {AcrChaos__FaultSchedule} */
function acr_chaos__takeRange(xs, lo, hi, idx, acc) {
  if (((xs === null) || (idx >= hi))) {
    return reverse(acc);
  } else {
    return acr_chaos__takeRange(tail(xs), lo, hi, (idx + 1n), ((idx >= lo) ? cons(head(xs), acc) : acc));
  }
}

/** Test subsets then complements; nil is only a miss because empty failure is checked before ddmin. */
// local
/** @param {AcrChaos__FaultSchedule} xs @param {bigint} n @param {bigint} idx @param {boolean} subset @param {bigint} evals @param {((a0: AcrChaos__FaultSchedule) => boolean)} pred @returns {[(AcrChaos__FaultSchedule | null), bigint]} */
function acr_chaos__tryChunks(xs, n, idx, subset, evals, pred) {
  if ((idx >= n)) {
    return cons(null, evals);
  } else {
    const total = al_len(xs);
    const lo = al_div((total * idx), n);
    const hi = al_div((total * (idx + 1n)), n);
    const cand = (
      al_truthy(subset)
        ? acr_chaos__takeRange(xs, lo, hi, 0n, null)
        : acr_chaos__removeRange(xs, lo, hi, 0n, null)
    );
    if (al_truthy(pred(cand))) {
      return cons(cand, (evals + 1n));
    } else {
      return acr_chaos__tryChunks(xs, n, (idx + 1n), subset, (evals + 1n), pred);
    }
  }
}

/** Refine binary partitions until every single deletion is tested on the final failing sequence. */
// local
/** @param {AcrChaos__FaultSchedule} xs @param {bigint} n @param {bigint} orig @param {bigint} evals @param {((a0: AcrChaos__FaultSchedule) => boolean)} pred @returns {AcrChaos__ShrinkResult} */
function acr_chaos__ddmin(xs, n, orig, evals, pred) {
  const total = al_len(xs);
  if ((total <= 1n)) {
    return acr_chaos__makeShrinkresult(true, orig, total, evals, xs);
  } else {
    const gran = ((n > total) ? total : n);
    const sub = acr_chaos__tryChunks(xs, gran, 0n, true, evals, pred);
    if ((!(head(sub) === null))) {
      return acr_chaos__ddmin(head(sub), 2n, orig, tail(sub), pred);
    } else {
      const comp = (
        (gran === 2n)
          ? cons(null, tail(sub))
          : acr_chaos__tryChunks(xs, gran, 0n, null, tail(sub), pred)
      );
      if ((!(head(comp) === null))) {
        return acr_chaos__ddmin(head(comp), ((gran > 2n) ? (gran - 1n) : 2n), orig, tail(comp), pred);
      } else if ((gran < total)) {
        return acr_chaos__ddmin(xs, (gran * 2n), orig, tail(comp), pred);
      } else {
        return acr_chaos__makeShrinkresult(true, orig, total, tail(comp), xs);
      }
    }
  }
}

/** The pure predicate must identify the SAME violation, not just any failure. Result is 1-minimal. */
/** @param {AcrChaos__FaultSchedule} sched @param {((a0: AcrChaos__FaultSchedule) => boolean)} pred @returns {AcrChaos__ShrinkResult} */
function acr_chaos__chaosShrink(sched, pred) {
  acr_chaos__validateSchedule(sched, 0n);
  const orig = al_len(sched);
  if ((!al_truthy(pred(sched)))) {
    return acr_chaos__makeShrinkresult(null, orig, orig, 1n, sched);
  } else if ((sched === null)) {
    return acr_chaos__makeShrinkresult(true, 0n, 0n, 1n, null);
  } else if (al_truthy(pred(null))) {
    return acr_chaos__makeShrinkresult(true, orig, 0n, 2n, null);
  } else {
    return acr_chaos__ddmin(sched, 2n, orig, 2n, pred);
  }
}

/** Routed application envelope shared by all registered actors. */
class AcrChaos__ChaosEnvelope {
  constructor(from, to_2, payload) {
    this.from = from;
    this.to_2 = to_2;
    this.payload = payload;
    Object.freeze(this);
  }
}

/** Wave-T9A typed target mailbox, never an erased pid. */
/** @typedef {Pid<AcrChaos__ChaosEnvelope>} AcrChaos__ChaosNodePid */

/** Live routing counters count attempted delivery, drops, partition blocks, delayed sends, and dead targets. */
class AcrChaos__ChaosProxyStats {
  constructor(delivered, dropped, partitioned, delayed, droppedDead) {
    this.delivered = delivered;
    this.dropped = dropped;
    this.partitioned = partitioned;
    this.delayed = delayed;
    this.droppedDead = droppedDead;
    Object.freeze(this);
  }
}

/** Correlated control acknowledgement carrying the caller's request ref and status tag. */
class AcrChaos__ChaosProxyAck {
  constructor(ref, status) {
    this.ref = ref;
    this.status = status;
    Object.freeze(this);
  }
}

/** Correlated stats response carrying the caller's request ref and counter snapshot. */
class AcrChaos__ChaosProxyStatsReply {
  constructor(ref, stats) {
    this.ref = ref;
    this.stats = stats;
    Object.freeze(this);
  }
}

/** Control response mailbox is separate from the target application mailbox. */
/** @typedef {(AcrChaos__ChaosProxyAck | AcrChaos__ChaosProxyStatsReply)} AcrChaos__ChaosProxyReply */

/** Typed live proxy protocol; serialized controls form barriers for earlier sends from the same caller. */
/** @typedef {{ tag: "AcrChaos__ProxyRegister", name: string, target: AcrChaos__ChaosNodePid, ref: bigint, replyTo: Pid<AcrChaos__ChaosProxyReply> } | { tag: "AcrChaos__ProxySend", from: string, to_2: string, payload: string } | { tag: "AcrChaos__ProxyPartition", a: string, b: string, ref: bigint, replyTo: Pid<AcrChaos__ChaosProxyReply> } | { tag: "AcrChaos__ProxyPartitionOneway", a: string, b: string, ref: bigint, replyTo: Pid<AcrChaos__ChaosProxyReply> } | { tag: "AcrChaos__ProxyHeal", a: string, b: string, ref: bigint, replyTo: Pid<AcrChaos__ChaosProxyReply> } | { tag: "AcrChaos__ProxyHealOneway", a: string, b: string, ref: bigint, replyTo: Pid<AcrChaos__ChaosProxyReply> } | { tag: "AcrChaos__ProxyStats", ref: bigint, replyTo: Pid<AcrChaos__ChaosProxyReply> } | { tag: "AcrChaos__ProxyStop", ref: bigint, replyTo: Pid<AcrChaos__ChaosProxyReply> }} AcrChaos__ChaosProxyMsg */
/** @param {string} name @param {AcrChaos__ChaosNodePid} target @param {bigint} ref @param {Pid<AcrChaos__ChaosProxyReply>} replyTo @returns {AcrChaos__ChaosProxyMsg} */
function AcrChaos__ProxyRegister(name, target, ref, replyTo) { return { tag: "AcrChaos__ProxyRegister", name, target, ref, replyTo }; }
/** @param {string} from @param {string} to_2 @param {string} payload @returns {AcrChaos__ChaosProxyMsg} */
function AcrChaos__ProxySend(from, to_2, payload) { return { tag: "AcrChaos__ProxySend", from, to_2, payload }; }
/** @param {string} a @param {string} b @param {bigint} ref @param {Pid<AcrChaos__ChaosProxyReply>} replyTo @returns {AcrChaos__ChaosProxyMsg} */
function AcrChaos__ProxyPartition(a, b, ref, replyTo) { return { tag: "AcrChaos__ProxyPartition", a, b, ref, replyTo }; }
/** @param {string} a @param {string} b @param {bigint} ref @param {Pid<AcrChaos__ChaosProxyReply>} replyTo @returns {AcrChaos__ChaosProxyMsg} */
function AcrChaos__ProxyPartitionOneway(a, b, ref, replyTo) { return { tag: "AcrChaos__ProxyPartitionOneway", a, b, ref, replyTo }; }
/** @param {string} a @param {string} b @param {bigint} ref @param {Pid<AcrChaos__ChaosProxyReply>} replyTo @returns {AcrChaos__ChaosProxyMsg} */
function AcrChaos__ProxyHeal(a, b, ref, replyTo) { return { tag: "AcrChaos__ProxyHeal", a, b, ref, replyTo }; }
/** @param {string} a @param {string} b @param {bigint} ref @param {Pid<AcrChaos__ChaosProxyReply>} replyTo @returns {AcrChaos__ChaosProxyMsg} */
function AcrChaos__ProxyHealOneway(a, b, ref, replyTo) { return { tag: "AcrChaos__ProxyHealOneway", a, b, ref, replyTo }; }
/** @param {bigint} ref @param {Pid<AcrChaos__ChaosProxyReply>} replyTo @returns {AcrChaos__ChaosProxyMsg} */
function AcrChaos__ProxyStats(ref, replyTo) { return { tag: "AcrChaos__ProxyStats", ref, replyTo }; }
/** @param {bigint} ref @param {Pid<AcrChaos__ChaosProxyReply>} replyTo @returns {AcrChaos__ChaosProxyMsg} */
function AcrChaos__ProxyStop(ref, replyTo) { return { tag: "AcrChaos__ProxyStop", ref, replyTo }; }

/** Typed proxy actor mailbox. */
/** @typedef {Pid<AcrChaos__ChaosProxyMsg>} AcrChaos__ChaosProxyPid */

/** Pending live envelope priority; wall deadlines are not a deterministic replay guarantee. */
class AcrChaos__ProxyPending {
  constructor(dueMs, seq, from, to_2, payload) {
    this.dueMs = dueMs;
    this.seq = seq;
    this.from = from;
    this.to_2 = to_2;
    this.payload = payload;
    Object.freeze(this);
  }
}

/** Isolate host time at the live adapter boundary. */
// local
/** @caps !io @returns {bigint} */
function acr_chaos__wallMs() {
  return al_div(sysTimeNs(), 1000000n);
}

/** Mint a monotonic positive fixnum correlation token for synchronous proxy controls. */
// local
/** @caps !io @returns {bigint} */
function acr_chaos__freshRef() {
  const v = (sysTimeNs() & 1152921504606846975n);
  if ((v === 0n)) {
    return 1n;
  } else {
    return v;
  }
}

/** Stable deadline insertion for seeded delays. */
// local
/** @param {AcrChaos__ProxyPending} ev @param {readonly AcrChaos__ProxyPending[]} q @param {readonly AcrChaos__ProxyPending[]} acc @returns {readonly AcrChaos__ProxyPending[]} */
function acr_chaos__pendingInsert(ev, q, acc) {
  if ((q === null)) {
    return acr_chaos__revAppend(acc, [ev]);
  } else if ((acr_chaos__proxypendingDueMs(ev) < acr_chaos__proxypendingDueMs(head(q)))) {
    return acr_chaos__revAppend(acc, cons(ev, q));
  } else {
    return acr_chaos__pendingInsert(ev, tail(q), cons(head(q), acc));
  }
}

/** Evict every node alias pointing to a dead pid and mark those names as dead. */
// local
/** @template M @param {readonly string[]} ks @param {Pid<M>} deadPid @param {ReadonlyMap<string, AcrChaos__ChaosNodePid>} nodes @param {ReadonlyMap<string, boolean>} dead @returns {[ReadonlyMap<string, AcrChaos__ChaosNodePid>, ReadonlyMap<string, boolean>]} */
function acr_chaos__evictDeadKeys(ks, deadPid, nodes, dead) {
  if ((ks === null)) {
    return cons(nodes, dead);
  } else {
    const k = head(ks);
    if (al_equal(nodes.get(k), deadPid)) {
      return acr_chaos__evictDeadKeys(tail(ks), deadPid, mapDel(nodes, k), mapPut(dead, k, true));
    } else {
      return acr_chaos__evictDeadKeys(tail(ks), deadPid, nodes, dead);
    }
  }
}

/** Non-blockingly process all queued monitor DOWN notices before routing or flushing messages. */
// local
/** @param {ReadonlyMap<string, AcrChaos__ChaosNodePid>} nodes @param {ReadonlyMap<string, boolean>} dead @caps !actors @returns {[ReadonlyMap<string, AcrChaos__ChaosNodePid>, ReadonlyMap<string, boolean>]} */
function acr_chaos__drainDowns(nodes, dead) {
  const __xar_msg = recvTimeout(0n); // recv-match
  if (__xar_msg === null) {
    return cons(nodes, dead);
  } else {
    const __xar_m = __xar_msg[1];
    if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
      const p = head(tail(__xar_m));
      const _reason = head(tail(tail(__xar_m)));
      if (al_truthy(pidp(p))) {
        const next = acr_chaos__evictDeadKeys(mapKeys(nodes), p, nodes, dead);
        return acr_chaos__drainDowns(head(next), tail(next));
      }
    }
    if ((isPair(__xar_m) && (head(__xar_m) === sym(":down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (isPair(tail(tail(tail(__xar_m)))) && true && (tail(tail(tail(tail(__xar_m)))) === null)))))) {
      const _ref = head(tail(__xar_m));
      const p = head(tail(tail(__xar_m)));
      const _reason = head(tail(tail(tail(__xar_m))));
      if (al_truthy(pidp(p))) {
        const next = acr_chaos__evictDeadKeys(mapKeys(nodes), p, nodes, dead);
        return acr_chaos__drainDowns(head(next), tail(next));
      }
    }
    return null;
  }
}

/** Attempt delivery only to live, unpartitioned targets; dead targets increment dropped-dead. */
// local
/** @param {ReadonlyMap<string, AcrChaos__ChaosNodePid>} nodes @param {ReadonlyMap<string, boolean>} dead @param {ReadonlyMap<string, boolean>} parts @param {AcrChaos__ChaosProxyStats} st @param {string} a @param {string} b @param {string} payload @caps (!actors !try) @returns {AcrChaos__ChaosProxyStats} */
function acr_chaos__deliver(nodes, dead, parts, st, a, b, payload) {
  const d = acr_chaos__chaosproxystatsDelivered(st);
  const dr = acr_chaos__chaosproxystatsDropped(st);
  const p = acr_chaos__chaosproxystatsPartitioned(st);
  const dl = acr_chaos__chaosproxystatsDelayed(st);
  const dd = acr_chaos__chaosproxystatsDroppedDead(st);
  if (al_truthy(al_map_get_or(parts, acr_chaos__linkKey(a, b), null))) {
    return acr_chaos__makeChaosproxystats(d, dr, (p + 1n), dl, dd);
  } else if ((!nodes.has(b))) {
    if (al_truthy(al_map_get_or(dead, b, null))) {
      return acr_chaos__makeChaosproxystats(d, dr, p, dl, (dd + 1n));
    } else {
      return acr_chaos__makeChaosproxystats(d, (dr + 1n), p, dl, dd);
    }
  } else {
    const res = xaTry(
      (() => {
        return send(nodes.get(b), acr_chaos__makeChaosenvelope(a, b, payload));
      })
    );
    if (al_eq(al_at(res, 0n), sym("ok"))) {
      return acr_chaos__makeChaosproxystats((d + 1n), dr, p, dl, dd);
    } else {
      return acr_chaos__makeChaosproxystats(d, dr, p, dl, (dd + 1n));
    }
  }
}

/** Flush due envelopes before receiving the next control, rechecking partitions and liveness on arrival. */
// local
/** @param {bigint} now @param {readonly AcrChaos__ProxyPending[]} q @param {ReadonlyMap<string, AcrChaos__ChaosNodePid>} nodes @param {ReadonlyMap<string, boolean>} dead @param {ReadonlyMap<string, boolean>} parts @param {AcrChaos__ChaosProxyStats} st @caps (!actors !try) @returns {[readonly AcrChaos__ProxyPending[], AcrChaos__ChaosProxyStats]} */
function acr_chaos__flush(now, q, nodes, dead, parts, st) {
  if (((q === null) || (acr_chaos__proxypendingDueMs(head(q)) > now))) {
    return cons(q, st);
  } else {
    const ev = head(q);
    return acr_chaos__flush(now, tail(q), nodes, dead, parts, acr_chaos__deliver(nodes, dead, parts, st, acr_chaos__proxypendingFrom(ev), acr_chaos__proxypendingTo(ev), acr_chaos__proxypendingPayload(ev)));
  }
}

/** Tail-position recv-match loop routes deterministic decisions; live wall-time interleavings are not replayable. */
// local
/** @param {AcrChaos__ChaosRng} rng @param {AcrChaos__FaultConfig} cfg @param {ReadonlyMap<string, AcrChaos__ChaosNodePid>} nodes @param {ReadonlyMap<string, boolean>} dead @param {ReadonlyMap<string, boolean>} parts @param {readonly AcrChaos__ProxyPending[]} q @param {bigint} seq @param {AcrChaos__ChaosProxyStats} stats @caps (!io !actors !try) @returns {string} */
function acr_chaos__proxyLoop(rng, cfg, nodes, dead, parts, q, seq, stats) {
  const drained = acr_chaos__drainDowns(nodes, dead);
  const liveNodes = head(drained);
  const deadNodes = tail(drained);
  const now = acr_chaos__wallMs();
  const f = acr_chaos__flush(now, q, liveNodes, deadNodes, parts, stats);
  const pending = head(f);
  const st = tail(f);
  const wait = (
    (pending === null)
      ? 5000n
      : (() => {
        const d = (acr_chaos__proxypendingDueMs(head(pending)) - now);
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
    return acr_chaos__proxyLoop(rng, cfg, liveNodes, deadNodes, parts, pending, seq, st);
  } else {
    const __xar_m = __xar_msg[1];
    if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
      const p = head(tail(__xar_m));
      const _reason = head(tail(tail(__xar_m)));
      if (al_truthy(pidp(p))) {
        const next = acr_chaos__evictDeadKeys(mapKeys(liveNodes), p, liveNodes, deadNodes);
        return acr_chaos__proxyLoop(rng, cfg, head(next), tail(next), parts, pending, seq, st);
      }
    }
    if ((isPair(__xar_m) && (head(__xar_m) === sym(":down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (isPair(tail(tail(tail(__xar_m)))) && true && (tail(tail(tail(tail(__xar_m)))) === null)))))) {
      const _ref = head(tail(__xar_m));
      const p = head(tail(tail(__xar_m)));
      const _reason = head(tail(tail(tail(__xar_m))));
      if (al_truthy(pidp(p))) {
        const next = acr_chaos__evictDeadKeys(mapKeys(liveNodes), p, liveNodes, deadNodes);
        return acr_chaos__proxyLoop(rng, cfg, head(next), tail(next), parts, pending, seq, st);
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrChaos__ProxyRegister")) {
      const name = __xar_m.name;
      const target = __xar_m.target;
      const ref = __xar_m.ref;
      const reply = __xar_m.replyTo;
      if ((liveNodes.has(name) && al_equal(liveNodes.get(name), target))) {
        null;
      } else {
        monitor(target);
      }
      const next = acr_chaos__drainDowns(mapPut(liveNodes, name, target), mapDel(deadNodes, name));
      send(reply, acr_chaos__makeChaosproxyack(ref, sym("ok")));
      return acr_chaos__proxyLoop(rng, cfg, head(next), tail(next), parts, pending, seq, st);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrChaos__ProxyPartition")) {
      const a = __xar_m.a;
      const b = __xar_m.b;
      const ref = __xar_m.ref;
      const reply = __xar_m.replyTo;
      send(reply, acr_chaos__makeChaosproxyack(ref, sym("ok")));
      return acr_chaos__proxyLoop(rng, cfg, liveNodes, deadNodes, mapPut(mapPut(parts, acr_chaos__linkKey(a, b), true), acr_chaos__linkKey(b, a), true), pending, seq, st);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrChaos__ProxyPartitionOneway")) {
      const a = __xar_m.a;
      const b = __xar_m.b;
      const ref = __xar_m.ref;
      const reply = __xar_m.replyTo;
      send(reply, acr_chaos__makeChaosproxyack(ref, sym("ok")));
      return acr_chaos__proxyLoop(rng, cfg, liveNodes, deadNodes, mapPut(parts, acr_chaos__linkKey(a, b), true), pending, seq, st);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrChaos__ProxyHeal")) {
      const a = __xar_m.a;
      const b = __xar_m.b;
      const ref = __xar_m.ref;
      const reply = __xar_m.replyTo;
      send(reply, acr_chaos__makeChaosproxyack(ref, sym("ok")));
      return acr_chaos__proxyLoop(rng, cfg, liveNodes, deadNodes, mapDel(mapDel(parts, acr_chaos__linkKey(a, b)), acr_chaos__linkKey(b, a)), pending, seq, st);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrChaos__ProxyHealOneway")) {
      const a = __xar_m.a;
      const b = __xar_m.b;
      const ref = __xar_m.ref;
      const reply = __xar_m.replyTo;
      send(reply, acr_chaos__makeChaosproxyack(ref, sym("ok")));
      return acr_chaos__proxyLoop(rng, cfg, liveNodes, deadNodes, mapDel(parts, acr_chaos__linkKey(a, b)), pending, seq, st);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrChaos__ProxyStats")) {
      const ref = __xar_m.ref;
      const reply = __xar_m.replyTo;
      send(reply, acr_chaos__makeChaosproxystatsreply(ref, st));
      return acr_chaos__proxyLoop(rng, cfg, liveNodes, deadNodes, parts, pending, seq, st);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrChaos__ProxyStop")) {
      const ref = __xar_m.ref;
      const reply = __xar_m.replyTo;
      send(reply, acr_chaos__makeChaosproxyack(ref, sym("stopped")));
      return sym("stopped");
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrChaos__ProxySend")) {
      const a = __xar_m.from;
      const b = __xar_m.to_2;
      const payload = __xar_m.payload;
      if (al_truthy(al_map_get_or(parts, acr_chaos__linkKey(a, b), null))) {
        return acr_chaos__proxyLoop(rng, cfg, liveNodes, deadNodes, parts, pending, seq, acr_chaos__makeChaosproxystats(
          acr_chaos__chaosproxystatsDelivered(st),
          acr_chaos__chaosproxystatsDropped(st),
          (acr_chaos__chaosproxystatsPartitioned(st) + 1n),
          acr_chaos__chaosproxystatsDelayed(st),
          acr_chaos__chaosproxystatsDroppedDead(st)
        ));
      } else {
        const dr = acr_chaos__chaosRngProb(rng, acr_chaos__faultconfigDropPct(cfg));
        if (al_truthy(head(dr))) {
          return acr_chaos__proxyLoop(tail(dr), cfg, liveNodes, deadNodes, parts, pending, seq, acr_chaos__makeChaosproxystats(
            acr_chaos__chaosproxystatsDelivered(st),
            (acr_chaos__chaosproxystatsDropped(st) + 1n),
            acr_chaos__chaosproxystatsPartitioned(st),
            acr_chaos__chaosproxystatsDelayed(st),
            acr_chaos__chaosproxystatsDroppedDead(st)
          ));
        } else {
          const delay = acr_chaos__sampleDelay(tail(dr), cfg);
          if ((head(delay) <= 0n)) {
            return acr_chaos__proxyLoop(tail(delay), cfg, liveNodes, deadNodes, parts, pending, seq, acr_chaos__deliver(liveNodes, deadNodes, parts, st, a, b, payload));
          } else {
            return acr_chaos__proxyLoop(tail(delay), cfg, liveNodes, deadNodes, parts, acr_chaos__pendingInsert(acr_chaos__makeProxypending(
              acr_chaos__satAddNonneg(acr_chaos__wallMs(), head(delay)),
              seq,
              a,
              b,
              payload
            ), pending, null), (seq + 1n), acr_chaos__makeChaosproxystats(
              acr_chaos__chaosproxystatsDelivered(st),
              acr_chaos__chaosproxystatsDropped(st),
              acr_chaos__chaosproxystatsPartitioned(st),
              (acr_chaos__chaosproxystatsDelayed(st) + 1n),
              acr_chaos__chaosproxystatsDroppedDead(st)
            ));
          }
        }
      }
    }
    return null;
  }
}

/** Spawn a typed live green-actor proxy. Duplicate probability is simulator-only in this adapter. */
/** @param {bigint} seed @param {AcrChaos__FaultConfig} cfg @caps (!io !actors !try) @returns {AcrChaos__ChaosProxyPid} */
function acr_chaos__chaosProxyStart(seed, cfg) {
  return spawn(
    (() => {
      return acr_chaos__proxyLoop(acr_chaos__chaosRngNew(seed), cfg, new Map(), new Map(), new Map(), null, 0n, acr_chaos__makeChaosproxystats(0n, 0n, 0n, 0n, 0n));
    }),
    null
  );
}

/** Await a correlated control acknowledgement matching both the minted ref and expected status tag. */
// local
/** @param {bigint} ref @param {string} expected @caps !actors @returns {boolean} */
function acr_chaos__awaitAck(ref, expected) {
  const __xar_msg = recvTimeout(5000n); // recv-match
  if (__xar_msg === null) {
    return null;
  } else {
    const __xar_m = __xar_msg[1];
    if (isStruct(__xar_m, "AcrChaos__ChaosProxyAck")) {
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
/** @param {AcrChaos__ChaosProxyPid} proxy @param {string} name @param {AcrChaos__ChaosNodePid} target @caps (!io !actors) @returns {boolean} */
function acr_chaos__chaosProxyRegister(proxy, name, target) {
  const ref = acr_chaos__freshRef();
  send(proxy, AcrChaos__ProxyRegister(name, target, ref, self()));
  return acr_chaos__awaitAck(ref, sym("ok"));
}

/** Submit an envelope; true reflects runtime send invocation, not proxy liveness or target receipt. */
/** @param {AcrChaos__ChaosProxyPid} proxy @param {string} a @param {string} b @param {string} payload @caps !actors @returns {boolean} */
function acr_chaos__chaosProxySend(proxy, a, b, payload) {
  send(proxy, AcrChaos__ProxySend(a, b, payload));
  return true;
}

/** Acknowledge installation of a bidirectional live partition using a correlated ref. */
/** @param {AcrChaos__ChaosProxyPid} proxy @param {string} a @param {string} b @caps (!io !actors) @returns {boolean} */
function acr_chaos__chaosProxyPartition(proxy, a, b) {
  const ref = acr_chaos__freshRef();
  send(proxy, AcrChaos__ProxyPartition(a, b, ref, self()));
  return acr_chaos__awaitAck(ref, sym("ok"));
}

/** Acknowledge installation of a one-way live partition (a -> b only) using a correlated ref. */
/** @param {AcrChaos__ChaosProxyPid} proxy @param {string} a @param {string} b @caps (!io !actors) @returns {boolean} */
function acr_chaos__chaosProxyPartitionOneway(proxy, a, b) {
  const ref = acr_chaos__freshRef();
  send(proxy, AcrChaos__ProxyPartitionOneway(a, b, ref, self()));
  return acr_chaos__awaitAck(ref, sym("ok"));
}

/** Acknowledge healing both directed live links using a correlated ref. */
/** @param {AcrChaos__ChaosProxyPid} proxy @param {string} a @param {string} b @caps (!io !actors) @returns {boolean} */
function acr_chaos__chaosProxyHeal(proxy, a, b) {
  const ref = acr_chaos__freshRef();
  send(proxy, AcrChaos__ProxyHeal(a, b, ref, self()));
  return acr_chaos__awaitAck(ref, sym("ok"));
}

/** Acknowledge healing a single directed live link (a -> b only) using a correlated ref. */
/** @param {AcrChaos__ChaosProxyPid} proxy @param {string} a @param {string} b @caps (!io !actors) @returns {boolean} */
function acr_chaos__chaosProxyHealOneway(proxy, a, b) {
  const ref = acr_chaos__freshRef();
  send(proxy, AcrChaos__ProxyHealOneway(a, b, ref, self()));
  return acr_chaos__awaitAck(ref, sym("ok"));
}

/** Read current counters via correlated ref; negative counters signal a control timeout. */
/** @param {AcrChaos__ChaosProxyPid} proxy @caps (!io !actors) @returns {AcrChaos__ChaosProxyStats} */
function acr_chaos__chaosProxyStats(proxy) {
  const ref = acr_chaos__freshRef();
  send(proxy, AcrChaos__ProxyStats(ref, self()));
  const __xar_msg = recvTimeout(5000n); // recv-match
  if (__xar_msg === null) {
    return acr_chaos__makeChaosproxystats(-1n, -1n, -1n, -1n, -1n);
  } else {
    const __xar_m = __xar_msg[1];
    if (isStruct(__xar_m, "AcrChaos__ChaosProxyStatsReply")) {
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
/** @param {AcrChaos__ChaosProxyPid} proxy @caps (!io !actors) @returns {boolean} */
function acr_chaos__chaosProxyStop(proxy) {
  const ref = acr_chaos__freshRef();
  send(proxy, AcrChaos__ProxyStop(ref, self()));
  return acr_chaos__awaitAck(ref, sym("stopped"));
}

