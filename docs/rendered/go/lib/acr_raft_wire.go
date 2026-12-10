// [Alien pure view (go) | 16 fns, 0 structs | 0 effectful]
package acr_raft_wire

// Alien semantics helpers used below
type AlPair struct {
	Head any
	Tail any
}

func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
func alShl(a, b int64) int64 { return int64(uint64(a) << (uint(b) & 63)) }
func alShr(a, b int64) int64 { return a >> (uint(b) & 63) }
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

// export: packedappend, pack-append, packed-from, packed-to, packed-term, packed-ok, packed-match, packed-round, tick-ms, max-batch, compact-threshold, min-election-ticks, min-election-ticks-for, election-stagger-for, node-group, chaos-hit, fill-groups-ids

// Two immediate fixnums use ACR's inline pair transport without a wire encode or decode.
type PackedAppend = struct{ Head int64; Tail int64 }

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

