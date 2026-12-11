// [Alien pure view (go) | 91 fns, 16 structs | 16 effectful]
// effects: spawn=1
package acr_chaos

// Alien semantics helpers used below
type AlSym string

type AlPid[M any] any

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alAnd(a any, b func() any) any { if alTruthy(a) { return b() }; return nil }
func alOr(a any, b func() any) any { if alTruthy(a) { return a }; return b() }
func alEq(a, b any) (eq bool) {
	switch a.(type) {
	case []any, map[any]any:
		return false
	}
	defer func() {
		if recover() != nil {
			eq = false
		}
	}()
	return a == b
}
func alEqual(a, b any) bool { // structural equality
	switch x := a.(type) {
	case []any:
		y, ok := b.([]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for i := range x {
			if !alEqual(x[i], y[i]) {
				return false
			}
		}
		return true
	case map[any]any:
		y, ok := b.(map[any]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for k, v := range x {
			yv, exists := y[k]
			if !exists || !alEqual(v, yv) {
				return false
			}
		}
		return true
	case AlPair:
		y, ok := b.(AlPair)
		return ok && alEqual(x.Head, y.Head) && alEqual(x.Tail, y.Tail)
	default:
		return alEq(a, b)
	}
}
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
func alShl(a, b int64) int64 { return int64(uint64(a) << (uint(b) & 63)) }
func alShr(a, b int64) int64 { return a >> (uint(b) & 63) }
func alAt(v any, i int64) any {
	switch x := v.(type) {
	case string:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	case []any:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []float64:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []int64:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []float32:
		if i < 0 { i += int64(len(x)) }
		return float64(x[i])
	case []int32:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	case []uint8:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	default:
		return nil
	}
}
func alLen(v any) int64 {
	switch x := v.(type) {
	case string:
		return int64(len(x))
	case []any:
		return int64(len(x))
	case []float64:
		return int64(len(x))
	case []int64:
		return int64(len(x))
	case []float32:
		return int64(len(x))
	case []int32:
		return int64(len(x))
	case []uint8:
		return int64(len(x))
	case map[any]any:
		return int64(len(x))
	case AlPair:
		var n int64
		cur := v
		for p, ok := cur.(AlPair); ok; p, ok = cur.(AlPair) {
			n++
			cur = p.Tail
		}
		if s, ok := cur.([]any); ok {
			n += int64(len(s))
		}
		return n
	default:
		return 0
	}
}
func alStr(x any) string {
	switch v := x.(type) {
	case string:
		return v
	case int64:
		if v == 0 { return "0" }
		neg := v < 0
		var u uint64
		if neg { u = uint64(-v) } else { u = uint64(v) }
		var buf [20]byte
		i := len(buf)
		for u > 0 { i--; buf[i] = byte('0' + u%10); u /= 10 }
		if neg { i--; buf[i] = '-' }
		return string(buf[i:])
	case int:
		return alStr(int64(v))
	case bool:
		if v { return "t" }
		return "nil"
	case nil:
		return "nil"
	default:
		return ""
	}
}
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alIsPair(x any) bool { _, ok := x.(AlPair); return ok }
func alGet(m any, k any) any { if mp, ok := m.(map[any]any); ok { return mp[k] }; panic("get: expected map[any]any") }
func alMapGetOr(m any, k any, d any) any {
	mp, ok := m.(map[any]any)
	if !ok {
		panic("map-get-or: expected map")
	}
	if v, found := mp[k]; found {
		return v
	}
	return d
}
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}
func alHas(m any, k any) bool { if mp, ok := m.(map[any]any); ok { _, ok := mp[k]; return ok }; panic("map-has: expected map") }
func alDel(m any, k any) map[any]any {
	mp, ok := m.(map[any]any)
	if !ok { panic("map-del: expected map") }
	out := make(map[any]any, len(mp))
	for mk, mv := range mp { if mk != k { out[mk] = mv } }
	return out
}
func alRecvTimeout(ms int64) any { _ = ms; return nil }
func alNarrow[T any](x any) T {
	var zero T
	if x == nil { return zero }
	if v, ok := x.(T); ok { return v }
	switch any(zero).(type) {
	case int64:
		if n, ok := x.(int); ok { return any(int64(n)).(T) }
		if p, ok := x.(*int64); ok && p != nil { return any(*p).(T) }
	case *int64:
		switch n := x.(type) {
		case int64: return any(&n).(T)
		case int: v := int64(n); return any(&v).(T)
		}
	case *string:
		if s, ok := x.(string); ok { return any(&s).(T) }
	case *bool:
		if b, ok := x.(bool); ok { return any(&b).(T) }
	case *float64:
		if f, ok := x.(float64); ok { return any(&f).(T) }
	}
	return x.(T)
}

// Deterministic concurrency simulation and schedule reduction, with an opt-in live ACR proxy.
// Pure simulation has no host dependencies. Live routing requires --acr and !actors/!io.
// module acr_chaos

// export: chaosrng, chaosrng-hi, chaosrng-lo, chaos-rng-splitmix, chaos-rng-new, chaos-rng-next64, chaos-rng-next, chaos-rng-range, chaos-rng-prob, chaos-rng-chance, simtimer, simclock, simtimer-fire-ms, simtimer-seq, simtimer-node, simtimer-tag, simtimer-payload, simclock-next-seq, sim-clock-new, sim-clock-now, sim-clock-pending, sim-clock-schedule, sim-clock-schedule-at, sim-clock-pop, sim-clock-advance, chaos-clock-cancel, faultconfig, simevent, traceentry, simtrace, simworld, checkresult, simevent-deliver-ms, simevent-seq, simevent-kind, simevent-src, simevent-dst, simevent-payload, traceentry-step, traceentry-virtual-ms, traceentry-kind, traceentry-src, traceentry-dst, traceentry-payload, checkresult-ok, checkresult-seed, checkresult-step, checkresult-trace, checkresult-detail, fault-config-default, fault-config-make, sim-world-new, sim-world-now, sim-world-step-count, sim-world-pending, sim-world-trace, sim-world-set-skew, sim-world-node-time, sim-world-send, sim-world-schedule-timer, sim-world-step, chaos-partition, chaos-partition-oneway, chaos-heal, chaos-heal-oneway, chaos-heal-all, chaos-is-partitioned, chaos-crash, chaos-restart, chaos-is-crashed, sim-trace-equal, sim-trace-format, chaos-check-seeds, faultop, faultschedule, shrinkresult, make-faultop, faultop-at-step, faultop-kind, faultop-a, faultop-b, faultop-param, shrinkresult-reproduced, shrinkresult-orig-len, shrinkresult-min-len, shrinkresult-evals, shrinkresult-schedule, chaos-apply-fault, chaos-schedule-step, chaos-shrink, chaosenvelope, make-chaosenvelope, chaosnodepid, chaosproxystats, chaosproxyack, chaosproxystatsreply, chaosproxyreply, chaosproxymsg, chaosproxypid, chaosenvelope-from, chaosenvelope-to, chaosenvelope-payload, chaosproxystats-delivered, chaosproxystats-dropped, chaosproxystats-partitioned, chaosproxystats-delayed, chaosproxystats-dropped-dead, chaos-proxy-start, chaos-proxy-register, chaos-proxy-send, chaos-proxy-partition, chaos-proxy-partition-oneway, chaos-proxy-heal, chaos-proxy-heal-oneway, chaos-proxy-stats, chaos-proxy-stop

// SplitMix64 state uses two unsigned 32-bit limbs, avoiding raw-i64 struct range guards.
type ChaosRng struct {
	Hi int64
	Lo int64
}

func makeChaosrng(hi int64, lo int64) ChaosRng {
	return ChaosRng{Hi: hi, Lo: lo}
}

// XOR two unsigned 64-bit words, keeping each limb fixnum-safe.
// local
func xor64(a ChaosRng, b ChaosRng) ChaosRng {
	return makeChaosrng((chaosrngHi(a) ^ chaosrngHi(b)), (chaosrngLo(a) ^ chaosrngLo(b)))
}

// Logical right shift by 1..31 bits across the unsigned limb boundary.
// local
func shr64(a ChaosRng, n int64) ChaosRng {
	return makeChaosrng(
		alShr(chaosrngHi(a), n),
		(alShr(chaosrngLo(a), n) | (alWrap(alShl(chaosrngHi(a), alWrap((32 - n)))) & 4294967295)),
	)
}

// Multiply modulo 2^64 using 16-bit schoolbook limbs; intermediates fit in 34 bits.
// local
func mul64(a ChaosRng, b ChaosRng) ChaosRng {
	a0 := (chaosrngLo(a) & 65535)
	a1 := alShr(chaosrngLo(a), 16)
	a2 := (chaosrngHi(a) & 65535)
	a3 := alShr(chaosrngHi(a), 16)
	b0 := (chaosrngLo(b) & 65535)
	b1 := alShr(chaosrngLo(b), 16)
	b2 := (chaosrngHi(b) & 65535)
	b3 := alShr(chaosrngHi(b), 16)
	c0 := (a0 * b0)
	c1 := ((a1 * b0) + (a0 * b1) + alShr(c0, 16))
	c2 := ((a2 * b0) + (a1 * b1) + (a0 * b2) + alShr(c1, 16))
	c3 := ((a3 * b0) + (a2 * b1) + (a1 * b2) + (a0 * b3) + alShr(c2, 16))
	return makeChaosrng(
		((c2 & 65535) | alWrap(alShl((c3 & 65535), 16))),
		((c0 & 65535) | alWrap(alShl((c1 & 65535), 16))),
	)
}

// Standard SplitMix64 avalanche with the published multipliers and logical shifts.
// local
func mix64(z ChaosRng) ChaosRng {
	a := mul64(xor64(z, shr64(z, 30)), makeChaosrng(3210233709, 484763065))
	b := mul64(xor64(a, shr64(a, 27)), makeChaosrng(2496678331, 321982955))
	return xor64(b, shr64(b, 31))
}

// Preserve signed seed bits, sign-extending negative guarded Alien i64 seeds into 64-bit state.
func chaosRngNew(seed int64) ChaosRng {
	return makeChaosrng((alShr(seed, 32) & 4294967295), (seed & 4294967295))
}

// Add the SplitMix64 Weyl increment with explicit carry and modulo-32-bit limb masking.
// local
func advance64(rng ChaosRng) ChaosRng {
	lo := (chaosrngLo(rng) + 2135587861)
	return makeChaosrng(((chaosrngHi(rng) + 2654435769 + alShr(lo, 32)) & 4294967295), (lo & 4294967295))
}

// Expose the exact first standard unsigned SplitMix64 output as (hi, lo) limbs.
func chaosRngSplitmix(seed int64) ChaosRng {
	return mix64(advance64(chaosRngNew(seed)))
}

// Return the exact unsigned 64-bit output limbs plus next state, without losing low output bits.
func chaosRngNext64(rng ChaosRng) struct{ Head ChaosRng; Tail ChaosRng } {
	s := advance64(rng)
	return struct{ Head ChaosRng; Tail ChaosRng }{Head: mix64(s), Tail: s}
}

// Advance the full 64-bit stream; return its top 60 bits as a guarded fixnum sample plus next state.
func chaosRngNext(rng ChaosRng) struct{ Head int64; Tail ChaosRng } {
	p := chaosRngNext64(rng)
	out := alHead(p)
	return struct{ Head int64; Tail ChaosRng }{Head: (alWrap(alShl(chaosrngHi(out), 28)) | alShr(chaosrngLo(out), 4)), Tail: alTail(p)}
}

// Reject the short modulo tail so bounded fixnum samples are unbiased.
// local
func rangeLoop(rng ChaosRng, lo int64, span int64, limit int64) struct{ Head int64; Tail ChaosRng } {
	p := chaosRngNext(rng)
	if (alHead(p) <= limit) {
		return struct{ Head int64; Tail ChaosRng }{Head: (lo + alMod(alHead(p), span)), Tail: alTail(p)}
	} else {
		return rangeLoop(alTail(p), lo, span, limit)
	}
}

// Sample inclusive fixnum bounds; spans exceeding the guarded fixnum maximum fail explicitly.
func chaosRngRange(rng ChaosRng, lo int64, hi int64) struct{ Head int64; Tail ChaosRng } {
	if (hi <= lo) {
		return struct{ Head int64; Tail ChaosRng }{Head: lo, Tail: rng}
	} else {
		span := ((hi - lo) + 1)
		if (span > 1152921504606846975) {
			panic("chaos-rng-range: span exceeds fixnum maximum")
		} else {
			return rangeLoop(rng, lo, span, ((alDiv(1152921504606846976, span) * span) - 1))
		}
	}
}

// Sample a clamped percent probability; endpoints consume no randomness.
func chaosRngProb(rng ChaosRng, pct int64) struct{ Head bool; Tail ChaosRng } {
	if (pct <= 0) {
		return struct{ Head bool; Tail ChaosRng }{Head: nil, Tail: rng}
	} else if (pct >= 100) {
		return struct{ Head bool; Tail ChaosRng }{Head: true, Tail: rng}
	} else {
		p := chaosRngRange(rng, 0, 99)
		return struct{ Head bool; Tail ChaosRng }{Head: (alHead(p) < pct), Tail: alTail(p)}
	}
}

// Sample a clamped per-thousand probability; endpoints consume no randomness.
func chaosRngChance(rng ChaosRng, permille int64) struct{ Head bool; Tail ChaosRng } {
	if (permille <= 0) {
		return struct{ Head bool; Tail ChaosRng }{Head: nil, Tail: rng}
	} else if (permille >= 1000) {
		return struct{ Head bool; Tail ChaosRng }{Head: true, Tail: rng}
	} else {
		p := chaosRngRange(rng, 0, 999)
		return struct{ Head bool; Tail ChaosRng }{Head: (alHead(p) < permille), Tail: alTail(p)}
	}
}

// Stable priority timer entry; seq breaks equal-deadline ties in insertion order.
type SimTimer struct {
	FireMs int64
	Seq int64
	Node string
	Tag AlSym
	Payload string
}

func makeSimtimer(fireMs int64, seq int64, node string, tag AlSym, payload string) SimTimer {
	return SimTimer{FireMs: fireMs, Seq: seq, Node: node, Tag: tag, Payload: payload}
}

// Immutable monotonic time and sorted timer queue, advancing directly to the next deadline.
type SimClock struct {
	NowMs int64
	NextSeq int64
	Queue []SimTimer
}

func makeSimclock(nowMs int64, nextSeq int64, queue []SimTimer) SimClock {
	return SimClock{NowMs: nowMs, NextSeq: nextSeq, Queue: queue}
}

// Restore a scanned reverse prefix without non-tail recursion.
// local
func revAppend[A any](pre []A, xs []A) []A {
	if (pre == nil) {
		return xs
	} else {
		return revAppend(alTail(pre), alCons(alHead(pre), xs))
	}
}

// Stable priority insertion keeps all timer deadlines ordered.
// local
func timerInsert(item SimTimer, q []SimTimer, acc []SimTimer) []SimTimer {
	if (q == nil) {
		return revAppend(acc, []any{item})
	} else if (simtimerFireMs(item) < simtimerFireMs(alHead(q))) {
		return revAppend(acc, alCons(item, q))
	} else {
		return timerInsert(item, alTail(q), alCons(alHead(q), acc))
	}
}

// Add two nonnegative 61-bit fixnums, saturating at i64 max (2^60 - 1) so virtual clocks never overflow.
// local
func satAddNonneg(a int64, b int64) int64 {
	if (b > alWrap((1152921504606846975 - a))) {
		return 1152921504606846975
	} else {
		return alWrap((a + b))
	}
}

// Add a nonnegative virtual clock and a signed skew, saturating at i64 max without BigInt promotion.
// local
func satAddSigned(a int64, b int64) int64 {
	if (b >= 0) {
		return satAddNonneg(a, b)
	} else {
		return alWrap((a + b))
	}
}

// Start at a nonnegative virtual millisecond timestamp.
func simClockNew(start int64) SimClock {
	return makeSimclock(func() any { if (start < 0) { return 0 }; return start }(), 0, nil)
}

// Expose the monotonic timestamp, not wall time.
func simClockNow(clk SimClock) int64 {
	return simclockNowMs(clk)
}

// Count queued timers, including deadlines already passed by explicit advance.
func simClockPending(clk SimClock) int64 {
	return alLen(simclockQueue(clk))
}

// Clamp past deadlines to now and preserve FIFO order for ties.
func simClockScheduleAt(clk SimClock, atMs int64, node string, tag AlSym, payload string) SimClock {
	now := simclockNowMs(clk)
	fire := func() any { if (atMs < now) { return now }; return atMs }()
	seq := simclockNextSeq(clk)
	return makeSimclock(
		now,
		(seq + 1),
		timerInsert(makeSimtimer(fire, seq, node, tag, payload), simclockQueue(clk), nil),
	)
}

// Schedule relative to now; negative delays are immediate and huge delays saturate at i64 max.
func simClockSchedule(clk SimClock, delay int64, node string, tag AlSym, payload string) SimClock {
	return simClockScheduleAt(
		clk,
		satAddNonneg(simClockNow(clk), func() any { if (delay < 0) { return 0 }; return delay }()),
		node,
		tag,
		payload,
	)
}

// Pop one timer and jump to its deadline; empty queues return nil without changing time.
func simClockPop(clk SimClock) struct{ Head *SimTimer; Tail SimClock } {
	q := simclockQueue(clk)
	if (q == nil) {
		return struct{ Head *SimTimer; Tail SimClock }{Head: nil, Tail: clk}
	} else {
		fire := simtimerFireMs(alHead(q))
		now := simClockNow(clk)
		return struct{ Head *SimTimer; Tail SimClock }{Head: alHead(q), Tail: makeSimclock(
			func() any { if (fire > now) { return fire }; return now }(),
			simclockNextSeq(clk),
			alTail(q),
		)}
	}
}

// Tail-recursively remove all timers matching seq while preserving deadline order.
// local
func timerRemoveSeq(seq int64, q []SimTimer, acc []SimTimer) []SimTimer {
	if (q == nil) {
		return reverse(acc)
	} else if (simtimerSeq(alHead(q)) == seq) {
		return timerRemoveSeq(seq, alTail(q), acc)
	} else {
		return timerRemoveSeq(seq, alTail(q), alCons(alHead(q), acc))
	}
}

// Cancel exactly the timer identity returned by simtimer-seq; unknown identities leave the clock unchanged.
func chaosClockCancel(clk SimClock, seq int64) SimClock {
	return makeSimclock(
		simclockNowMs(clk),
		simclockNextSeq(clk),
		timerRemoveSeq(seq, simclockQueue(clk), nil),
	)
}

// Advance monotonically without discarding overdue timers, saturating at i64 max.
func simClockAdvance(clk SimClock, delta int64) SimClock {
	return makeSimclock(
		satAddNonneg(simClockNow(clk), func() any { if (delta < 0) { return 0 }; return delta }()),
		simclockNextSeq(clk),
		simclockQueue(clk),
	)
}

// Percent probabilities and inclusive latency bounds; reorder adds extra latency.
type FaultConfig struct {
	DropPct int64
	DupPct int64
	MinDelayMs int64
	MaxDelayMs int64
	ReorderPct int64
}

func makeFaultconfig(dropPct int64, dupPct int64, minDelayMs int64, maxDelayMs int64, reorderPct int64) FaultConfig {
	return FaultConfig{DropPct: dropPct, DupPct: dupPct, MinDelayMs: minDelayMs, MaxDelayMs: maxDelayMs, ReorderPct: reorderPct}
}

// Virtual event identity survives delays and determines FIFO ties.
type SimEvent struct {
	DeliverMs int64
	Seq int64
	Kind AlSym
	Src string
	Dst string
	Payload string
}

func makeSimevent(deliverMs int64, seq int64, kind AlSym, src string, dst string, payload string) SimEvent {
	return SimEvent{DeliverMs: deliverMs, Seq: seq, Kind: kind, Src: src, Dst: dst, Payload: payload}
}

// Dispatches preserve exact application payload bytes; fault records serialize their control arguments.
type TraceEntry struct {
	Step int64
	VirtualMs int64
	Kind AlSym
	Src string
	Dst string
	Payload string
}

func makeTraceentry(step int64, virtualMs int64, kind AlSym, src string, dst string, payload string) TraceEntry {
	return TraceEntry{Step: step, VirtualMs: virtualMs, Kind: kind, Src: src, Dst: dst, Payload: payload}
}

// Chronological public trace, stored reversed inside worlds for O(1) recording.
type SimTrace = []TraceEntry

// Persistent complete simulator state. No map iteration or host entropy influences dispatch.
type SimWorld struct {
	NowMs int64
	Step int64
	NextSeq int64
	Rng ChaosRng
	Cfg FaultConfig
	Queue []SimEvent
	Partitions map[string]bool
	Crashed map[string]bool
	ClockSkew map[string]int64
	TraceRev SimTrace
}

func makeSimworld(nowMs int64, step int64, nextSeq int64, rng ChaosRng, cfg FaultConfig, queue []SimEvent, partitions map[string]bool, crashed map[string]bool, clockSkew map[string]int64, traceRev SimTrace) SimWorld {
	return SimWorld{NowMs: nowMs, Step: step, NextSeq: nextSeq, Rng: rng, Cfg: cfg, Queue: queue, Partitions: partitions, Crashed: crashed, ClockSkew: clockSkew, TraceRev: traceRev}
}

// Exact first failure, or ok with sentinel seed -1 when every checked run passes.
type CheckResult struct {
	Ok bool
	Seed int64
	Step int64
	Trace SimTrace
	Detail string
}

func makeCheckresult(ok bool, seed int64, step int64, trace SimTrace, detail string) CheckResult {
	return CheckResult{Ok: ok, Seed: seed, Step: step, Trace: trace, Detail: detail}
}

// Length framing avoids link collisions when node names themselves contain arrows or delimiters.
// local
func linkKey(a string, b string) string {
	return alCat(alStr(alLen(a)), ":", a, b)
}

// Clamp percent parameters at their public boundary.
// local
func pct(x int64) int64 {
	if (x < 0) {
		return 0
	} else if (x > 100) {
		return 100
	} else {
		return x
	}
}

// Fault-free fixed one-millisecond transport.
func faultConfigDefault() FaultConfig {
	return makeFaultconfig(0, 0, 1, 1, 0)
}

// Canonicalize public probabilities and negative/reversed latency bounds.
func faultConfigMake(drop int64, dup int64, minMs int64, maxMs int64, reorder int64) FaultConfig {
	lo := func() any { if (minMs < 0) { return 0 }; return minMs }()
	return makeFaultconfig(
		pct(drop),
		pct(dup),
		lo,
		func() any { if (maxMs < lo) { return lo }; return maxMs }(),
		pct(reorder),
	)
}

// Seed a fresh persistent network without external entropy.
func simWorldNew(seed int64, cfg FaultConfig) SimWorld {
	return makeSimworld(
		0,
		0,
		0,
		chaosRngNew(seed),
		cfg,
		nil,
		map[any]any{},
		map[any]any{},
		map[any]any{},
		nil,
	)
}

// Expose global virtual time, unaffected by node skew.
func simWorldNow(w SimWorld) int64 {
	return simworldNowMs(w)
}

// Count dispatched queue entries, including blocked arrivals.
func simWorldStepCount(w SimWorld) int64 {
	return simworldStep(w)
}

// Count queued messages and timers.
func simWorldPending(w SimWorld) int64 {
	return alLen(simworldQueue(w))
}

// Return chronological immutable records.
func simWorldTrace(w SimWorld) SimTrace {
	return reverse(simworldTraceRev(w))
}

// Copy a named world with only the specified (:field expression) overrides.
// macro
func chaosWorldWith(w any, changes ...any) any {
	field := func(key any, keep any) any {
		change := assoc(key, changes)
		if alTruthy(change) {
			return alHead(alTail(change))
		} else {
			return keep
		}
	}
	return []any{
		alSym("make-simworld"),
		field(alSym(":now-ms"), []any{alSym("simworld-now-ms"), w}),
		field(alSym(":step"), []any{alSym("simworld-step"), w}),
		field(alSym(":next-seq"), []any{alSym("simworld-next-seq"), w}),
		field(alSym(":rng"), []any{alSym("simworld-rng"), w}),
		field(alSym(":cfg"), []any{alSym("simworld-cfg"), w}),
		field(alSym(":queue"), []any{alSym("simworld-queue"), w}),
		field(alSym(":partitions"), []any{alSym("simworld-partitions"), w}),
		field(alSym(":crashed"), []any{alSym("simworld-crashed"), w}),
		field(alSym(":clock-skew"), []any{alSym("simworld-clock-skew"), w}),
		field(alSym(":trace-rev"), []any{alSym("simworld-trace-rev"), w}),
	}
}

// Record control faults and dispatches without advancing the dispatch step.
// local
func record(w SimWorld, kind AlSym, a string, b string, payload string) SimWorld {
	return chaosWorldWith(
		w,
		_traceRev(alCons(makeTraceentry(simworldStep(w), simworldNowMs(w), kind, a, b, payload), simworldTraceRev(w))),
	)
}

// Replace network partitions while retaining every other world component.
// local
func setParts(w SimWorld, parts map[string]bool) SimWorld {
	return chaosWorldWith(w, _partitions(parts))
}

// Set and trace local skew; it never changes the global scheduler's monotonic ordering.
func simWorldSetSkew(w SimWorld, node string, skew int64) SimWorld {
	return record(
		chaosWorldWith(w, _clockSkew(alPut(simworldClockSkew(w), node, skew))),
		alSym("skew"),
		node,
		node,
		alStr(skew),
	)
}

// Local perceived time may be negative; positive overflow saturates at i64 max.
func simWorldNodeTime(w SimWorld, node string) int64 {
	return satAddSigned(simWorldNow(w), alMapGetOr(simworldClockSkew(w), node, 0))
}

// Block a directed link, without blocking reverse traffic.
func chaosPartitionOneway(w SimWorld, a string, b string) SimWorld {
	return record(
		setParts(w, alPut(simworldPartitions(w), linkKey(a, b), true)),
		alSym("partition-oneway"),
		a,
		b,
		"",
	)
}

// Block both directed links atomically.
func chaosPartition(w SimWorld, a string, b string) SimWorld {
	return record(
		setParts(w, alPut(alPut(simworldPartitions(w), linkKey(a, b), true), linkKey(b, a), true)),
		alSym("partition"),
		a,
		b,
		"",
	)
}

// Heal only the selected direction, retaining reverse-link isolation.
func chaosHealOneway(w SimWorld, a string, b string) SimWorld {
	return record(setParts(w, alDel(simworldPartitions(w), linkKey(a, b))), alSym("heal-oneway"), a, b, "")
}

// Heal both directed links without affecting unrelated partitions.
func chaosHeal(w SimWorld, a string, b string) SimWorld {
	return record(
		setParts(w, alDel(alDel(simworldPartitions(w), linkKey(a, b)), linkKey(b, a))),
		alSym("heal"),
		a,
		b,
		"",
	)
}

// Heal every link explicitly, recording the transition.
func chaosHealAll(w SimWorld) SimWorld {
	return record(setParts(w, map[any]any{}), alSym("heal-all"), "", "", "")
}

// Query a directed partition using a collision-free key.
func chaosIsPartitioned(w SimWorld, a string, b string) bool {
	return alNarrow[bool](alMapGetOr(simworldPartitions(w), linkKey(a, b), nil))
}

// Tail-recursively purge all pending timers destined for a crashed node.
// local
func purgeNodeTimers(node string, q []SimEvent, acc []SimEvent) []SimEvent {
	if (q == nil) {
		return reverse(acc)
	} else if (alEq(simeventKind(alHead(q)), alSym("timer")) && alEqual(simeventDst(alHead(q)), node)) {
		return purgeNodeTimers(node, alTail(q), acc)
	} else {
		return purgeNodeTimers(node, alTail(q), alCons(alHead(q), acc))
	}
}

// Purge volatile timers on crash and queue lifecycle notifications for the workload callback.
// local
func nodeStatus(w SimWorld, node string, down bool) SimWorld {
	q := func() any { if alTruthy(down) { return purgeNodeTimers(node, simworldQueue(w), nil) }; return simworldQueue(w) }()
	seq := simworldNextSeq(w)
	kind := func() any { if alTruthy(down) { return alSym("crash") }; return alSym("restart") }()
	return record(
		chaosWorldWith(
			w,
			_nextSeq((seq + 1)),
			_queue(eventInsert(makeSimevent(simWorldNow(w), seq, kind, node, node, ""), q, nil)),
			_crashed(alPut(simworldCrashed(w), node, down)),
		),
		kind,
		node,
		node,
		"",
	)
}

// Crash purges this node's timers; in-flight packets to other nodes retain their transport semantics.
func chaosCrash(w SimWorld, node string) SimWorld {
	return nodeStatus(w, node, true)
}

// Restart notifies the workload to initialize fresh volatile state, without resurrecting old timers.
func chaosRestart(w SimWorld, node string) SimWorld {
	return nodeStatus(w, node, nil)
}

// Query virtual liveness.
func chaosIsCrashed(w SimWorld, node string) bool {
	return alNarrow[bool](alMapGetOr(simworldCrashed(w), node, nil))
}

// Compare priority by deadline and immutable event sequence.
// local
func eventBefore(a SimEvent, b SimEvent) bool {
	return ((simeventDeliverMs(a) < simeventDeliverMs(b)) ||
		((simeventDeliverMs(a) == simeventDeliverMs(b)) && (simeventSeq(a) < simeventSeq(b))))
}

// Stable sorted insertion supports jitter, duplicates, and explicit queue delay faults.
// local
func eventInsert(ev SimEvent, q []SimEvent, acc []SimEvent) []SimEvent {
	if (q == nil) {
		return revAppend(acc, []any{ev})
	} else if alTruthy(eventBefore(ev, alHead(q))) {
		return revAppend(acc, alCons(ev, q))
	} else {
		return eventInsert(ev, alTail(q), alCons(alHead(q), acc))
	}
}

// Replace queue, RNG, and next sequence together after scheduling.
// local
func setQueue(w SimWorld, q []SimEvent, rng ChaosRng, seq int64) SimWorld {
	return chaosWorldWith(w, _nextSeq(seq), _rng(rng), _queue(q))
}

// Sample transport jitter; reorder extends a subset of deadlines by up to four jitter spans,
// clamping span products and sums to 61-bit i64 max so extreme FaultConfigs never overflow.
// local
func sampleDelay(rng ChaosRng, cfg FaultConfig) struct{ Head int64; Tail ChaosRng } {
	lo := faultconfigMinDelayMs(cfg)
	hi0 := faultconfigMaxDelayMs(cfg)
	hi := func() any { if (alWrap((hi0 - lo)) >= 1152921504606846975) { return alWrap((hi0 - 1)) }; return hi0 }()
	p := chaosRngRange(rng, lo, hi)
	r := chaosRngProb(alTail(p), faultconfigReorderPct(cfg))
	if alTruthy(alHead(r)) {
		span := alWrap((alWrap((hi - lo)) + 1))
		extraHi := func() any { if (span > 288230376151711743) { return 1152921504606846975 }; return alWrap((span * 4)) }()
		extra := chaosRngRange(alTail(r), span, extraHi)
		return struct{ Head int64; Tail ChaosRng }{Head: satAddNonneg(alHead(p), alHead(extra)), Tail: alTail(extra)}
	} else {
		return struct{ Head int64; Tail ChaosRng }{Head: alHead(p), Tail: alTail(r)}
	}
}

// Queue a transport message or timer with a clamped deadline and a fresh sequence number.
// local
func enqueueEvent(w SimWorld, kind AlSym, a string, b string, payload string, delay int64, rng ChaosRng) SimWorld {
	seq := simworldNextSeq(w)
	due := satAddNonneg(simWorldNow(w), func() any { if (delay < 0) { return 0 }; return delay }())
	ev := makeSimevent(due, seq, kind, a, b, payload)
	return setQueue(w, eventInsert(ev, simworldQueue(w), nil), rng, (seq + 1))
}

// Apply send-time faults and independently jitter duplicates; blocked sends are traced and consume no RNG draws.
func simWorldSend(w SimWorld, a string, b string, payload string) SimWorld {
	if (alTruthy(chaosIsCrashed(w, a)) ||
		alTruthy(chaosIsCrashed(w, b)) ||
		alTruthy(chaosIsPartitioned(w, a, b))) {
		return record(w, alSym("drop"), a, b, payload)
	} else {
		cfg := simworldCfg(w)
		drop := chaosRngProb(simworldRng(w), faultconfigDropPct(cfg))
		if alTruthy(alHead(drop)) {
			return record(
				setQueue(w, simworldQueue(w), alTail(drop), simworldNextSeq(w)),
				alSym("drop"),
				a,
				b,
				payload,
			)
		} else {
			delay := sampleDelay(alTail(drop), cfg)
			dup := chaosRngProb(alTail(delay), faultconfigDupPct(cfg))
			w1 := enqueueEvent(w, alSym("msg"), a, b, payload, alHead(delay), alTail(dup))
			if alTruthy(alHead(dup)) {
				d2 := sampleDelay(alTail(dup), cfg)
				return record(
					enqueueEvent(w1, alSym("msg"), a, b, payload, alHead(d2), alTail(d2)),
					alSym("dup"),
					a,
					b,
					payload,
				)
			} else {
				return w1
			}
		}
	}
}

// Node timers bypass partitions; attempts to schedule while crashed are dropped immediately.
func simWorldScheduleTimer(w SimWorld, delay int64, node string, payload string) SimWorld {
	if alTruthy(chaosIsCrashed(w, node)) {
		return record(w, alSym("drop"), node, node, payload)
	} else {
		return enqueueEvent(w, alSym("timer"), node, node, payload, delay, simworldRng(w))
	}
}

// Dispatch exactly one queue entry. nil means empty OR blocked; callers inspect pending count to continue.
func simWorldStep(w SimWorld) struct{ Head *SimEvent; Tail SimWorld } {
	q := simworldQueue(w)
	if (q == nil) {
		return struct{ Head *SimEvent; Tail SimWorld }{Head: nil, Tail: w}
	} else {
		ev := alHead(q)
		atMs := simeventDeliverMs(ev)
		now := simWorldNow(w)
		w1 := chaosWorldWith(
			w,
			_nowMs(func() any { if (atMs > now) { return atMs }; return now }()),
			_step((simworldStep(w) + 1)),
			_queue(alTail(q)),
		)
		blocked := alAnd(
			(!(alEq(simeventKind(ev), alSym("crash")) || alEq(simeventKind(ev), alSym("restart")))),
			func() any {
				return alOr(
					chaosIsCrashed(w, simeventDst(ev)),
					func() any {
						return alAnd(
							alEq(simeventKind(ev), alSym("msg")),
							func() any {
								return chaosIsPartitioned(w, simeventSrc(ev), simeventDst(ev))
							},
						)
					},
				)
			},
		)
		return struct{ Head *SimEvent; Tail SimWorld }{Head: func() any { if alTruthy(blocked) { return nil }; return ev }(), Tail: record(
			w1,
			func() any { if alTruthy(blocked) { return alSym("drop") }; return simeventKind(ev) }(),
			simeventSrc(ev),
			simeventDst(ev),
			simeventPayload(ev),
		)}
	}
}

// Compare all record fields, including payload bytes and fault transitions.
func simTraceEqual(a SimTrace, b SimTrace) bool {
	return alEqual(a, b)
}

// Canonical S-expression serialization is unambiguous even for newlines, arrows, and quotes in payloads.
func simTraceFormat(tr SimTrace) string {
	return alStr(tr)
}

// Check initial state and every dispatch, bounding dropped arrivals as well as delivered events.
// local
func runSeed[S any](seed int64, rem int64, state S, w SimWorld, stepFn func(SimEvent, S, SimWorld) struct{ Head S; Tail SimWorld }, inv func(S, SimWorld) *string) *CheckResult {
	err := inv(state, w)
	if (!(err == nil)) {
		return makeCheckresult(nil, seed, simworldStep(w), simWorldTrace(w), err)
	} else if ((rem <= 0) || (simWorldPending(w) == 0)) {
		return nil
	} else {
		p := simWorldStep(w)
		ev := alHead(p)
		w1 := alTail(p)
		if (ev == nil) {
			return runSeed(seed, (rem - 1), state, w1, stepFn, inv)
		} else {
			res := stepFn(ev, state, w1)
			return runSeed(seed, (rem - 1), alHead(res), alTail(res), stepFn, inv)
		}
	}
}

// Stop at the first failing seed and retain its exact diagnostic and trace.
// local
func seedsLoop[S any](seed int64, n int64, steps int64, cfg FaultConfig, init func(int64, SimWorld) struct{ Head S; Tail SimWorld }, stepFn func(SimEvent, S, SimWorld) struct{ Head S; Tail SimWorld }, inv func(S, SimWorld) *string) CheckResult {
	if (n <= 0) {
		return makeCheckresult(true, -1, 0, nil, "")
	} else {
		p := init(seed, simWorldNew(seed, cfg))
		fail := runSeed(seed, steps, alHead(p), alTail(p), stepFn, inv)
		nextSeed := func() any { if (seed == 1152921504606846975) { return -1152921504606846976 }; return alWrap((seed + 1)) }()
		if (fail == nil) {
			return seedsLoop(nextSeed, (n - 1), steps, cfg, init, stepFn, inv)
		} else {
			return fail
		}
	}
}

// Workload transitions and invariant are pure callbacks; nil diagnostic means invariant holds.
func chaosCheckSeeds[S any](seed int64, n int64, steps int64, cfg FaultConfig, init func(int64, SimWorld) struct{ Head S; Tail SimWorld }, stepFn func(SimEvent, S, SimWorld) struct{ Head S; Tail SimWorld }, inv func(S, SimWorld) *string) CheckResult {
	return seedsLoop(seed, n, steps, cfg, init, stepFn, inv)
}

// Faults apply before dispatch at-step; delay/drop select queued messages by directed link.
type FaultOp struct {
	AtStep int64
	Kind AlSym
	A string
	B string
	Param int64
}

func makeFaultop(atStep int64, kind AlSym, a string, b string, param int64) FaultOp {
	return FaultOp{AtStep: atStep, Kind: kind, A: a, B: b, Param: param}
}

// Replay schedules use nonnegative nondecreasing dispatch indexes, not stable event identities.
type FaultSchedule = []FaultOp

// Shrinker result reports reproduction and predicate evaluations, never claiming global minimality.
type ShrinkResult struct {
	Reproduced bool
	OrigLen int64
	MinLen int64
	Evals int64
	Schedule FaultSchedule
}

func makeShrinkresult(reproduced bool, origLen int64, minLen int64, evals int64, schedule FaultSchedule) ShrinkResult {
	return ShrinkResult{Reproduced: reproduced, OrigLen: origLen, MinLen: minLen, Evals: evals, Schedule: schedule}
}

// Rebuild a sorted event queue after delaying or dropping every queued message on a directed link.
// local
func faultQueue(q []SimEvent, op FaultOp, out []SimEvent) []SimEvent {
	if (q == nil) {
		return out
	} else {
		ev := alHead(q)
		hit := (alEq(simeventKind(ev), alSym("msg")) &&
			alEqual(simeventSrc(ev), faultopA(op)) &&
			alEqual(simeventDst(ev), faultopB(op)))
		if (alTruthy(hit) && alEq(faultopKind(op), alSym("drop"))) {
			return faultQueue(alTail(q), op, out)
		} else if (alTruthy(hit) && alEq(faultopKind(op), alSym("delay"))) {
			d := faultopParam(op)
			return faultQueue(
				alTail(q),
				op,
				eventInsert(
					makeSimevent(
						satAddNonneg(simeventDeliverMs(ev), func() any { if (d < 0) { return 0 }; return d }()),
						simeventSeq(ev),
						simeventKind(ev),
						simeventSrc(ev),
						simeventDst(ev),
						simeventPayload(ev),
					),
					out,
					nil,
				),
			)
		} else {
			return faultQueue(alTail(q), op, eventInsert(ev, out, nil))
		}
	}
}

// Apply one explicit injection now; schedule timing belongs to chaos-schedule-step, not this primitive.
func chaosApplyFault(w SimWorld, op FaultOp) SimWorld {
	k := faultopKind(op)
	a := faultopA(op)
	b := faultopB(op)
	p := faultopParam(op)
	if alEq(k, alSym("partition")) {
		return chaosPartition(w, a, b)
	} else if alEq(k, alSym("partition-oneway")) {
		return chaosPartitionOneway(w, a, b)
	} else if alEq(k, alSym("heal-oneway")) {
		return chaosHealOneway(w, a, b)
	} else if alEq(k, alSym("heal")) {
		return chaosHeal(w, a, b)
	} else if alEq(k, alSym("heal-all")) {
		return chaosHealAll(w)
	} else if alEq(k, alSym("crash")) {
		return chaosCrash(w, a)
	} else if alEq(k, alSym("restart")) {
		return chaosRestart(w, a)
	} else if alEq(k, alSym("skew")) {
		return simWorldSetSkew(w, a, p)
	} else if alEq(k, alSym("inject")) {
		return record(simWorldScheduleTimer(w, p, a, b), alSym("inject"), a, a, alStr([]any{p, b}))
	} else if (alEq(k, alSym("drop")) || alEq(k, alSym("delay"))) {
		return record(
			setQueue(w, faultQueue(simworldQueue(w), op, nil), simworldRng(w), simworldNextSeq(w)),
			k,
			a,
			b,
			alStr(p),
		)
	} else {
		panic(alCat("chaos-apply-fault: unknown kind ", alStr(k)))
	}
}

// Reject malformed ordering rather than silently re-timing a fault hidden behind a later index.
// local
func validateSchedule(sched FaultSchedule, previous int64) bool {
	if (sched == nil) {
		return true
	} else {
		atStep := faultopAtStep(alHead(sched))
		if (atStep < previous) {
			panic("chaos schedule: indexes must be nonnegative and nondecreasing")
		} else {
			return validateSchedule(alTail(sched), atStep)
		}
	}
}

// Apply the validated due prefix, preserving order for equal dispatch indexes.
// local
func applyDue(w SimWorld, sched FaultSchedule) struct{ Head FaultSchedule; Tail SimWorld } {
	if ((sched == nil) || (faultopAtStep(alHead(sched)) > simworldStep(w))) {
		return struct{ Head FaultSchedule; Tail SimWorld }{Head: sched, Tail: w}
	} else {
		return applyDue(chaosApplyFault(w, alHead(sched)), alTail(sched))
	}
}

// Apply all due faults without dispatching; retained indexes refer to the reduced run's dispatch count.
func chaosScheduleStep(w SimWorld, sched FaultSchedule) struct{ Head FaultSchedule; Tail SimWorld } {
	validateSchedule(sched, 0)
	return applyDue(w, sched)
}

// Remove a contiguous list interval without changing retained fault dispatch indexes.
// local
func removeRange(xs FaultSchedule, lo int64, hi int64, idx int64, acc FaultSchedule) FaultSchedule {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return removeRange(
			alTail(xs),
			lo,
			hi,
			(idx + 1),
			func() any { if ((idx >= lo) && (idx < hi)) { return acc }; return alCons(alHead(xs), acc) }(),
		)
	}
}

// Extract a contiguous chunk for the subset phase of ddmin.
// local
func takeRange(xs FaultSchedule, lo int64, hi int64, idx int64, acc FaultSchedule) FaultSchedule {
	if ((xs == nil) || (idx >= hi)) {
		return reverse(acc)
	} else {
		return takeRange(
			alTail(xs),
			lo,
			hi,
			(idx + 1),
			func() any { if (idx >= lo) { return alCons(alHead(xs), acc) }; return acc }(),
		)
	}
}

// Test subsets then complements; nil is only a miss because empty failure is checked before ddmin.
// local
func tryChunks(xs FaultSchedule, n int64, idx int64, subset bool, evals int64, pred func(FaultSchedule) bool) struct{ Head *FaultSchedule; Tail int64 } {
	if (idx >= n) {
		return struct{ Head *FaultSchedule; Tail int64 }{Head: nil, Tail: evals}
	} else {
		total := alLen(xs)
		lo := alDiv((total * idx), n)
		hi := alDiv((total * (idx + 1)), n)
		cand := func() any { if alTruthy(subset) { return takeRange(xs, lo, hi, 0, nil) }; return removeRange(xs, lo, hi, 0, nil) }()
		if alTruthy(pred(cand)) {
			return struct{ Head *FaultSchedule; Tail int64 }{Head: cand, Tail: (evals + 1)}
		} else {
			return tryChunks(xs, n, (idx + 1), subset, (evals + 1), pred)
		}
	}
}

// Refine binary partitions until every single deletion is tested on the final failing sequence.
// local
func ddmin(xs FaultSchedule, n int64, orig int64, evals int64, pred func(FaultSchedule) bool) ShrinkResult {
	total := alLen(xs)
	if (total <= 1) {
		return makeShrinkresult(true, orig, total, evals, xs)
	} else {
		gran := func() any { if (n > total) { return total }; return n }()
		sub := tryChunks(xs, gran, 0, true, evals, pred)
		if (!(alHead(sub) == nil)) {
			return ddmin(alHead(sub), 2, orig, alTail(sub), pred)
		} else {
			comp := func() any { if (gran == 2) { return alCons(nil, alTail(sub)) }; return tryChunks(xs, gran, 0, nil, alTail(sub), pred) }()
			if (!(alHead(comp) == nil)) {
				return ddmin(
					alHead(comp),
					func() any { if (gran > 2) { return (gran - 1) }; return 2 }(),
					orig,
					alTail(comp),
					pred,
				)
			} else if (gran < total) {
				return ddmin(xs, (gran * 2), orig, alTail(comp), pred)
			} else {
				return makeShrinkresult(true, orig, total, alTail(comp), xs)
			}
		}
	}
}

// The pure predicate must identify the SAME violation, not just any failure. Result is 1-minimal.
func chaosShrink(sched FaultSchedule, pred func(FaultSchedule) bool) ShrinkResult {
	validateSchedule(sched, 0)
	orig := alLen(sched)
	if (!alTruthy(pred(sched))) {
		return makeShrinkresult(nil, orig, orig, 1, sched)
	} else if (sched == nil) {
		return makeShrinkresult(true, 0, 0, 1, nil)
	} else if alTruthy(pred(nil)) {
		return makeShrinkresult(true, orig, 0, 2, nil)
	} else {
		return ddmin(sched, 2, orig, 2, pred)
	}
}

// Routed application envelope shared by all registered actors.
type ChaosEnvelope struct {
	From string
	To_2 string
	Payload string
}

func makeChaosenvelope(from string, to_2 string, payload string) ChaosEnvelope {
	return ChaosEnvelope{From: from, To_2: to_2, Payload: payload}
}

// Wave-T9A typed target mailbox, never an erased pid.
type ChaosNodePid = AlPid[ChaosEnvelope]

// Live routing counters count attempted delivery, drops, partition blocks, delayed sends, and dead targets.
type ChaosProxyStats struct {
	Delivered int64
	Dropped int64
	Partitioned int64
	Delayed int64
	DroppedDead int64
}

func makeChaosproxystats(delivered int64, dropped int64, partitioned int64, delayed int64, droppedDead int64) ChaosProxyStats {
	return ChaosProxyStats{Delivered: delivered, Dropped: dropped, Partitioned: partitioned, Delayed: delayed, DroppedDead: droppedDead}
}

// Correlated control acknowledgement carrying the caller's request ref and status tag.
type ChaosProxyAck struct {
	Ref int64
	Status AlSym
}

func makeChaosproxyack(ref int64, status AlSym) ChaosProxyAck {
	return ChaosProxyAck{Ref: ref, Status: status}
}

// Correlated stats response carrying the caller's request ref and counter snapshot.
type ChaosProxyStatsReply struct {
	Ref int64
	Stats ChaosProxyStats
}

func makeChaosproxystatsreply(ref int64, stats ChaosProxyStats) ChaosProxyStatsReply {
	return ChaosProxyStatsReply{Ref: ref, Stats: stats}
}

// Control response mailbox is separate from the target application mailbox.
type ChaosProxyReply = any /* ChaosProxyAck | ChaosProxyStatsReply */

// Typed live proxy protocol; serialized controls form barriers for earlier sends from the same caller.
type ChaosProxyMsg interface {
	isChaosProxyMsg()
}

type ProxyRegister struct {
	Name string
	Target ChaosNodePid
	Ref int64
	ReplyTo AlPid[ChaosProxyReply]
}

func (ProxyRegister) isChaosProxyMsg() {}

type ProxySend struct {
	From string
	To_2 string
	Payload string
}

func (ProxySend) isChaosProxyMsg() {}

type ProxyPartition struct {
	A string
	B string
	Ref int64
	ReplyTo AlPid[ChaosProxyReply]
}

func (ProxyPartition) isChaosProxyMsg() {}

type ProxyPartitionOneway struct {
	A string
	B string
	Ref int64
	ReplyTo AlPid[ChaosProxyReply]
}

func (ProxyPartitionOneway) isChaosProxyMsg() {}

type ProxyHeal struct {
	A string
	B string
	Ref int64
	ReplyTo AlPid[ChaosProxyReply]
}

func (ProxyHeal) isChaosProxyMsg() {}

type ProxyHealOneway struct {
	A string
	B string
	Ref int64
	ReplyTo AlPid[ChaosProxyReply]
}

func (ProxyHealOneway) isChaosProxyMsg() {}

type ProxyStats struct {
	Ref int64
	ReplyTo AlPid[ChaosProxyReply]
}

func (ProxyStats) isChaosProxyMsg() {}

type ProxyStop struct {
	Ref int64
	ReplyTo AlPid[ChaosProxyReply]
}

func (ProxyStop) isChaosProxyMsg() {}

// Typed proxy actor mailbox.
type ChaosProxyPid = AlPid[ChaosProxyMsg]

// Pending live envelope priority; wall deadlines are not a deterministic replay guarantee.
type ProxyPending struct {
	DueMs int64
	Seq int64
	From string
	To_2 string
	Payload string
}

func makeProxypending(dueMs int64, seq int64, from string, to_2 string, payload string) ProxyPending {
	return ProxyPending{DueMs: dueMs, Seq: seq, From: from, To_2: to_2, Payload: payload}
}

// Isolate host time at the live adapter boundary.
// local
// !caps: !io
func wallMs() int64 {
	return alDiv(sysTimeNs(), 1000000)
}

// Mint a monotonic positive fixnum correlation token for synchronous proxy controls.
// local
// !caps: !io
func freshRef() int64 {
	v := (sysTimeNs() & 1152921504606846975)
	if (v == 0) {
		return 1
	} else {
		return v
	}
}

// Stable deadline insertion for seeded delays.
// local
func pendingInsert(ev ProxyPending, q []ProxyPending, acc []ProxyPending) []ProxyPending {
	if (q == nil) {
		return revAppend(acc, []any{ev})
	} else if (proxypendingDueMs(ev) < proxypendingDueMs(alHead(q))) {
		return revAppend(acc, alCons(ev, q))
	} else {
		return pendingInsert(ev, alTail(q), alCons(alHead(q), acc))
	}
}

// Evict every node alias pointing to a dead pid and mark those names as dead.
// local
func evictDeadKeys[M any](ks []string, deadPid AlPid[M], nodes map[string]ChaosNodePid, dead map[string]bool) struct{ Head map[string]ChaosNodePid; Tail map[string]bool } {
	if (ks == nil) {
		return struct{ Head map[string]ChaosNodePid; Tail map[string]bool }{Head: nodes, Tail: dead}
	} else {
		k := alHead(ks)
		if alEqual(nodes[k], deadPid) {
			return evictDeadKeys(alTail(ks), deadPid, alDel(nodes, k), alPut(dead, k, true))
		} else {
			return evictDeadKeys(alTail(ks), deadPid, nodes, dead)
		}
	}
}

// Non-blockingly process all queued monitor DOWN notices before routing or flushing messages.
// local
// !caps: !actors
func drainDowns(nodes map[string]ChaosNodePid, dead map[string]bool) struct{ Head map[string]ChaosNodePid; Tail map[string]bool } {
	__xar_msg := alRecvTimeout(0) // recv-match
	if __xar_msg == nil {
		return struct{ Head map[string]ChaosNodePid; Tail map[string]bool }{Head: nodes, Tail: dead}
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if (alIsPair(__xar_m) &&
			(alHead(__xar_m) == alSym("down")) &&
			(alIsPair(alTail(__xar_m)) &&
				(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
			p := alHead(alTail(__xar_m))
			_ = p
			_reason := alHead(alTail(alTail(__xar_m)))
			_ = _reason
			if alTruthy(pidp(p)) {
				next := evictDeadKeys(mapKeys(nodes), p, nodes, dead)
				return drainDowns(alHead(next), alTail(next))
			}
		}
		if (alIsPair(__xar_m) &&
			(alHead(__xar_m) == alSym(":down")) &&
			(alIsPair(alTail(__xar_m)) &&
				(alIsPair(alTail(alTail(__xar_m))) &&
					(alIsPair(alTail(alTail(alTail(__xar_m)))) && (alTail(alTail(alTail(alTail(__xar_m)))) == nil))))) {
			_ref := alHead(alTail(__xar_m))
			_ = _ref
			p := alHead(alTail(alTail(__xar_m)))
			_ = p
			_reason := alHead(alTail(alTail(alTail(__xar_m))))
			_ = _reason
			if alTruthy(pidp(p)) {
				next := evictDeadKeys(mapKeys(nodes), p, nodes, dead)
				return drainDowns(alHead(next), alTail(next))
			}
		}
		panic("non-exhaustive")
	}
}

// Attempt delivery only to live, unpartitioned targets; dead targets increment dropped-dead.
// local
// !caps: (!actors !try)
func deliver(nodes map[string]ChaosNodePid, dead map[string]bool, parts map[string]bool, st ChaosProxyStats, a string, b string, payload string) ChaosProxyStats {
	d := chaosproxystatsDelivered(st)
	dr := chaosproxystatsDropped(st)
	p := chaosproxystatsPartitioned(st)
	dl := chaosproxystatsDelayed(st)
	dd := chaosproxystatsDroppedDead(st)
	if alTruthy(alMapGetOr(parts, linkKey(a, b), nil)) {
		return makeChaosproxystats(d, dr, (p + 1), dl, dd)
	} else if (!(alHas(nodes, b))) {
		if alTruthy(alMapGetOr(dead, b, nil)) {
			return makeChaosproxystats(d, dr, p, dl, (dd + 1))
		} else {
			return makeChaosproxystats(d, (dr + 1), p, dl, dd)
		}
	} else {
		res := xaTry(
			func() any {
				return send(nodes[b], makeChaosenvelope(a, b, payload))
			},
		)
		if alEq(alAt(res, 0), alSym("ok")) {
			return makeChaosproxystats((d + 1), dr, p, dl, dd)
		} else {
			return makeChaosproxystats(d, dr, p, dl, (dd + 1))
		}
	}
}

// Flush due envelopes before receiving the next control, rechecking partitions and liveness on arrival.
// local
// !caps: (!actors !try)
func flush(now int64, q []ProxyPending, nodes map[string]ChaosNodePid, dead map[string]bool, parts map[string]bool, st ChaosProxyStats) struct{ Head []ProxyPending; Tail ChaosProxyStats } {
	if ((q == nil) || (proxypendingDueMs(alHead(q)) > now)) {
		return struct{ Head []ProxyPending; Tail ChaosProxyStats }{Head: q, Tail: st}
	} else {
		ev := alHead(q)
		return flush(
			now,
			alTail(q),
			nodes,
			dead,
			parts,
			deliver(
				nodes,
				dead,
				parts,
				st,
				proxypendingFrom(ev),
				proxypendingTo(ev),
				proxypendingPayload(ev),
			),
		)
	}
}

// Tail-position recv-match loop routes deterministic decisions; live wall-time interleavings are not replayable.
// local
// !caps: (!io !actors !try)
func proxyLoop(rng ChaosRng, cfg FaultConfig, nodes map[string]ChaosNodePid, dead map[string]bool, parts map[string]bool, q []ProxyPending, seq int64, stats ChaosProxyStats) AlSym {
	drained := drainDowns(nodes, dead)
	liveNodes := alHead(drained)
	deadNodes := alTail(drained)
	now := wallMs()
	f := flush(now, q, liveNodes, deadNodes, parts, stats)
	pending := alHead(f)
	st := alTail(f)
	wait := func() any {
		if (pending == nil) {
			return 5000
		} else {
			d := (proxypendingDueMs(alHead(pending)) - now)
			if (d <= 0) {
				return 1
			} else if (d > 5000) {
				return 5000
			} else {
				return d
			}
		}
	}()
	__xar_msg := alRecvTimeout(wait) // recv-match
	if __xar_msg == nil {
		return proxyLoop(rng, cfg, liveNodes, deadNodes, parts, pending, seq, st)
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if (alIsPair(__xar_m) &&
			(alHead(__xar_m) == alSym("down")) &&
			(alIsPair(alTail(__xar_m)) &&
				(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
			p := alHead(alTail(__xar_m))
			_ = p
			_reason := alHead(alTail(alTail(__xar_m)))
			_ = _reason
			if alTruthy(pidp(p)) {
				next := evictDeadKeys(mapKeys(liveNodes), p, liveNodes, deadNodes)
				return proxyLoop(rng, cfg, alHead(next), alTail(next), parts, pending, seq, st)
			}
		}
		if (alIsPair(__xar_m) &&
			(alHead(__xar_m) == alSym(":down")) &&
			(alIsPair(alTail(__xar_m)) &&
				(alIsPair(alTail(alTail(__xar_m))) &&
					(alIsPair(alTail(alTail(alTail(__xar_m)))) && (alTail(alTail(alTail(alTail(__xar_m)))) == nil))))) {
			_ref := alHead(alTail(__xar_m))
			_ = _ref
			p := alHead(alTail(alTail(__xar_m)))
			_ = p
			_reason := alHead(alTail(alTail(alTail(__xar_m))))
			_ = _reason
			if alTruthy(pidp(p)) {
				next := evictDeadKeys(mapKeys(liveNodes), p, liveNodes, deadNodes)
				return proxyLoop(rng, cfg, alHead(next), alTail(next), parts, pending, seq, st)
			}
		}
		if __xar_v, ok := __xar_m.(ProxyRegister); ok {
			name := __xar_v.Name
			_ = name
			target := __xar_v.Target
			_ = target
			ref := __xar_v.Ref
			_ = ref
			reply := __xar_v.ReplyTo
			_ = reply
			if (alHas(liveNodes, name) && alEqual(alGet(liveNodes, name), target)) {
				_ = nil
			} else {
				monitor(target)
			}
			next := drainDowns(alPut(liveNodes, name, target), alDel(deadNodes, name))
			send(reply, makeChaosproxyack(ref, alSym("ok")))
			return proxyLoop(rng, cfg, alHead(next), alTail(next), parts, pending, seq, st)
		}
		if __xar_v, ok := __xar_m.(ProxyPartition); ok {
			a := __xar_v.A
			_ = a
			b := __xar_v.B
			_ = b
			ref := __xar_v.Ref
			_ = ref
			reply := __xar_v.ReplyTo
			_ = reply
			send(reply, makeChaosproxyack(ref, alSym("ok")))
			return proxyLoop(
				rng,
				cfg,
				liveNodes,
				deadNodes,
				alPut(alPut(parts, linkKey(a, b), true), linkKey(b, a), true),
				pending,
				seq,
				st,
			)
		}
		if __xar_v, ok := __xar_m.(ProxyPartitionOneway); ok {
			a := __xar_v.A
			_ = a
			b := __xar_v.B
			_ = b
			ref := __xar_v.Ref
			_ = ref
			reply := __xar_v.ReplyTo
			_ = reply
			send(reply, makeChaosproxyack(ref, alSym("ok")))
			return proxyLoop(rng, cfg, liveNodes, deadNodes, alPut(parts, linkKey(a, b), true), pending, seq, st)
		}
		if __xar_v, ok := __xar_m.(ProxyHeal); ok {
			a := __xar_v.A
			_ = a
			b := __xar_v.B
			_ = b
			ref := __xar_v.Ref
			_ = ref
			reply := __xar_v.ReplyTo
			_ = reply
			send(reply, makeChaosproxyack(ref, alSym("ok")))
			return proxyLoop(
				rng,
				cfg,
				liveNodes,
				deadNodes,
				alDel(alDel(parts, linkKey(a, b)), linkKey(b, a)),
				pending,
				seq,
				st,
			)
		}
		if __xar_v, ok := __xar_m.(ProxyHealOneway); ok {
			a := __xar_v.A
			_ = a
			b := __xar_v.B
			_ = b
			ref := __xar_v.Ref
			_ = ref
			reply := __xar_v.ReplyTo
			_ = reply
			send(reply, makeChaosproxyack(ref, alSym("ok")))
			return proxyLoop(rng, cfg, liveNodes, deadNodes, alDel(parts, linkKey(a, b)), pending, seq, st)
		}
		if __xar_v, ok := __xar_m.(ProxyStats); ok {
			ref := __xar_v.Ref
			_ = ref
			reply := __xar_v.ReplyTo
			_ = reply
			send(reply, makeChaosproxystatsreply(ref, st))
			return proxyLoop(rng, cfg, liveNodes, deadNodes, parts, pending, seq, st)
		}
		if __xar_v, ok := __xar_m.(ProxyStop); ok {
			ref := __xar_v.Ref
			_ = ref
			reply := __xar_v.ReplyTo
			_ = reply
			send(reply, makeChaosproxyack(ref, alSym("stopped")))
			return alSym("stopped")
		}
		if __xar_v, ok := __xar_m.(ProxySend); ok {
			a := __xar_v.From
			_ = a
			b := __xar_v.To_2
			_ = b
			payload := __xar_v.Payload
			_ = payload
			if alTruthy(alMapGetOr(parts, linkKey(a, b), nil)) {
				return proxyLoop(
					rng,
					cfg,
					liveNodes,
					deadNodes,
					parts,
					pending,
					seq,
					makeChaosproxystats(
						chaosproxystatsDelivered(st),
						chaosproxystatsDropped(st),
						(chaosproxystatsPartitioned(st) + 1),
						chaosproxystatsDelayed(st),
						chaosproxystatsDroppedDead(st),
					),
				)
			} else {
				dr := chaosRngProb(rng, faultconfigDropPct(cfg))
				if alTruthy(alHead(dr)) {
					return proxyLoop(
						alTail(dr),
						cfg,
						liveNodes,
						deadNodes,
						parts,
						pending,
						seq,
						makeChaosproxystats(
							chaosproxystatsDelivered(st),
							(chaosproxystatsDropped(st) + 1),
							chaosproxystatsPartitioned(st),
							chaosproxystatsDelayed(st),
							chaosproxystatsDroppedDead(st),
						),
					)
				} else {
					delay := sampleDelay(alTail(dr), cfg)
					if (alHead(delay) <= 0) {
						return proxyLoop(
							alTail(delay),
							cfg,
							liveNodes,
							deadNodes,
							parts,
							pending,
							seq,
							deliver(liveNodes, deadNodes, parts, st, a, b, payload),
						)
					} else {
						return proxyLoop(
							alTail(delay),
							cfg,
							liveNodes,
							deadNodes,
							parts,
							pendingInsert(
								makeProxypending(satAddNonneg(wallMs(), alHead(delay)), seq, a, b, payload),
								pending,
								nil,
							),
							(seq + 1),
							makeChaosproxystats(
								chaosproxystatsDelivered(st),
								chaosproxystatsDropped(st),
								chaosproxystatsPartitioned(st),
								(chaosproxystatsDelayed(st) + 1),
								chaosproxystatsDroppedDead(st),
							),
						)
					}
				}
			}
		}
		panic("non-exhaustive")
	}
}

// Spawn a typed live green-actor proxy. Duplicate probability is simulator-only in this adapter.
// !caps: (!io !actors !try)
func chaosProxyStart(seed int64, cfg FaultConfig) ChaosProxyPid {
	return spawn(
		func() any {
			return proxyLoop(
				chaosRngNew(seed),
				cfg,
				map[any]any{},
				map[any]any{},
				map[any]any{},
				nil,
				0,
				makeChaosproxystats(0, 0, 0, 0, 0),
			)
		},
		nil,
	)
}

// Await a correlated control acknowledgement matching both the minted ref and expected status tag.
// local
// !caps: !actors
func awaitAck(ref int64, expected AlSym) bool {
	__xar_msg := alRecvTimeout(5000) // recv-match
	if __xar_msg == nil {
		return nil
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(ChaosProxyAck); ok {
			r := __xar_v.Ref
			_ = r
			status := __xar_v.Status
			_ = status
			if ((r == ref) && alEq(status, expected)) {
				return true
			}
		}
		panic("non-exhaustive")
	}
}

// Send a live proxy control command and await its correlated status acknowledgement.
// macro
func chaosProxyAckCall(proxy any, command any, status any, args ...any) any {
	return []any{
		alSym("let"),
		[]any{[]any{alSym("ref#"), []any{alSym("fresh-ref")}}},
		[]any{
			alSym("send"),
			proxy,
			alCons(command, append(args, []any{alSym("ref#"), []any{alSym("self")}})),
		},
		[]any{alSym("await-ack"), alSym("ref#"), status},
	}
}

// Register or replace a typed target; correlates the reply with a fresh monotonic ref.
// !caps: (!io !actors)
func chaosProxyRegister(proxy ChaosProxyPid, name string, target ChaosNodePid) bool {
	return chaosProxyAckCall(proxy, proxyregister, alSym("ok"), name, target)
}

// Submit an envelope; true reflects runtime send invocation, not proxy liveness or target receipt.
// !caps: !actors
func chaosProxySend(proxy ChaosProxyPid, a string, b string, payload string) bool {
	send(proxy, ProxySend{From: a, To_2: b, Payload: payload})
	return true
}

// Acknowledge installation of a bidirectional live partition using a correlated ref.
// !caps: (!io !actors)
func chaosProxyPartition(proxy ChaosProxyPid, a string, b string) bool {
	return chaosProxyAckCall(proxy, proxypartition, alSym("ok"), a, b)
}

// Acknowledge installation of a one-way live partition (a -> b only) using a correlated ref.
// !caps: (!io !actors)
func chaosProxyPartitionOneway(proxy ChaosProxyPid, a string, b string) bool {
	return chaosProxyAckCall(proxy, proxypartitiononeway, alSym("ok"), a, b)
}

// Acknowledge healing both directed live links using a correlated ref.
// !caps: (!io !actors)
func chaosProxyHeal(proxy ChaosProxyPid, a string, b string) bool {
	return chaosProxyAckCall(proxy, proxyheal, alSym("ok"), a, b)
}

// Acknowledge healing a single directed live link (a -> b only) using a correlated ref.
// !caps: (!io !actors)
func chaosProxyHealOneway(proxy ChaosProxyPid, a string, b string) bool {
	return chaosProxyAckCall(proxy, proxyhealoneway, alSym("ok"), a, b)
}

// Read current counters via correlated ref; negative counters signal a control timeout.
// !caps: (!io !actors)
func chaosProxyStats(proxy ChaosProxyPid) ChaosProxyStats {
	ref := freshRef()
	send(proxy, ProxyStats{Ref: ref, ReplyTo: self()})
	__xar_msg := alRecvTimeout(5000) // recv-match
	if __xar_msg == nil {
		return makeChaosproxystats(-1, -1, -1, -1, -1)
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(ChaosProxyStatsReply); ok {
			r := __xar_v.Ref
			_ = r
			st := __xar_v.Stats
			_ = st
			if (r == ref) {
				return st
			}
		}
		panic("non-exhaustive")
	}
}

// Stop drops outstanding delayed messages and acknowledges loop termination via correlated ref.
// !caps: (!io !actors)
func chaosProxyStop(proxy ChaosProxyPid) bool {
	return chaosProxyAckCall(proxy, proxystop, alSym("stopped"))
}

