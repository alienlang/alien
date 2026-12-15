// [Alien pure view (go) | 91 fns, 8 structs | 32 effectful]
// effects: spawn=1
package acr_swim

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
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alIsPair(x any) bool { _, ok := x.(AlPair); return ok }
func alList(xs ...any) []any { return xs }
func alGet(m any, k any) any { if mp, ok := m.(map[any]any); ok { return mp[k] }; panic("get: expected map[any]any") }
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
func alQuasiquote(x any) any { return x }
func alUnquote(x any) any { return x }
func alUnquoteSplice(x any) any { return x }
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

// module acr_swim

// export: swimconfig, swimmember, swimrumor, swimmsg, swimreply, swimpid, swimstate, swimstatus, swimphase, swimping, swimack, swimpingreq, swimindirectping, swimindirectack, swimgossip, swimjoinhello, make-swimconfig, make-swimrumor, swimmember-id, swimmember-node-pid, swimmember-status, swimmember-incarnation, swimmember-since-ns, swim-default-config, swim-start, swim-start-opts, swim-join, swim-members, swim-alive-members, swim-gossip-state, swim-get-state, swim-inject-suspect, swim-crash-node, swim-stop, swim-incarnation-max, swim-dead-cap, swim-relay-cap, swim-dead-retention-ns, swim-state-new, swim-state-handle, swim-state-tick, swim-state-members, swim-state-member, swim-state-incarnation, swim-state-probe-phase, swim-state-probe-target, swim-state-probe-seq, swim-state-relay-count, swim-state-next-tick-ns

// import acr_crdt as crdt

// Membership state of one node; a closed union so member dispatch is exhaustive and typo-proof.
type SwimStatus = AlSym /* 'alive | 'suspect | 'dead */

// Failure-detector probe phase: no probe in flight, awaiting a direct ACK, or awaiting an indirect ACK.
type SwimPhase = AlSym /* 'idle | 'direct | 'indirect */

// Positive protocol timing in milliseconds (a zero period or timeout would spin the detector).
type SwimMs = int64 /* refine ms: (> ms 0) */

// Non-negative peer count for indirect-probe helpers and gossip fanout.
type SwimFanout = int64 /* refine k: (>= k 0) */

// Admissible incarnation number in [0, 2^60 - 1] (see swim-incarnation-max).
type SwimInc = int64 /* refine n: (and (>= n 0) (<= n 1152921504606846975)) */

// Tunable SWIM failure-detector and gossip protocol timings (milliseconds and fanout counts).
type SwimConfig struct {
	PeriodMs SwimMs
	AckTimeoutMs SwimMs
	IndirectTimeoutMs SwimMs
	SuspectTimeoutMs SwimMs
	IndirectK SwimFanout
	GossipFanout SwimFanout
}

func makeSwimconfig(periodMs SwimMs, ackTimeoutMs SwimMs, indirectTimeoutMs SwimMs, suspectTimeoutMs SwimMs, indirectK SwimFanout, gossipFanout SwimFanout) SwimConfig {
	return SwimConfig{PeriodMs: periodMs, AckTimeoutMs: ackTimeoutMs, IndirectTimeoutMs: indirectTimeoutMs, SuspectTimeoutMs: suspectTimeoutMs, IndirectK: indirectK, GossipFanout: gossipFanout}
}

// Membership table record; since-ns is when it entered SUSPECT or DEAD (0 while ALIVE).
type SwimMember struct {
	Id string
	NodePid AlPid[SwimMsg]
	Status SwimStatus
	Incarnation SwimInc
	SinceNs int64
}

func makeSwimmember(id string, nodePid AlPid[SwimMsg], status SwimStatus, incarnation SwimInc, sinceNs int64) SwimMember {
	return SwimMember{Id: id, NodePid: nodePid, Status: status, Incarnation: incarnation, SinceNs: sinceNs}
}

// Compact membership rumor piggybacked on SWIM protocol messages.
type SwimRumor struct {
	Id string
	NodePid AlPid[SwimMsg]
	Status AlSym
	Incarnation int64
}

func makeSwimrumor(id string, nodePid AlPid[SwimMsg], status AlSym, incarnation int64) SwimRumor {
	return SwimRumor{Id: id, NodePid: nodePid, Status: status, Incarnation: incarnation}
}

// Active failure-detector probe tracking for the current probe phase.
type SwimProbe struct {
	Phase SwimPhase
	Seq int64
	TargetId string
	TargetPid *AlPid[SwimMsg]
	DeadlineNs int64
}

func makeSwimprobe(phase SwimPhase, seq int64, targetId string, targetPid *AlPid[SwimMsg], deadlineNs int64) SwimProbe {
	return SwimProbe{Phase: phase, Seq: seq, TargetId: targetId, TargetPid: targetPid, DeadlineNs: deadlineNs}
}

// Outstanding ping-req relay accepted by this node as an indirect-probe helper.
type SwimRelay struct {
	Seq int64
	TargetId string
	TargetPid AlPid[SwimMsg]
	Requester AlPid[SwimMsg]
	DeadlineNs int64
}

func makeSwimrelay(seq int64, targetId string, targetPid AlPid[SwimMsg], requester AlPid[SwimMsg], deadlineNs int64) SwimRelay {
	return SwimRelay{Seq: seq, TargetId: targetId, TargetPid: targetPid, Requester: requester, DeadlineNs: deadlineNs}
}

// Synchronous replies sent by a SWIM node actor back to API callers.
type SwimReply interface {
	isSwimReply()
}

type SwimOk struct {
	From AlPid[SwimMsg]
}

func (SwimOk) isSwimReply() {}

type SwimRejected struct {
	From AlPid[SwimMsg]
	Reason string
}

func (SwimRejected) isSwimReply() {}

type SwimMembersAns struct {
	From AlPid[SwimMsg]
	Members []SwimMember
}

func (SwimMembersAns) isSwimReply() {}

type SwimAliveAns struct {
	From AlPid[SwimMsg]
	Alive []string
}

func (SwimAliveAns) isSwimReply() {}

type SwimStateAns struct {
	From AlPid[SwimMsg]
	Val *crdt.Crdtval
}

func (SwimStateAns) isSwimReply() {}

type SwimStopped struct {
	From AlPid[SwimMsg]
}

func (SwimStopped) isSwimReply() {}

// Typed protocol and control messages handled by a SWIM node actor.
type SwimMsg interface {
	isSwimMsg()
}

type SwimPing struct {
	Seq int64
	FromId string
	FromPid AlPid[SwimMsg]
	Rumors []SwimRumor
	CrdtWire map[string]string
}

func (SwimPing) isSwimMsg() {}

type SwimAck struct {
	Seq int64
	FromId string
	FromPid AlPid[SwimMsg]
	Rumors []SwimRumor
	CrdtWire map[string]string
}

func (SwimAck) isSwimMsg() {}

type SwimPingReq struct {
	Seq int64
	TargetId string
	TargetPid AlPid[SwimMsg]
	Requester AlPid[SwimMsg]
	Rumors []SwimRumor
}

func (SwimPingReq) isSwimMsg() {}

type SwimIndirectPing struct {
	Seq int64
	FromPid AlPid[SwimMsg]
	Requester AlPid[SwimMsg]
}

func (SwimIndirectPing) isSwimMsg() {}

type SwimIndirectAck struct {
	Seq int64
	TargetId string
	TargetPid AlPid[SwimMsg]
	Requester AlPid[SwimMsg]
}

func (SwimIndirectAck) isSwimMsg() {}

type SwimGossip struct {
	Rumors []SwimRumor
	CrdtWire map[string]string
}

func (SwimGossip) isSwimMsg() {}

type SwimJoinReq struct {
	Seed AlPid[SwimMsg]
	ReplyTo AlPid[SwimReply]
}

func (SwimJoinReq) isSwimMsg() {}

type SwimJoinHello struct {
	FromId string
	FromPid AlPid[SwimMsg]
	Incarnation int64
	Rumors []SwimRumor
	CrdtWire map[string]string
}

func (SwimJoinHello) isSwimMsg() {}

type SwimMembersReq struct {
	ReplyTo AlPid[SwimReply]
}

func (SwimMembersReq) isSwimMsg() {}

type SwimAliveReq struct {
	ReplyTo AlPid[SwimReply]
}

func (SwimAliveReq) isSwimMsg() {}

type SwimUpdateCrdt struct {
	Key string
	Val crdt.Crdtval
	ReplyTo AlPid[SwimReply]
}

func (SwimUpdateCrdt) isSwimMsg() {}

type SwimGetCrdt struct {
	Key string
	ReplyTo AlPid[SwimReply]
}

func (SwimGetCrdt) isSwimMsg() {}

type SwimInjectSuspect struct {
	TargetId string
	Incarnation int64
	ReplyTo AlPid[SwimReply]
}

func (SwimInjectSuspect) isSwimMsg() {}

type SwimCrash struct {
	ReplyTo AlPid[SwimReply]
}

func (SwimCrash) isSwimMsg() {}

type SwimStop struct {
	ReplyTo AlPid[SwimReply]
}

func (SwimStop) isSwimMsg() {}

// Typed handle to a running SWIM node actor.
type SwimPid = AlPid[SwimMsg]

// Full immutable state threaded through the tail-recursive SWIM actor loop.
type SwimState struct {
	Id string
	Me SwimPid
	Cfg SwimConfig
	Incarnation int64
	Members map[string]SwimMember
	Crdts map[string]crdt.Crdtval
	Probe SwimProbe
	NextSeq int64
	NextProbeNs int64
	Rng int64
	Relays []SwimRelay
	NextTickNs int64
	ProbeCursor string
}

func makeSwimstate(id string, me SwimPid, cfg SwimConfig, incarnation int64, members map[string]SwimMember, crdts map[string]crdt.Crdtval, probe SwimProbe, nextSeq int64, nextProbeNs int64, rng int64, relays []SwimRelay, nextTickNs int64, probeCursor string) SwimState {
	return SwimState{Id: id, Me: me, Cfg: cfg, Incarnation: incarnation, Members: members, Crdts: crdts, Probe: probe, NextSeq: nextSeq, NextProbeNs: nextProbeNs, Rng: rng, Relays: relays, NextTickNs: nextTickNs, ProbeCursor: probeCursor}
}

// Largest admissible incarnation (2^60 - 1); rumors outside [0, max] are ignored, never wrapped.
func swimIncarnationMax() int64 {
	return 1152921504606846975
}

// Maximum DEAD tombstones retained in the membership table (oldest retired first).
func swimDeadCap() int64 {
	return 256
}

// Maximum outstanding ping-req relays a helper tracks; further requests are dropped.
func swimRelayCap() int64 {
	return 64
}

// DEAD records are retired once dead for 20x the configured suspicion timeout, clamped against 61-bit overflow.
func swimDeadRetentionNs(cfg SwimConfig) int64 {
	ms0 := swimconfigSuspectTimeoutMs(cfg)
	ms := func() any {
		if (ms0 <= 0) {
			return 0
		} else if (ms0 > 2882303761) {
			return 2882303761
		} else {
			return ms0
		}
	}()
	return alWrap((alWrap((20 * ms)) * 1000000))
}

// Return default SWIM protocol timings suitable for local and emulated clusters.
func swimDefaultConfig() SwimConfig {
	return makeSwimconfig(40, 60, 80, 300, 3, 3)
}

// Construct an idle SwimProbe sentinel.
// local
func idleProbe() SwimProbe {
	return makeSwimprobe(alSym("idle"), 0, "", nil, 0)
}

// Emit one SwimState construction, copying all fields not explicitly replaced by an update.
// macro
func swimCopyState(st any, updates ...any) any {
	fieldValue := func(self any, field any, xs any) any {
		if (xs == nil) {
			return alTail(field)
		} else if alEq(alHead(field), alHead(alHead(xs))) {
			return alHead(alTail(alHead(xs)))
		} else {
			return self(self, field, alTail(xs))
		}
	}
	fields := func(self any, xs any, acc any) any {
		if (xs == nil) {
			return reverse(acc)
		} else {
			return self(self, alTail(xs), alCons(fieldValue(fieldValue, alHead(xs), updates), acc))
		}
	}
	return alQuasiquote(alList(alSym("make-swimstate"), alUnquoteSplice(fields(
		fields,
		alQuasiquote(alList(alList(alSym("id"), alSym("swimstate-id"), alUnquote(st)), alList(alSym("me"), alSym("swimstate-me"), alUnquote(st)), alList(alSym("cfg"), alSym("swimstate-cfg"), alUnquote(st)), alList(alSym("incarnation"), alSym("swimstate-incarnation"), alUnquote(st)), alList(alSym("members"), alSym("swimstate-members"), alUnquote(st)), alList(alSym("crdts"), alSym("swimstate-crdts"), alUnquote(st)), alList(alSym("probe"), alSym("swimstate-probe"), alUnquote(st)), alList(alSym("next-seq"), alSym("swimstate-next-seq"), alUnquote(st)), alList(alSym("next-probe-ns"), alSym("swimstate-next-probe-ns"), alUnquote(st)), alList(alSym("rng"), alSym("swimstate-rng"), alUnquote(st)), alList(alSym("relays"), alSym("swimstate-relays"), alUnquote(st)), alList(alSym("next-tick-ns"), alSym("swimstate-next-tick-ns"), alUnquote(st)), alList(alSym("probe-cursor"), alSym("swimstate-probe-cursor"), alUnquote(st)))),
		nil,
	))))
}

// Replace the membership map without changing other state.
// local
func withMembers(st SwimState, m map[string]SwimMember) SwimState {
	return swimCopyState(st, members(m))
}

// Commit the new incarnation and membership map together during self-refutation.
// local
func withIncMembers(st SwimState, inc int64, m map[string]SwimMember) SwimState {
	return swimCopyState(st, incarnation(inc), members(m))
}

// Replace the local CRDT map after a gossip merge or update.
// local
func withCrdts(st SwimState, cm map[string]crdt.Crdtval) SwimState {
	return swimCopyState(st, crdts(cm))
}

// Replace the outstanding probe record.
// local
func withProbe(st SwimState, pr SwimProbe) SwimState {
	return swimCopyState(st, probe(pr))
}

// Advance the stored PRNG state.
// local
func withRng(st SwimState, rng int64) SwimState {
	return swimCopyState(st, rng(rng))
}

// Replace the outstanding ping-req relays.
// local
func withRelays(st SwimState, rs []SwimRelay) SwimState {
	return swimCopyState(st, relays(rs))
}

// Record the probe, next sequence and deadline, and PRNG state for a new round.
// local
func withProbeRound(st SwimState, pr SwimProbe, seq int64, nextP int64, rng int64) SwimState {
	return swimCopyState(st, probe(pr), nextSeq(seq), nextProbeNs(nextP), rng(rng))
}

// Advance the round-robin probe cursor to the last probed member.
// local
func withCursor(st SwimState, c string) SwimState {
	return swimCopyState(st, probeCursor(c))
}

// Set the monotonic deadline for the next tick.
// local
func withNextTick(st SwimState, tNs int64) SwimState {
	return swimCopyState(st, nextTickNs(tNs))
}

// Advance a deterministic 31-bit linear congruential PRNG state (callers use only its high bits,
// since the low bits of a power-of-two LCG have tiny periods).
// local
func nextRng(seed int64) int64 {
	return (alWrap((alWrap((seed * 1103515245)) + 12345)) & 2147483647)
}

// Compute an initial non-zero PRNG seed from node id bytes.
// local
func hashStrLoop(s string, i int64, n int64, acc int64) int64 {
	if (i >= n) {
		if (acc == 0) {
			return 1
		} else {
			return acc
		}
	} else {
		return hashStrLoop(s, alWrap((i + 1)), n, (alWrap((alWrap((acc * 33)) + alAt(s, i))) & 2147483647))
	}
}

// Narrow a wire rumor status into SwimStatus, or nil for an unknown status (such rumors are ignored).
// local
func rumorStatus(st AlSym) *SwimStatus {
	__xar_case_k := st
	switch __xar_case_k {
	case alSym("alive"):
		return alSym("alive")
	case alSym("suspect"):
		return alSym("suspect")
	case alSym("dead"):
		return alSym("dead")
	default:
		return nil
	}
}

// Precedence rank of a member status (alive < suspect < dead) for equal-incarnation merges.
// local
func statusRank(st SwimStatus) int64 {
	__xar_case_k := st
	switch __xar_case_k {
	case alSym("alive"):
		return 0
	case alSym("suspect"):
		return 1
	case alSym("dead"):
		return 2
	default:
		panic("non-exhaustive")
	}
}

// Convert non-negative milliseconds to nanoseconds, clamped against 61-bit fixnum overflow.
// local
func msToNs(ms int64) int64 {
	if (ms <= 0) {
		return 0
	} else if (ms > 57646075230) {
		return 57646075230000000
	} else {
		return alWrap((ms * 1000000))
	}
}

// Return the minimum of two fixnums.
// local
func fxMin(a int64, b int64) int64 {
	if (a < b) {
		return a
	} else {
		return b
	}
}

// Collect all SwimMember records from map m over keys ks.
// local
func collectMembersLoop(ks []string, m map[string]SwimMember, acc []SwimMember) []SwimMember {
	if (ks == nil) {
		return acc
	} else {
		return collectMembersLoop(alTail(ks), m, alCons(m[alHead(ks)], acc))
	}
}

// Collect ids of all members currently in 'alive status.
// local
func collectAliveIdsLoop(ks []string, m map[string]SwimMember, acc []string) []string {
	if (ks == nil) {
		return acc
	} else {
		mb := m[alHead(ks)]
		return collectAliveIdsLoop(
			alTail(ks),
			m,
			func() any { if alEq(swimmemberStatus(mb), alSym("alive")) { return alCons(swimmemberId(mb), acc) }; return acc }(),
		)
	}
}

// Build a rumor list snapshot from the current membership map.
// local
func buildRumorsLoop(ks []string, m map[string]SwimMember, acc []SwimRumor) []SwimRumor {
	if (ks == nil) {
		return acc
	} else {
		mb := m[alHead(ks)]
		return buildRumorsLoop(
			alTail(ks),
			m,
			alCons(makeSwimrumor(
				swimmemberId(mb),
				swimmemberNodePid(mb),
				swimmemberStatus(mb),
				swimmemberIncarnation(mb),
			), acc),
		)
	}
}

// Build full membership rumor snapshot for piggybacking.
// local
func stateRumors(st SwimState) []SwimRumor {
	m := swimstateMembers(st)
	return buildRumorsLoop(mapKeys(m), m, nil)
}

// Encode all local CRDT states into a wire map (key -> encoded string).
// local
func encodeCrdtsLoop(ks []string, cm map[string]crdt.Crdtval, acc map[string]string) map[string]string {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		return encodeCrdtsLoop(alTail(ks), cm, alPut(acc, k, crdt.crdtEncode(cm[k])))
	}
}

// Produce wire-encoded snapshot of all CRDT keys on this node.
// local
func stateCrdtWire(st SwimState) map[string]string {
	cm := swimstateCrdts(st)
	return encodeCrdtsLoop(mapKeys(cm), cm, map[any]any{})
}

// Merge incoming wire-encoded CRDT map into local CRDT map over keys ks (malformed values are dropped).
// local
func mergeCrdtWireLoop(ks []string, wire map[string]string, cm map[string]crdt.Crdtval) map[string]crdt.Crdtval {
	if (ks == nil) {
		return cm
	} else {
		k := alHead(ks)
		dec := crdt.crdtDecode(wire[k])
		if (dec == nil) {
			return mergeCrdtWireLoop(alTail(ks), wire, cm)
		} else {
			nv := func() any { if alHas(cm, k) { return crdt.crdtMerge(cm[k], dec) }; return dec }()
			return mergeCrdtWireLoop(alTail(ks), wire, alPut(cm, k, nv))
		}
	}
}

// Merge an incoming CRDT wire map into SwimState.
// local
func mergeCrdtWire(st SwimState, wire map[string]string) SwimState {
	ks := mapKeys(wire)
	if (ks == nil) {
		return st
	} else {
		return withCrdts(st, mergeCrdtWireLoop(ks, wire, swimstateCrdts(st)))
	}
}

// Collect peer SwimMembers matching non-dead (or only alive) status, excluding skip1 and skip2.
// local
func collectPeersLoop(ks []string, m map[string]SwimMember, skip1 string, skip2 string, onlyAlive bool, acc []SwimMember) []SwimMember {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		mb := m[k]
		st := swimmemberStatus(mb)
		ok := alAnd(
			(!(alEqual(k, skip1))),
			func() any {
				return alAnd(
					(!(alEqual(k, skip2))),
					func() any {
						return func() any { if alTruthy(onlyAlive) { return alEq(st, alSym("alive")) }; return (!(alEq(st, alSym("dead")))) }()
					},
				)
			},
		)
		return collectPeersLoop(
			alTail(ks),
			m,
			skip1,
			skip2,
			onlyAlive,
			func() any { if alTruthy(ok) { return alCons(mb, acc) }; return acc }(),
		)
	}
}

// Return the nth element of a non-empty SwimMember list (0-indexed).
// local
func nthMember(xs []SwimMember, idx int64) SwimMember {
	if ((idx <= 0) || (alTail(xs) == nil)) {
		return alHead(xs)
	} else {
		return nthMember(alTail(xs), alWrap((idx - 1)))
	}
}

// Remove the element at idx from a SwimMember list.
// local
func removeNthMember(xs []SwimMember, idx int64, acc []SwimMember) []SwimMember {
	if (xs == nil) {
		return acc
	} else if (idx == 0) {
		if (acc == nil) {
			return alTail(xs)
		} else {
			return removeNthMember(alTail(xs), -1, acc)
		}
	} else {
		return removeNthMember(alTail(xs), alWrap((idx - 1)), alCons(alHead(xs), acc))
	}
}

// Select up to k pseudo-random distinct members from pool, returning (cons picked next-rng).
// local
func pickKMembers(pool []SwimMember, k int64, rng int64, acc []SwimMember) struct{ Head []SwimMember; Tail int64 } {
	plen := alLen(pool)
	if ((k <= 0) || (plen == 0)) {
		return struct{ Head []SwimMember; Tail int64 }{Head: acc, Tail: rng}
	} else {
		r1 := nextRng(rng)
		idx := alMod(alWrap(alDiv(r1, 65536)), plen)
		chosen := nthMember(pool, idx)
		rest := removeNthMember(pool, idx, nil)
		return pickKMembers(rest, alWrap((k - 1)), r1, alCons(chosen, acc))
	}
}

// Send a SwimMsg to each member in xs.
// local
// !caps: !actors
func sendToMembers(xs []SwimMember, msg SwimMsg) bool {
	if (xs == nil) {
		return true
	} else {
		send(swimmemberNodePid(alHead(xs)), msg)
		return sendToMembers(alTail(xs), msg)
	}
}

// Gossip rumors and CRDT wire map to up to fanout random non-dead peers, returning updated rng.
// local
// !caps: !actors
func gossipToPeers(st SwimState, rumors []SwimRumor, wire map[string]string, fanout int64) int64 {
	peers := collectPeersLoop(
		mapKeys(swimstateMembers(st)),
		swimstateMembers(st),
		swimstateId(st),
		"",
		nil,
		nil,
	)
	picked := pickKMembers(peers, fanout, swimstateRng(st), nil)
	sendToMembers(alHead(picked), SwimGossip{Rumors: rumors, CrdtWire: wire})
	return alTail(picked)
}

// Refute a non-alive rumor about this node by bumping incarnation to rinc + 1 and gossiping ALIVE.
// local
// !caps: !actors
func refuteSelf(st SwimState, rinc int64) SwimState {
	myId := swimstateId(st)
	newInc := alWrap((rinc + 1))
	selfMb := makeSwimmember(myId, swimstateMe(st), alSym("alive"), newInc, 0)
	m2 := alPut(swimstateMembers(st), myId, selfMb)
	st2 := withIncMembers(st, newInc, m2)
	refuteRumor := makeSwimrumor(myId, swimstateMe(st), alSym("alive"), newInc)
	rng2 := gossipToPeers(st2, []any{refuteRumor}, stateCrdtWire(st2), alWrap((1 + alLen(mapKeys(m2)))))
	return withRng(st2, rng2)
}

// Merge one incoming SwimRumor into SwimState. Out-of-range incarnations and unknown statuses are
// ignored, DEAD rumors about unknown members are not resurrected, and every winning SUSPECT or DEAD
// record starts a fresh since-ns timer.
// local
// !caps: !actors
func applyRumor(st SwimState, r SwimRumor, now int64) SwimState {
	rst := rumorStatus(swimrumorStatus(r))
	rinc := swimrumorIncarnation(r)
	if ((rst == nil) || (rinc < 0) || (rinc > swimIncarnationMax())) {
		return st
	} else {
		return applyKnownRumor(st, r, rst, rinc, now)
	}
}

// Merge a rumor whose status and incarnation were already validated by apply-rumor.
// local
// !caps: !actors
func applyKnownRumor(st SwimState, r SwimRumor, rst SwimStatus, rinc SwimInc, now int64) SwimState {
	myId := swimstateId(st)
	rid := swimrumorId(r)
	rpid := swimrumorNodePid(r)
	if alEqual(rid, myId) {
		if ((!(alEq(rst, alSym("alive")))) &&
			(rinc >= swimstateIncarnation(st)) &&
			(rinc < swimIncarnationMax())) {
			return refuteSelf(st, rinc)
		} else {
			return st
		}
	} else {
		members := swimstateMembers(st)
		since := func() any { if alEq(rst, alSym("alive")) { return 0 }; return now }()
		if (!(alHas(members, rid))) {
			if alEq(rst, alSym("dead")) {
				return st
			} else {
				return withMembers(st, alPut(members, rid, makeSwimmember(rid, rpid, rst, rinc, since)))
			}
		} else {
			cur := alGet(members, rid)
			curInc := swimmemberIncarnation(cur)
			wins := ((rinc > curInc) || ((rinc == curInc) && (statusRank(rst) > statusRank(swimmemberStatus(cur)))))
			if alTruthy(wins) {
				return withMembers(st, alPut(members, rid, makeSwimmember(rid, rpid, rst, rinc, since)))
			} else {
				return st
			}
		}
	}
}

// Apply a list of SwimRumors sequentially into SwimState.
// local
// !caps: !actors
func applyRumors(st SwimState, rs []SwimRumor, now int64) SwimState {
	if (rs == nil) {
		return st
	} else {
		return applyRumors(applyRumor(st, alHead(rs), now), alTail(rs), now)
	}
}

// Mark target-id as 'suspect (if currently 'alive) and gossip the suspicion; other states are unchanged.
// local
// !caps: !actors
func markSuspect(st SwimState, targetId string, now int64) SwimState {
	members := swimstateMembers(st)
	if (!(alHas(members, targetId))) {
		return st
	} else {
		cur := alGet(members, targetId)
		if (!(alEq(swimmemberStatus(cur), alSym("alive")))) {
			return st
		} else {
			inc := swimmemberIncarnation(cur)
			tpid := swimmemberNodePid(cur)
			st2 := withMembers(
				st,
				alPut(members, targetId, makeSwimmember(targetId, tpid, alSym("suspect"), inc, now)),
			)
			rumor := makeSwimrumor(targetId, tpid, alSym("suspect"), inc)
			rng2 := gossipToPeers(st2, []any{rumor}, stateCrdtWire(st2), swimconfigGossipFanout(swimstateCfg(st2)))
			return withRng(st2, rng2)
		}
	}
}

// Promote any 'suspect members past suspect-timeout-ns to 'dead, collecting dead rumors.
// local
func promoteSuspectsLoop(ks []string, m map[string]SwimMember, myId string, now int64, susTmoNs int64, promoted []SwimRumor) struct{ Head map[string]SwimMember; Tail []SwimRumor } {
	if (ks == nil) {
		return struct{ Head map[string]SwimMember; Tail []SwimRumor }{Head: m, Tail: promoted}
	} else {
		k := alHead(ks)
		mb := m[k]
		if ((!(alEqual(k, myId))) &&
			alEq(swimmemberStatus(mb), alSym("suspect")) &&
			(alWrap((now - swimmemberSinceNs(mb))) >= susTmoNs)) {
			mb2 := makeSwimmember(k, swimmemberNodePid(mb), alSym("dead"), swimmemberIncarnation(mb), now)
			r := makeSwimrumor(k, swimmemberNodePid(mb), alSym("dead"), swimmemberIncarnation(mb))
			return promoteSuspectsLoop(alTail(ks), alPut(m, k, mb2), myId, now, susTmoNs, alCons(r, promoted))
		} else {
			return promoteSuspectsLoop(alTail(ks), m, myId, now, susTmoNs, promoted)
		}
	}
}

// Run suspicion-timeout promotion and disseminate any newly promoted DEAD rumors.
// local
// !caps: !actors
func checkSuspectTimeouts(st SwimState, now int64) SwimState {
	susNs := msToNs(swimconfigSuspectTimeoutMs(swimstateCfg(st)))
	m := swimstateMembers(st)
	res := promoteSuspectsLoop(mapKeys(m), m, swimstateId(st), now, susNs, nil)
	deadRs := alTail(res)
	if (deadRs == nil) {
		return st
	} else {
		st2 := withMembers(st, alHead(res))
		rng2 := gossipToPeers(st2, deadRs, stateCrdtWire(st2), swimconfigGossipFanout(swimstateCfg(st2)))
		return withRng(st2, rng2)
	}
}

// Remove DEAD records (other than self) that have been dead for at least retention-ns.
// local
func dropExpiredDead(ks []string, m map[string]SwimMember, myId string, now int64, retentionNs int64) map[string]SwimMember {
	if (ks == nil) {
		return m
	} else {
		k := alHead(ks)
		mb := m[k]
		return dropExpiredDead(
			alTail(ks),
			func() any {
				if ((!(alEqual(k, myId))) &&
					alEq(swimmemberStatus(mb), alSym("dead")) &&
					(alWrap((now - swimmemberSinceNs(mb))) >= retentionNs)) {
					return alDel(m, k)
				} else {
					return m
				}
			}(),
			myId,
			now,
			retentionNs,
		)
	}
}

// Find the DEAD record with the oldest since-ns over ks, returning (count . oldest-id).
// local
func oldestDeadLoop(ks []string, m map[string]SwimMember, cnt int64, bestId string, bestNs int64) struct{ Head int64; Tail string } {
	if (ks == nil) {
		return struct{ Head int64; Tail string }{Head: cnt, Tail: bestId}
	} else {
		mb := m[alHead(ks)]
		if alEq(swimmemberStatus(mb), alSym("dead")) {
			if ((cnt == 0) || (swimmemberSinceNs(mb) < bestNs)) {
				return oldestDeadLoop(alTail(ks), m, alWrap((cnt + 1)), alHead(ks), swimmemberSinceNs(mb))
			} else {
				return oldestDeadLoop(alTail(ks), m, alWrap((cnt + 1)), bestId, bestNs)
			}
		} else {
			return oldestDeadLoop(alTail(ks), m, cnt, bestId, bestNs)
		}
	}
}

// Retire the oldest DEAD records until at most swim-dead-cap tombstones remain.
// local
func capDead(m map[string]SwimMember) map[string]SwimMember {
	r := oldestDeadLoop(mapKeys(m), m, 0, "", 0)
	if (alHead(r) <= swimDeadCap()) {
		return m
	} else {
		return capDead(alDel(m, alTail(r)))
	}
}

// Retire expired DEAD records and enforce the tombstone cap so gossip snapshots stay bounded.
// local
func retireDead(st SwimState, now int64) SwimState {
	m := swimstateMembers(st)
	m2 := capDead(dropExpiredDead(mapKeys(m), m, swimstateId(st), now, swimDeadRetentionNs(swimstateCfg(st))))
	if (alLen(mapKeys(m2)) == alLen(mapKeys(m))) {
		return st
	} else {
		return withMembers(st, m2)
	}
}

// Keep only relays whose deadline has not passed.
// local
func liveRelays(rs []SwimRelay, now int64, acc []SwimRelay) []SwimRelay {
	if (rs == nil) {
		return acc
	} else if (now < swimrelayDeadlineNs(alHead(rs))) {
		return liveRelays(alTail(rs), now, alCons(alHead(rs), acc))
	} else {
		return liveRelays(alTail(rs), now, acc)
	}
}

// Drop expired ping-req relays.
// local
func expireRelays(st SwimState, now int64) SwimState {
	if (swimstateRelays(st) == nil) {
		return st
	} else {
		return withRelays(st, liveRelays(swimstateRelays(st), now, nil))
	}
}

// Saturating addition of a non-negative nanosecond delta onto monotonic timestamp a (clamped at 2^60 - 1).
// local
func nsAdd(a int64, b int64) int64 {
	mx := swimIncarnationMax()
	if (b <= 0) {
		return a
	} else if (a >= alWrap((mx - b))) {
		return mx
	} else {
		return alWrap((a + b))
	}
}

// Overflow-safe non-negative nanosecond difference deadline - now saturated at 2^60 - 1 (0 when deadline <= now).
// local
func nsRem(deadline int64, now int64) int64 {
	if (deadline <= now) {
		return 0
	} else if ((deadline >= 0) && (now < 0)) {
		mx := swimIncarnationMax()
		negNow := func() any { if (now == -1152921504606846976) { return swimIncarnationMax() }; return alWrap((0 - now)) }()
		if (deadline >= alWrap((mx - negNow))) {
			return mx
		} else {
			return alWrap((deadline + negNow))
		}
	} else {
		return alWrap((deadline - now))
	}
}

// Escalate an expired direct probe to ping-req via up to indirect-k alive helpers, or suspect the
// target at once when no helper (or no target pid) is available.
// local
// !caps: !actors
func escalateDirectProbe(st SwimState, pr SwimProbe, now int64) SwimState {
	tid := swimprobeTargetId(pr)
	tpid := swimprobeTargetPid(pr)
	cfg := swimstateCfg(st)
	helpers := collectPeersLoop(
		mapKeys(swimstateMembers(st)),
		swimstateMembers(st),
		swimstateId(st),
		tid,
		true,
		nil,
	)
	picked := pickKMembers(helpers, swimconfigIndirectK(cfg), swimstateRng(st), nil)
	chosen := alHead(picked)
	if ((chosen == nil) || (tpid == nil)) {
		return withProbe(markSuspect(st, tid, now), idleProbe())
	} else {
		sendToMembers(
			chosen,
			SwimPingReq{Seq: swimprobeSeq(pr), TargetId: tid, TargetPid: tpid, Requester: swimstateMe(st), Rumors: stateRumors(st)},
		)
		return withRng(
			withProbe(
				st,
				makeSwimprobe(
					alSym("indirect"),
					swimprobeSeq(pr),
					tid,
					tpid,
					nsAdd(now, msToNs(swimconfigIndirectTimeoutMs(cfg))),
				),
			),
			alTail(picked),
		)
	}
}

// Handle expired direct or indirect probe timers; an expired probe is always cleared, even when the
// target is already SUSPECT, DEAD, or retired, so failure detection can never stall.
// local
// !caps: !actors
func checkProbeTimeout(st SwimState, now int64) SwimState {
	pr := swimstateProbe(st)
	pending := (now < swimprobeDeadlineNs(pr))
	__xar_case_k := swimprobePhase(pr)
	switch __xar_case_k {
	case alSym("idle"):
		return st
	case alSym("direct"):
		if alTruthy(pending) {
			return st
		} else {
			return escalateDirectProbe(st, pr, now)
		}
	case alSym("indirect"):
		if alTruthy(pending) {
			return st
		} else {
			return withProbe(markSuspect(st, swimprobeTargetId(pr), now), idleProbe())
		}
	default:
		panic("non-exhaustive")
	}
}

// Compare two strings bytewise starting at index i; returns t iff a < b.
// local
func strLtAt(a string, b string, i int64, la int64, lb int64) bool {
	if ((i == la) && (i == lb)) {
		return nil
	} else if (i == la) {
		return true
	} else if (i == lb) {
		return nil
	} else if (alAt(a, i) < alAt(b, i)) {
		return true
	} else if (alAt(a, i) > alAt(b, i)) {
		return nil
	} else {
		return strLtAt(a, b, alWrap((i + 1)), la, lb)
	}
}

// Strict lexicographic bytewise less-than on strings.
// local
func strLt(a string, b string) bool {
	return strLtAt(a, b, 0, alLen(a), alLen(b))
}

// Round-robin probe order: the smallest peer id strictly after cursor, wrapping to the smallest id,
// so every non-dead peer is probed within one full rotation (no PRNG can starve a member).
// local
func rrPick(ms []SwimMember, cursor string, succ string, hasSucc bool, least string) string {
	if (ms == nil) {
		if alTruthy(hasSucc) {
			return succ
		} else {
			return least
		}
	} else {
		id := swimmemberId(alHead(ms))
		if (alTruthy(strLt(cursor, id)) && ((!alTruthy(hasSucc)) || alTruthy(strLt(id, succ)))) {
			return rrPick(
				alTail(ms),
				cursor,
				id,
				true,
				func() any { if alTruthy(strLt(id, least)) { return id }; return least }(),
			)
		} else {
			return rrPick(
				alTail(ms),
				cursor,
				succ,
				hasSucc,
				func() any { if alTruthy(strLt(id, least)) { return id }; return least }(),
			)
		}
	}
}

// Initiate a new periodic direct ping (round-robin over non-dead peers) and anti-entropy gossip round when due.
// local
// !caps: !actors
func maybeStartProbe(st SwimState, now int64) SwimState {
	pr := swimstateProbe(st)
	cfg := swimstateCfg(st)
	if ((!(alEq(swimprobePhase(pr), alSym("idle")))) || (now < swimstateNextProbeNs(st))) {
		return st
	} else {
		nextP := nsAdd(now, msToNs(swimconfigPeriodMs(cfg)))
		members := swimstateMembers(st)
		peers := collectPeersLoop(mapKeys(members), members, swimstateId(st), "", nil, nil)
		if (peers == nil) {
			return withProbeRound(st, pr, swimstateNextSeq(st), nextP, swimstateRng(st))
		} else {
			tid := rrPick(peers, swimstateProbeCursor(st), "", nil, swimmemberId(alHead(peers)))
			tpid := swimmemberNodePid(alGet(members, tid))
			seq := swimstateNextSeq(st)
			rumors := stateRumors(st)
			wire := stateCrdtWire(st)
			_ = send(
				tpid,
				SwimPing{Seq: seq, FromId: swimstateId(st), FromPid: swimstateMe(st), Rumors: rumors, CrdtWire: wire},
			)
			st1 := withProbeRound(
				withCursor(st, tid),
				makeSwimprobe(alSym("direct"), seq, tid, tpid, nsAdd(now, msToNs(swimconfigAckTimeoutMs(cfg)))),
				func() any { if (seq >= swimIncarnationMax()) { return 1 }; return alWrap((seq + 1)) }(),
				nextP,
				swimstateRng(st),
			)
			rng2 := gossipToPeers(st1, rumors, wire, swimconfigGossipFanout(cfg))
			return withRng(st1, rng2)
		}
	}
}

// Compute the delay in ms until the next SWIM timer event, clamped to [5, period-ms].
// local
func nextWaitMs(st SwimState, now int64) int64 {
	cfg := swimstateCfg(st)
	cap_2 := swimconfigPeriodMs(cfg)
	dProbe := nsRem(swimstateNextProbeNs(st), now)
	pr := swimstateProbe(st)
	dNs := func() any { if alEq(swimprobePhase(pr), alSym("idle")) { return dProbe }; return fxMin(dProbe, nsRem(swimprobeDeadlineNs(pr), now)) }()
	ms := alWrap(alDiv(dNs, 1000000))
	if (ms <= 5) {
		return 5
	} else if (ms > cap_2) {
		return cap_2
	} else {
		return ms
	}
}

// Run one protocol tick at monotonic time now: promote suspects, retire DEAD records, expire relays,
// check probe deadlines, start the next probe, and schedule the next tick deadline.
// !caps: !actors
func swimStateTick(st SwimState, now int64) SwimState {
	st1 := checkSuspectTimeouts(st, now)
	st2 := retireDead(st1, now)
	st3 := expireRelays(st2, now)
	st4 := checkProbeTimeout(st3, now)
	st5 := maybeStartProbe(st4, now)
	return withNextTick(st5, nsAdd(now, msToNs(nextWaitMs(st5, now))))
}

// Remaining wait in whole ms (rounded up, never negative) until monotonic deadline-ns.
// local
func waitUntilMs(deadlineNs int64, now int64) int64 {
	d := nsRem(deadlineNs, now)
	if (d <= 0) {
		return 0
	} else {
		q := alWrap(alDiv(d, 1000000))
		if (alMod(d, 1000000) == 0) {
			return q
		} else {
			return alWrap((q + 1))
		}
	}
}

// Handle a direct SwimPing: merge piggybacked state and reply with an ACK carrying our snapshot.
// local
// !caps: !actors
func onPing(st SwimState, seq int64, fromId string, fromPid SwimPid, rumors []SwimRumor, wire map[string]string, now int64) SwimState {
	st1 := applyRumors(st, rumors, now)
	st2 := applyRumor(st1, makeSwimrumor(fromId, fromPid, alSym("alive"), 0), now)
	st3 := mergeCrdtWire(st2, wire)
	send(
		fromPid,
		SwimAck{Seq: seq, FromId: swimstateId(st3), FromPid: swimstateMe(st3), Rumors: stateRumors(st3), CrdtWire: stateCrdtWire(st3)},
	)
	return st3
}

// Handle a SwimAck: the active probe is cleared only when seq, from-id and from-pid all match its target.
// local
// !caps: !actors
func onAck(st SwimState, seq int64, fromId string, fromPid SwimPid, rumors []SwimRumor, wire map[string]string, now int64) SwimState {
	st1 := applyRumors(st, rumors, now)
	st2 := applyRumor(st1, makeSwimrumor(fromId, fromPid, alSym("alive"), 0), now)
	st3 := mergeCrdtWire(st2, wire)
	pr := swimstateProbe(st3)
	if ((!(alEq(swimprobePhase(pr), alSym("idle")))) &&
		(swimprobeSeq(pr) == seq) &&
		alEqual(swimprobeTargetId(pr), fromId) &&
		alEqual(swimprobeTargetPid(pr), fromPid)) {
		return withProbe(st3, idleProbe())
	} else {
		return st3
	}
}

// Handle a SwimPingReq as a helper: record a bounded relay entry and ping the target on the requester's behalf.
// local
// !caps: !actors
func onPingReq(st SwimState, seq int64, targetId string, targetPid SwimPid, requester SwimPid, rumors []SwimRumor, now int64) SwimState {
	st1 := applyRumors(st, rumors, now)
	if (alLen(swimstateRelays(st1)) >= swimRelayCap()) {
		return st1
	} else {
		dl := nsAdd(now, msToNs(swimconfigIndirectTimeoutMs(swimstateCfg(st1))))
		send(targetPid, SwimIndirectPing{Seq: seq, FromPid: swimstateMe(st1), Requester: requester})
		return withRelays(
			st1,
			alCons(makeSwimrelay(seq, targetId, targetPid, requester, dl), swimstateRelays(st1)),
		)
	}
}

// Return t iff relay r matches an indirect ACK for (seq, target-id, target-pid, requester).
// local
func relayMatches(r SwimRelay, seq int64, targetId string, targetPid SwimPid, requester SwimPid) bool {
	return ((swimrelaySeq(r) == seq) &&
		alEqual(swimrelayTargetId(r), targetId) &&
		alEqual(swimrelayTargetPid(r), targetPid) &&
		alEqual(swimrelayRequester(r), requester))
}

// Reverse-append a relay list onto tail.
// local
func revAppendRelays(xs []SwimRelay, tail []SwimRelay) []SwimRelay {
	if (xs == nil) {
		return tail
	} else {
		return revAppendRelays(alTail(xs), alCons(alHead(xs), tail))
	}
}

// Remove the first relay matching an indirect ACK, returning (found . remaining-relays).
// local
func takeRelay(rs []SwimRelay, seq int64, targetId string, targetPid SwimPid, requester SwimPid, acc []SwimRelay) struct{ Head bool; Tail []SwimRelay } {
	if (rs == nil) {
		return struct{ Head bool; Tail []SwimRelay }{Head: nil, Tail: acc}
	} else if alTruthy(relayMatches(alHead(rs), seq, targetId, targetPid, requester)) {
		return struct{ Head bool; Tail []SwimRelay }{Head: true, Tail: revAppendRelays(acc, alTail(rs))}
	} else {
		return takeRelay(alTail(rs), seq, targetId, targetPid, requester, alCons(alHead(rs), acc))
	}
}

// Handle a SwimIndirectAck: forward an ACK to the requester only for an outstanding accepted relay.
// local
// !caps: !actors
func onIndirectAck(st SwimState, seq int64, targetId string, targetPid SwimPid, requester SwimPid) SwimState {
	r := takeRelay(swimstateRelays(st), seq, targetId, targetPid, requester, nil)
	if (!alTruthy(alHead(r))) {
		return st
	} else {
		st1 := withRelays(st, alTail(r))
		send(
			requester,
			SwimAck{Seq: seq, FromId: targetId, FromPid: targetPid, Rumors: stateRumors(st1), CrdtWire: stateCrdtWire(st1)},
		)
		return st1
	}
}

// Handle a SwimJoinHello: admit the joiner, merge its state, and reply/gossip the full snapshot.
// local
// !caps: !actors
func onJoinHello(st SwimState, fromId string, fromPid SwimPid, inc int64, rumors []SwimRumor, wire map[string]string, now int64) SwimState {
	st1 := applyRumors(st, rumors, now)
	st2 := applyRumor(st1, makeSwimrumor(fromId, fromPid, alSym("alive"), inc), now)
	st3 := mergeCrdtWire(st2, wire)
	allRumors := stateRumors(st3)
	allWire := stateCrdtWire(st3)
	send(fromPid, SwimGossip{Rumors: allRumors, CrdtWire: allWire})
	return withRng(st3, gossipToPeers(st3, allRumors, allWire, swimconfigGossipFanout(swimstateCfg(st3))))
}

// Apply one peer protocol message to st at monotonic time now (control messages are ignored).
// !caps: !actors
func swimStateHandle(st SwimState, msg SwimMsg, now int64) SwimState {
	__xar_m := msg
	if __xar_v, ok := __xar_m.(SwimPing); ok {
		seq := __xar_v.Seq
		_ = seq
		fromId := __xar_v.FromId
		_ = fromId
		fromPid := __xar_v.FromPid
		_ = fromPid
		rumors := __xar_v.Rumors
		_ = rumors
		wire := __xar_v.CrdtWire
		_ = wire
		return onPing(st, seq, fromId, fromPid, rumors, wire, now)
	}
	if __xar_v, ok := __xar_m.(SwimAck); ok {
		seq := __xar_v.Seq
		_ = seq
		fromId := __xar_v.FromId
		_ = fromId
		fromPid := __xar_v.FromPid
		_ = fromPid
		rumors := __xar_v.Rumors
		_ = rumors
		wire := __xar_v.CrdtWire
		_ = wire
		return onAck(st, seq, fromId, fromPid, rumors, wire, now)
	}
	if __xar_v, ok := __xar_m.(SwimPingReq); ok {
		seq := __xar_v.Seq
		_ = seq
		targetId := __xar_v.TargetId
		_ = targetId
		targetPid := __xar_v.TargetPid
		_ = targetPid
		requester := __xar_v.Requester
		_ = requester
		rumors := __xar_v.Rumors
		_ = rumors
		return onPingReq(st, seq, targetId, targetPid, requester, rumors, now)
	}
	if __xar_v, ok := __xar_m.(SwimIndirectPing); ok {
		seq := __xar_v.Seq
		_ = seq
		fromPid := __xar_v.FromPid
		_ = fromPid
		requester := __xar_v.Requester
		_ = requester
		send(
			fromPid,
			SwimIndirectAck{Seq: seq, TargetId: swimstateId(st), TargetPid: swimstateMe(st), Requester: requester},
		)
		return st
	}
	if __xar_v, ok := __xar_m.(SwimIndirectAck); ok {
		seq := __xar_v.Seq
		_ = seq
		targetId := __xar_v.TargetId
		_ = targetId
		targetPid := __xar_v.TargetPid
		_ = targetPid
		requester := __xar_v.Requester
		_ = requester
		return onIndirectAck(st, seq, targetId, targetPid, requester)
	}
	if __xar_v, ok := __xar_m.(SwimGossip); ok {
		rumors := __xar_v.Rumors
		_ = rumors
		wire := __xar_v.CrdtWire
		_ = wire
		return mergeCrdtWire(applyRumors(st, rumors, now), wire)
	}
	if __xar_v, ok := __xar_m.(SwimJoinHello); ok {
		fromId := __xar_v.FromId
		_ = fromId
		fromPid := __xar_v.FromPid
		_ = fromPid
		inc := __xar_v.Incarnation
		_ = inc
		rumors := __xar_v.Rumors
		_ = rumors
		wire := __xar_v.CrdtWire
		_ = wire
		return onJoinHello(st, fromId, fromPid, inc, rumors, wire, now)
	}
	return st
}

// Create a fresh single-member SwimState for node id with handle me at monotonic time now.
func swimStateNew(id string, me SwimPid, cfg SwimConfig, now int64) SwimState {
	p := nsAdd(now, msToNs(swimconfigPeriodMs(cfg)))
	return makeSwimstate(
		id,
		me,
		cfg,
		0,
		alPut(map[any]any{}, id, makeSwimmember(id, me, alSym("alive"), 0, 0)),
		map[any]any{},
		idleProbe(),
		1,
		p,
		hashStrLoop(id, 0, alLen(id), 5381),
		nil,
		p,
		"",
	)
}

// Snapshot of every membership record (ALIVE, SUSPECT, DEAD) held in st.
func swimStateMembers(st SwimState) []SwimMember {
	m := swimstateMembers(st)
	return collectMembersLoop(mapKeys(m), m, nil)
}

// Membership record for id in st, or nil when unknown or retired.
func swimStateMember(st SwimState, id string) *SwimMember {
	m := swimstateMembers(st)
	if alHas(m, id) {
		return alNarrow[*SwimMember](alGet(m, id))
	} else {
		panic("non-exhaustive")
	}
}

// Current self incarnation of st.
func swimStateIncarnation(st SwimState) int64 {
	return swimstateIncarnation(st)
}

// Phase of the active probe in st ('idle, 'direct, or 'indirect).
func swimStateProbePhase(st SwimState) SwimPhase {
	return swimprobePhase(swimstateProbe(st))
}

// Target id of the active probe in st ("" when idle).
func swimStateProbeTarget(st SwimState) string {
	return swimprobeTargetId(swimstateProbe(st))
}

// Sequence number of the active probe in st (0 when idle).
func swimStateProbeSeq(st SwimState) int64 {
	return swimprobeSeq(swimstateProbe(st))
}

// Number of outstanding ping-req relays tracked by st.
func swimStateRelayCount(st SwimState) int64 {
	return alLen(swimstateRelays(st))
}

// Monotonic deadline (ns) at which st's next protocol tick is due.
func swimStateNextTickNs(st SwimState) int64 {
	return swimstateNextTickNs(st)
}

// Main SWIM actor event loop: overdue timers run before every receive (so traffic cannot starve them),
// the receive waits only until the next tick deadline, and every branch tail-calls swim-loop.
// local
// !caps: (!io !actors)
func swimLoop(st SwimState) AlSym {
	now := sysTimeNs()
	st0 := func() any { if (now >= swimstateNextTickNs(st)) { return swimStateTick(st, now) }; return st }()
	waitMs := waitUntilMs(swimstateNextTickNs(st0), now)
	__xar_msg := alRecvTimeout(waitMs) // recv-match
	if __xar_msg == nil {
		return swimLoop(st0)
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(SwimPing); ok {
			seq := __xar_v.Seq
			_ = seq
			fromId := __xar_v.FromId
			_ = fromId
			fromPid := __xar_v.FromPid
			_ = fromPid
			rumors := __xar_v.Rumors
			_ = rumors
			wire := __xar_v.CrdtWire
			_ = wire
			return swimLoop(onPing(st0, seq, fromId, fromPid, rumors, wire, sysTimeNs()))
		}
		if __xar_v, ok := __xar_m.(SwimAck); ok {
			seq := __xar_v.Seq
			_ = seq
			fromId := __xar_v.FromId
			_ = fromId
			fromPid := __xar_v.FromPid
			_ = fromPid
			rumors := __xar_v.Rumors
			_ = rumors
			wire := __xar_v.CrdtWire
			_ = wire
			return swimLoop(onAck(st0, seq, fromId, fromPid, rumors, wire, sysTimeNs()))
		}
		if __xar_v, ok := __xar_m.(SwimPingReq); ok {
			seq := __xar_v.Seq
			_ = seq
			targetId := __xar_v.TargetId
			_ = targetId
			targetPid := __xar_v.TargetPid
			_ = targetPid
			requester := __xar_v.Requester
			_ = requester
			rumors := __xar_v.Rumors
			_ = rumors
			return swimLoop(onPingReq(st0, seq, targetId, targetPid, requester, rumors, sysTimeNs()))
		}
		if __xar_v, ok := __xar_m.(SwimIndirectPing); ok {
			seq := __xar_v.Seq
			_ = seq
			fromPid := __xar_v.FromPid
			_ = fromPid
			requester := __xar_v.Requester
			_ = requester
			send(
				fromPid,
				SwimIndirectAck{Seq: seq, TargetId: swimstateId(st0), TargetPid: swimstateMe(st0), Requester: requester},
			)
			return swimLoop(st0)
		}
		if __xar_v, ok := __xar_m.(SwimIndirectAck); ok {
			seq := __xar_v.Seq
			_ = seq
			targetId := __xar_v.TargetId
			_ = targetId
			targetPid := __xar_v.TargetPid
			_ = targetPid
			requester := __xar_v.Requester
			_ = requester
			return swimLoop(onIndirectAck(st0, seq, targetId, targetPid, requester))
		}
		if __xar_v, ok := __xar_m.(SwimGossip); ok {
			rumors := __xar_v.Rumors
			_ = rumors
			wire := __xar_v.CrdtWire
			_ = wire
			return swimLoop(mergeCrdtWire(applyRumors(st0, rumors, sysTimeNs()), wire))
		}
		if __xar_v, ok := __xar_m.(SwimJoinReq); ok {
			seed := __xar_v.Seed
			_ = seed
			replyTo := __xar_v.ReplyTo
			_ = replyTo
			send(
				seed,
				SwimJoinHello{FromId: swimstateId(st0), FromPid: swimstateMe(st0), Incarnation: swimstateIncarnation(st0), Rumors: stateRumors(st0), CrdtWire: stateCrdtWire(st0)},
			)
			send(replyTo, SwimOk{From: swimstateMe(st0)})
			return swimLoop(st0)
		}
		if __xar_v, ok := __xar_m.(SwimJoinHello); ok {
			fromId := __xar_v.FromId
			_ = fromId
			fromPid := __xar_v.FromPid
			_ = fromPid
			inc := __xar_v.Incarnation
			_ = inc
			rumors := __xar_v.Rumors
			_ = rumors
			wire := __xar_v.CrdtWire
			_ = wire
			return swimLoop(onJoinHello(st0, fromId, fromPid, inc, rumors, wire, sysTimeNs()))
		}
		if __xar_v, ok := __xar_m.(SwimMembersReq); ok {
			replyTo := __xar_v.ReplyTo
			_ = replyTo
			send(replyTo, SwimMembersAns{From: swimstateMe(st0), Members: swimStateMembers(st0)})
			return swimLoop(st0)
		}
		if __xar_v, ok := __xar_m.(SwimAliveReq); ok {
			replyTo := __xar_v.ReplyTo
			_ = replyTo
			m := swimstateMembers(st0)
			send(
				replyTo,
				SwimAliveAns{From: swimstateMe(st0), Alive: collectAliveIdsLoop(mapKeys(m), m, nil)},
			)
			return swimLoop(st0)
		}
		if __xar_v, ok := __xar_m.(SwimUpdateCrdt); ok {
			key := __xar_v.Key
			_ = key
			val := __xar_v.Val
			_ = val
			replyTo := __xar_v.ReplyTo
			_ = replyTo
			cm := swimstateCrdts(st0)
			if (alHas(cm, key) && (!(alTruthy(crdt.crdtSameVariant(alGet(cm, key), val))))) {
				send(replyTo, SwimRejected{From: swimstateMe(st0), Reason: "incompatible CRDT variant for key"})
				return swimLoop(st0)
			} else {
				nv := func() any { if alHas(cm, key) { return crdt.crdtMerge(alGet(cm, key), val) }; return val }()
				st1 := withCrdts(st0, alPut(cm, key, nv))
				rng2 := gossipToPeers(
					st1,
					stateRumors(st1),
					stateCrdtWire(st1),
					swimconfigGossipFanout(swimstateCfg(st1)),
				)
				send(replyTo, SwimOk{From: swimstateMe(st1)})
				return swimLoop(withRng(st1, rng2))
			}
		}
		if __xar_v, ok := __xar_m.(SwimGetCrdt); ok {
			key := __xar_v.Key
			_ = key
			replyTo := __xar_v.ReplyTo
			_ = replyTo
			cm := swimstateCrdts(st0)
			v := func() any { if alHas(cm, key) { return alGet(cm, key) }; return nil }()
			send(replyTo, SwimStateAns{From: swimstateMe(st0), Val: v})
			return swimLoop(st0)
		}
		if __xar_v, ok := __xar_m.(SwimInjectSuspect); ok {
			targetId := __xar_v.TargetId
			_ = targetId
			inc := __xar_v.Incarnation
			_ = inc
			replyTo := __xar_v.ReplyTo
			_ = replyTo
			m := swimstateMembers(st0)
			if alHas(m, targetId) {
				tpid := swimmemberNodePid(alGet(m, targetId))
				rumor := makeSwimrumor(targetId, tpid, alSym("suspect"), inc)
				st1 := applyRumor(st0, rumor, sysTimeNs())
				allPeers := collectPeersLoop(
					mapKeys(swimstateMembers(st1)),
					swimstateMembers(st1),
					swimstateId(st1),
					"",
					nil,
					nil,
				)
				sendToMembers(allPeers, SwimGossip{Rumors: []any{rumor}, CrdtWire: map[any]any{}})
				send(replyTo, SwimOk{From: swimstateMe(st1)})
				return swimLoop(st1)
			} else {
				send(replyTo, SwimOk{From: swimstateMe(st0)})
				return swimLoop(st0)
			}
		}
		if __xar_v, ok := __xar_m.(SwimCrash); ok {
			replyTo := __xar_v.ReplyTo
			_ = replyTo
			send(replyTo, SwimOk{From: swimstateMe(st0)})
			return alSym("crashed")
		}
		if __xar_v, ok := __xar_m.(SwimStop); ok {
			replyTo := __xar_v.ReplyTo
			_ = replyTo
			send(replyTo, SwimStopped{From: swimstateMe(st0)})
			return alSym("stopped")
		}
		panic("non-exhaustive")
	}
}

// Non-inlinable hook stub rewritten by acr-pass to (call.rt (sym rt_acr_pid_alive) p).
// local
// !caps: !actors
func __acr_rt_pid_alive[M any](p AlPid[M]) bool {
	_s := self()
	if alEq(p, _s) {
		return true
	} else {
		return pidp(p)
	}
}

// Wait up to rem-ms for any SwimReply from node, probing node liveness on short slices (zero leaked monitors).
// local
// !caps: !actors
func swimAwaitReply(node SwimPid, slice int64, rem int64) *SwimReply {
	w := func() any { if (rem < slice) { return rem }; return slice }()
	got := func() any {
		__xar_msg := alRecvTimeout(w) // recv-match
		if __xar_msg == nil {
			return nil
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if __xar_v, ok := __xar_m.(SwimOk); ok {
				from := __xar_v.From
				_ = from
				if alEqual(from, node) {
					return SwimOk{From: from}
				}
			}
			if __xar_v, ok := __xar_m.(SwimRejected); ok {
				from := __xar_v.From
				_ = from
				why := __xar_v.Reason
				_ = why
				if alEqual(from, node) {
					return SwimRejected{From: from, Reason: why}
				}
			}
			if __xar_v, ok := __xar_m.(SwimMembersAns); ok {
				from := __xar_v.From
				_ = from
				ms := __xar_v.Members
				_ = ms
				if alEqual(from, node) {
					return SwimMembersAns{From: from, Members: ms}
				}
			}
			if __xar_v, ok := __xar_m.(SwimAliveAns); ok {
				from := __xar_v.From
				_ = from
				ids := __xar_v.Alive
				_ = ids
				if alEqual(from, node) {
					return SwimAliveAns{From: from, Alive: ids}
				}
			}
			if __xar_v, ok := __xar_m.(SwimStateAns); ok {
				from := __xar_v.From
				_ = from
				v := __xar_v.Val
				_ = v
				if alEqual(from, node) {
					return SwimStateAns{From: from, Val: v}
				}
			}
			if __xar_v, ok := __xar_m.(SwimStopped); ok {
				from := __xar_v.From
				_ = from
				if alEqual(from, node) {
					return SwimStopped{From: from}
				}
			}
			return nil
		}
	}()
	if (!(got == nil)) {
		return got
	} else if (alWrap((rem - w)) <= 0) {
		return nil
	} else if alTruthy(__acr_rt_pid_alive(node)) {
		return swimAwaitReply(
			node,
			func() any { if (slice < 250) { return alWrap((slice * 2)) }; return 500 }(),
			alWrap((rem - w)),
		)
	} else {
		__xar_msg := alRecvTimeout(0) // recv-match
		if __xar_msg == nil {
			return nil
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if __xar_v, ok := __xar_m.(SwimOk); ok {
				from := __xar_v.From
				_ = from
				if alEqual(from, node) {
					return SwimOk{From: from}
				}
			}
			if __xar_v, ok := __xar_m.(SwimRejected); ok {
				from := __xar_v.From
				_ = from
				why := __xar_v.Reason
				_ = why
				if alEqual(from, node) {
					return SwimRejected{From: from, Reason: why}
				}
			}
			if __xar_v, ok := __xar_m.(SwimMembersAns); ok {
				from := __xar_v.From
				_ = from
				ms := __xar_v.Members
				_ = ms
				if alEqual(from, node) {
					return SwimMembersAns{From: from, Members: ms}
				}
			}
			if __xar_v, ok := __xar_m.(SwimAliveAns); ok {
				from := __xar_v.From
				_ = from
				ids := __xar_v.Alive
				_ = ids
				if alEqual(from, node) {
					return SwimAliveAns{From: from, Alive: ids}
				}
			}
			if __xar_v, ok := __xar_m.(SwimStateAns); ok {
				from := __xar_v.From
				_ = from
				v := __xar_v.Val
				_ = v
				if alEqual(from, node) {
					return SwimStateAns{From: from, Val: v}
				}
			}
			if __xar_v, ok := __xar_m.(SwimStopped); ok {
				from := __xar_v.From
				_ = from
				if alEqual(from, node) {
					return SwimStopped{From: from}
				}
			}
			panic("non-exhaustive")
		}
	}
}

// Send one RPC to node if alive and await its SwimReply (fast-failing immediately on a dead node).
// local
// !caps: !actors
func swimRpc(node SwimPid, msg SwimMsg) *SwimReply {
	if (!alTruthy(__acr_rt_pid_alive(node))) {
		return nil
	} else {
		send(node, msg)
		return swimAwaitReply(node, 25, 5000)
	}
}

// Start a new SWIM node actor with custom SwimConfig timings.
// !caps: (!io !actors)
func swimStartOpts(id string, cfg SwimConfig) SwimPid {
	return spawn(
		func() any {
			return swimLoop(swimStateNew(id, self(), cfg, sysTimeNs()))
		},
		nil,
	)
}

// Start a new SWIM node actor using default protocol timings.
// !caps: (!io !actors)
func swimStart(id string) SwimPid {
	return swimStartOpts(id, swimDefaultConfig())
}

// Ask node to send its hello to seed, returning t once node has sent it (not a seed acknowledgement).
// !caps: !actors
func swimJoin(node SwimPid, seed SwimPid) bool {
	rep := swimRpc(node, SwimJoinReq{Seed: seed, ReplyTo: self()})
	if (rep == nil) {
		return nil
	} else {
		__xar_m := rep
		if _, ok := __xar_m.(SwimOk); ok {
			return true
		}
		return nil
	}
}

// Query all known membership records (ALIVE, SUSPECT, DEAD) on node.
// !caps: !actors
func swimMembers(node SwimPid) []SwimMember {
	rep := swimRpc(node, SwimMembersReq{ReplyTo: self()})
	if (rep == nil) {
		return nil
	} else {
		__xar_m := rep
		if __xar_v, ok := __xar_m.(SwimMembersAns); ok {
			ms := __xar_v.Members
			_ = ms
			return ms
		}
		return nil
	}
}

// Query the ids of all members currently considered ALIVE by node.
// !caps: !actors
func swimAliveMembers(node SwimPid) []string {
	rep := swimRpc(node, SwimAliveReq{ReplyTo: self()})
	if (rep == nil) {
		return nil
	} else {
		__xar_m := rep
		if __xar_v, ok := __xar_m.(SwimAliveAns); ok {
			ids := __xar_v.Alive
			_ = ids
			return ids
		}
		return nil
	}
}

// Merge a local CRDT update under key on node and disseminate it; nil when the key already holds a
// different CRDT variant (the update is rejected) or the node does not answer.
// !caps: !actors
func swimGossipState(node SwimPid, key string, val crdt.Crdtval) bool {
	rep := swimRpc(node, SwimUpdateCrdt{Key: key, Val: val, ReplyTo: self()})
	if (rep == nil) {
		return nil
	} else {
		__xar_m := rep
		if _, ok := __xar_m.(SwimOk); ok {
			return true
		}
		return nil
	}
}

// Retrieve the current merged CRDT value for key on node, or nil if absent.
// !caps: !actors
func swimGetState(node SwimPid, key string) *crdt.Crdtval {
	rep := swimRpc(node, SwimGetCrdt{Key: key, ReplyTo: self()})
	if (rep == nil) {
		return nil
	} else {
		__xar_m := rep
		if __xar_v, ok := __xar_m.(SwimStateAns); ok {
			v := __xar_v.Val
			_ = v
			return v
		}
		return nil
	}
}

// Inject a false SUSPECT rumor for target-id at incarnation via observer node to test refutation.
// !caps: !actors
func swimInjectSuspect(node SwimPid, targetId string, incarnation int64) bool {
	rep := swimRpc(node, SwimInjectSuspect{TargetId: targetId, Incarnation: incarnation, ReplyTo: self()})
	if (rep == nil) {
		return nil
	} else {
		__xar_m := rep
		if _, ok := __xar_m.(SwimOk); ok {
			return true
		}
		return nil
	}
}

// Simulate an abrupt crash of node (exits immediately without leave notice) and await its DOWN notice.
// !caps: !actors
func swimCrashNode(node SwimPid) bool {
	if (!alTruthy(__acr_rt_pid_alive(node))) {
		return nil
	} else {
		me := self()
		monitor(node)
		send(node, SwimCrash{ReplyTo: me})
		__xar_msg := alRecvTimeout(5000) // recv-match
		if __xar_msg == nil {
			return nil
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if __xar_v, ok := __xar_m.(SwimOk); ok {
				from := __xar_v.From
				_ = from
				if alEqual(from, node) {
					{
						__xar_msg_2 := alRecvTimeout(2000) // recv-match
						if __xar_msg_2 == nil {
							_ = nil
						} else {
							__xar_m_2 := alAt(__xar_msg_2, 1)
							if ((alIsPair(__xar_m_2) &&
									(alHead(__xar_m_2) == alSym("down")) &&
									(alIsPair(alTail(__xar_m_2)) &&
										(alIsPair(alTail(alTail(__xar_m_2))) && (alTail(alTail(alTail(__xar_m_2))) == nil)))) &&
								func() bool { p := alHead(alTail(__xar_m_2)); _ = p; return alEqual(p, node) }()) {
								p := alHead(alTail(__xar_m_2))
								_ = p
								_ = true
							}
						}
					}
					return true
				}
			}
			if (alIsPair(__xar_m) &&
				(alHead(__xar_m) == alSym("down")) &&
				(alIsPair(alTail(__xar_m)) &&
					(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
				p := alHead(alTail(__xar_m))
				_ = p
				if alEqual(p, node) {
					return nil
				}
			}
			panic("non-exhaustive")
		}
	}
}

// Gracefully shut down a SWIM node actor, waiting for confirmation and its DOWN notice (zero stale mail).
// !caps: !actors
func swimStop(node SwimPid) bool {
	if (!alTruthy(__acr_rt_pid_alive(node))) {
		return nil
	} else {
		me := self()
		monitor(node)
		send(node, SwimStop{ReplyTo: me})
		__xar_msg := alRecvTimeout(5000) // recv-match
		if __xar_msg == nil {
			return nil
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if __xar_v, ok := __xar_m.(SwimStopped); ok {
				from := __xar_v.From
				_ = from
				if alEqual(from, node) {
					{
						__xar_msg_2 := alRecvTimeout(2000) // recv-match
						if __xar_msg_2 == nil {
							_ = nil
						} else {
							__xar_m_2 := alAt(__xar_msg_2, 1)
							if ((alIsPair(__xar_m_2) &&
									(alHead(__xar_m_2) == alSym("down")) &&
									(alIsPair(alTail(__xar_m_2)) &&
										(alIsPair(alTail(alTail(__xar_m_2))) && (alTail(alTail(alTail(__xar_m_2))) == nil)))) &&
								func() bool { p := alHead(alTail(__xar_m_2)); _ = p; return alEqual(p, node) }()) {
								p := alHead(alTail(__xar_m_2))
								_ = p
								_ = true
							}
						}
					}
					return true
				}
			}
			if (alIsPair(__xar_m) &&
				(alHead(__xar_m) == alSym("down")) &&
				(alIsPair(alTail(__xar_m)) &&
					(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
				p := alHead(alTail(__xar_m))
				_ = p
				if alEqual(p, node) {
					return nil
				}
			}
			panic("non-exhaustive")
		}
	}
}

