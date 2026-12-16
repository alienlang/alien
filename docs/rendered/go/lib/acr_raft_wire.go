// [Alien pure view (go) | 36 fns, 1 structs | 0 effectful]
package acr_raft_wire

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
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
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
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

// module acr_raft_wire

// export: packedappend, pack-append, packed-from, packed-to, packed-term, packed-ok, packed-match, packed-round, fastputappend, make-fastputappend, fastputappend-a, fastputappend-b, fastputappend-c, fastputappend-key, fastputappend-val, pack-put-append, fpa-from, fpa-to, fpa-term, fpa-prev, fpa-round, fpa-commit, fpa-prev-term, alive-bit-p, alive-mask-all, alive-mask-set, alive-all, apply-command-res, config-cmd-p, apply-cfg-cmd, count-replicated-voters, init-leader-maps-voters, count-votes-voters, count-acked-voters, tick-ms, max-batch, compact-threshold, min-election-ticks, min-election-ticks-for, election-stagger-for, election-ticks-calc, node-group, chaos-hit, fill-groups-ids

// import acr_raft_store as rs

// Two immediate fixnums use ACR's inline pair transport without a wire encode or decode.
type PackedAppend = struct{ Head int64; Tail int64 }

// Flat single-entry 'put AppendEntries message shared unchanged across leader -> router -> follower hops.
type FastPutAppend struct {
	A int64
	B int64
	C int64
	Key string
	Val string
}

func makeFastputappend(a int64, b int64, c int64, key string, val string) FastPutAppend {
	return FastPutAppend{A: a, B: b, C: c, Key: key, Val: val}
}

// Encode [term:39 | destination:10 | source:10 | ok:1] and [match:29 | round:29].
// A field outside its unsigned range selects the regular, full-width RPC instead.
func packAppend(from int64, to int64, term int64, ok bool, idx int64, round int64) *PackedAppend {
	if ((from >= 0) &&
		(from < 1024) &&
		(to >= 0) &&
		(to < 1024) &&
		(term >= 0) &&
		(term < 549755813888) &&
		(idx >= 0) &&
		(idx < 536870912) &&
		(round >= 0) &&
		(round < 536870912)) {
		return alCons((alWrap(alShl(term, 21)) | (alWrap(alShl(to, 11)) | (alWrap(alShl(from, 1)) | func() any { if alTruthy(ok) { return 1 }; return 0 }()))), (alWrap(alShl(idx, 29)) | round))
	} else {
		panic("non-exhaustive")
	}
}

// Pack a single-entry current-term 'put AppendEntries (entry index = prev + 1, entry term = term), or nil if out of range.
func packPutAppend(from int64, to int64, term int64, prev int64, prevTerm int64, leaderCommit int64, round int64, key string, val string) *FastPutAppend {
	if ((from >= 0) &&
		(from < 1024) &&
		(to >= 0) &&
		(to < 1024) &&
		(term >= 0) &&
		(term < 549755813888) &&
		(prev >= 0) &&
		(prev < 536870912) &&
		(round >= 0) &&
		(round < 536870912) &&
		(leaderCommit >= 0) &&
		(leaderCommit < 536870912) &&
		(prevTerm >= 0) &&
		(prevTerm < 536870912)) {
		return makeFastputappend(
			(alWrap(alShl(term, 20)) | (alWrap(alShl(to, 10)) | from)),
			(alWrap(alShl(prev, 29)) | round),
			(alWrap(alShl(leaderCommit, 29)) | prevTerm),
			key,
			val,
		)
	} else {
		panic("non-exhaustive")
	}
}

// Recover source replica id from FastPutAppend word a.
func fpaFrom(a int64) int64 {
	return (a & 1023)
}

// Recover destination replica id from FastPutAppend word a.
func fpaTo(a int64) int64 {
	return (alShr(a, 10) & 1023)
}

// Recover leader term (also the single entry's term) from FastPutAppend word a.
func fpaTerm(a int64) int64 {
	return alShr(a, 20)
}

// Recover prev-index (the single entry's index is prev + 1) from FastPutAppend word b.
func fpaPrev(b int64) int64 {
	return alShr(b, 29)
}

// Recover leader heartbeat round from FastPutAppend word b.
func fpaRound(b int64) int64 {
	return (b & 536870911)
}

// Recover leader commit-index from FastPutAppend word c.
func fpaCommit(c int64) int64 {
	return alShr(c, 29)
}

// Recover prev-term from FastPutAppend word c.
func fpaPrevTerm(c int64) int64 {
	return (c & 536870911)
}

// True when node id is in [0, 59] and its bit is set in alive-mask.
func aliveBitP(mask int64, id int64) bool {
	return ((id >= 0) && (id < 59) && (!((mask & alWrap(alShl(1, id))) == 0)))
}

// Build a bitmask with bits [0, min(n, 59)) set for initial live dense node ids.
func aliveMaskAll(n int64) int64 {
	k := func() any {
		if (n > 59) {
			return 59
		} else if (n < 0) {
			return 0
		} else {
			return n
		}
	}()
	return alWrap((alWrap(alShl(1, k)) - 1))
}

// Update bit id in alive-mask when id is in [0, 59].
func aliveMaskSet(mask int64, id int64, alive bool) int64 {
	if ((id < 0) || (id >= 59)) {
		return mask
	} else {
		bit := alWrap(alShl(1, id))
		if alTruthy(alive) {
			return (mask | bit)
		} else {
			return (mask & (bit ^ -1))
		}
	}
}

// Recover the original follower id for the leader's per-peer progress table.
func packedFrom(word int64) int64 {
	return (alShr(word, 1) & 1023)
}

// Recover the destination id so the router can enforce topology and chaos.
func packedTo(word int64) int64 {
	return (alShr(word, 11) & 1023)
}

// Recover the full packed term so stale replies cannot advance commit.
func packedTerm(word int64) int64 {
	return alShr(word, 21)
}

// Recover the acceptance flag; failed replies drive replication backoff.
func packedOk(word int64) bool {
	return ((word & 1) == 1)
}

// Recover the follower's acknowledged or hinted index.
func packedMatch(word int64) int64 {
	return alShr(word, 29)
}

// Recover the round for quorum-confirmed leader contact and ReadIndex.
func packedRound(word int64) int64 {
	return (word & 536870911)
}

// Logical clock period in milliseconds: one heartbeat per tick on leaders.
func tickMs() int64 {
	return 25
}

// Maximum number of entries shipped in one AppendEntries RPC.
func maxBatch() int64 {
	return 128
}

// Applied entries retained past the snapshot before automatic compaction triggers.
func compactThreshold() int64 {
	return 256
}

// Minimum election timeout in ticks (Ongaro §4.2.3 leader-lease guard against disrupted/removed servers).
func minElectionTicks() int64 {
	return 6
}

// Disk-backed persistent replicas need wider election timeouts (250 ms) and stagger (100 ms) so
// multi-fsync meta/WAL writes do not trigger spurious step-downs or even-quorum split-vote livelocks.
func minElectionTicksFor(hasStore bool) int64 {
	if alTruthy(hasStore) {
		return 10
	} else {
		return 6
	}
}

// Per-slot election stagger in ticks (100 ms persistent so meta fsync beats the next voter, 50 ms in-memory).
func electionStaggerFor(hasStore bool) int64 {
	if alTruthy(hasStore) {
		return 4
	} else {
		return 2
	}
}

// Return the partition label of one node id (default 0).
func nodeGroup(groups map[int64]int64, id int64) int64 {
	return alNarrow[int64](alMapGetOr(groups, id, 0))
}

// Return true when a chaos period is enabled and divides the message counter.
func chaosHit(every int64, counter int64) bool {
	return ((every > 0) && (alMod(counter, every) == 0))
}

// Set every node in ids to one partition label.
func fillGroupsIds(ids []int64, label int64, groups map[int64]int64) map[int64]int64 {
	if (ids == nil) {
		return groups
	} else {
		return fillGroupsIds(alTail(ids), label, alPut(groups, alHead(ids), label))
	}
}

// Mark node ids [id, n) alive in a liveness map.
func aliveAll(id int64, n int64, acc map[int64]bool) map[int64]bool {
	if (id >= n) {
		return acc
	} else {
		return aliveAll(alWrap((id + 1)), n, alPut(acc, id, true))
	}
}

// Deterministic, staggered election timeout in ticks that shifts order across terms (wrap-safe).
func electionTicksCalc(id int64, term int64, n int64, hasStore bool) int64 {
	slots := func() any { if (n > 0) { return n }; return 1 }()
	r0 := alMod((id & 1152921504606846975), slots)
	r1 := alMod((term & 1152921504606846975), slots)
	return alWrap((minElectionTicksFor(hasStore) + alWrap((electionStaggerFor(hasStore) * alMod(alWrap((r0 + alWrap((3 * r1)))), slots)))))
}

// Apply one replicated key/value command atomically, returning updated map and CAS status.
func applyCommandRes(kv map[string]string, cmd []any) struct{ Head map[string]string; Tail bool } {
	tag := alAt(cmd, 0)
	key := alAt(cmd, 1)
	if alEq(tag, alSym("put")) {
		return struct{ Head map[string]string; Tail bool }{Head: alPut(kv, key, alAt(cmd, 2)), Tail: true}
	} else if alEq(tag, alSym("del")) {
		return struct{ Head map[string]string; Tail bool }{Head: func() any { if alHas(kv, key) { return alDel(kv, key) }; return kv }(), Tail: true}
	} else if alEq(tag, alSym("cas")) {
		if (alHas(kv, key) && alEqual(kv[key], alAt(cmd, 2))) {
			return struct{ Head map[string]string; Tail bool }{Head: alPut(kv, key, alAt(cmd, 3)), Tail: true}
		} else {
			return struct{ Head map[string]string; Tail bool }{Head: kv, Tail: nil}
		}
	} else {
		return struct{ Head map[string]string; Tail bool }{Head: kv, Tail: true}
	}
}

// True when command cmd is a Raft §6 membership configuration entry.
func configCmdP(cmd []any) bool {
	tag := alAt(cmd, 0)
	return (alEq(tag, alSym("cfg-add")) || alEq(tag, alSym("cfg-rem")))
}

// Apply one config entry to voter list vs.
func applyCfgCmd(vs []int64, cmd []any) []int64 {
	tag := alAt(cmd, 0)
	nid := rs.parseNodeId(alAt(cmd, 1))
	if (nid < 0) {
		return vs
	} else if alEq(tag, alSym("cfg-add")) {
		return rs.votersAdd(vs, nid)
	} else if alEq(tag, alSym("cfg-rem")) {
		return rs.votersRem(vs, nid)
	} else {
		return vs
	}
}

// Count voters in vs whose match-index is at least idx (leader counts itself only if in vs).
func countReplicatedVoters(vs []int64, idx int64, leaderId int64, leaderLast int64, matchMap map[int64]int64, acc int64) int64 {
	if (vs == nil) {
		return acc
	} else {
		id := alHead(vs)
		mi := func() any { if (id == leaderId) { return leaderLast }; return alMapGetOr(matchMap, id, 0) }()
		return countReplicatedVoters(
			alTail(vs),
			idx,
			leaderId,
			leaderLast,
			matchMap,
			func() any { if (mi >= idx) { return alWrap((acc + 1)) }; return acc }(),
		)
	}
}

// Initialize leader next-index and match-index maps for every voter in vs.
func initLeaderMapsVoters(vs []int64, nextVal int64, ni map[int64]int64, mi map[int64]int64) struct{ Head map[int64]int64; Tail map[int64]int64 } {
	if (vs == nil) {
		return struct{ Head map[int64]int64; Tail map[int64]int64 }{Head: ni, Tail: mi}
	} else {
		return initLeaderMapsVoters(
			alTail(vs),
			nextVal,
			alPut(ni, alHead(vs), nextVal),
			alPut(mi, alHead(vs), 0),
		)
	}
}

// Count votes granted by members of vs.
func countVotesVoters(vs []int64, votes map[int64]bool, acc int64) int64 {
	if (vs == nil) {
		return acc
	} else {
		return countVotesVoters(
			alTail(vs),
			votes,
			func() any { if alTruthy(alMapGetOr(votes, alHead(vs), nil)) { return alWrap((acc + 1)) }; return acc }(),
		)
	}
}

// Count voters in vs (self included if in vs) that acknowledged a heartbeat round >= round.
func countAckedVoters(vs []int64, selfId int64, acked map[int64]int64, round int64, acc int64) int64 {
	if (vs == nil) {
		return acc
	} else {
		id := alHead(vs)
		return countAckedVoters(
			alTail(vs),
			selfId,
			acked,
			round,
			func() any { if ((id == selfId) || (alMapGetOr(acked, id, 0) >= round)) { return alWrap((acc + 1)) }; return acc }(),
		)
	}
}

