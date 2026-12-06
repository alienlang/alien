// [Alien pure view (go) | 115 fns, 14 structs | 56 effectful]
// effects: spawn=3
package acr_raft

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
	default:
		return alEq(a, b)
	}
}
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
func alRecv() any { return nil }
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
func alSliceHeadOpt[T any](xs []T) *T {
	if len(xs) == 0 { return nil }
	v := xs[0]
	return &v
}

// module acr_raft

// export: raftcommand, raftlogentry, raftnodestate, raftcluster, raftrole, make-raftlogentry, make-raftnodestate, raftlogentry-term, raftlogentry-index, raftlogentry-cmd, raftnodestate-id, raftnodestate-term, raftnodestate-role, raftnodestate-voted-for, raftnodestate-log, raftnodestate-last-index, raftnodestate-last-term, raftnodestate-commit-index, raftnodestate-last-applied, raftnodestate-snapshot-index, raftnodestate-snapshot-term, raftnodestate-snapshot-kv, raftnodestate-kv, raftnodestate-next-index, raftnodestate-match-index, raftnodestate-alive, raft-role-of, raft-majority, raft-log-up-to-date, raft-term-at, raft-log-length, raft-log-entries, raft-make-node, raft-request-vote, raft-handle-vote-reply, raft-become-leader, raft-client-append, raft-append-entries, raft-handle-append-reply, raft-advance-commit, raft-install-snapshot, raft-handle-snapshot-reply, raft-compact-log, raft-apply-committed, raft-read-ready, raft-cluster-start, raft-kv-put, raft-kv-get, raft-kv-del, raft-kv-cas, raft-kv-put-on, raft-kv-get-on, raft-kv-del-on, raft-kv-cas-on, raft-partition, raft-heal, raft-kill-node, raft-restart-node, raft-set-chaos, raft-chaos-stats, raft-leader, raft-await-leader, raft-node-state, raft-snapshot, raft-cluster-stop

// Raft server role (section 5.1); a closed union so role dispatch is exhaustive and typo-proof.
type RaftRole = AlSym /* 'follower | 'candidate | 'leader */

// Fixed-shape command tuple storing tag, key, expected/current value, and replacement value.
type RaftCommand = []any

// A Raft log record carrying its originating term, absolute index, and state-machine command.
type RaftLogEntry struct {
	Term int64
	Index int64
	Cmd RaftCommand
}

func makeRaftlogentry(term int64, index int64, cmd RaftCommand) RaftLogEntry {
	return RaftLogEntry{Term: term, Index: index, Cmd: cmd}
}

// Complete persistent and volatile state for one Raft replica. The log is an absolute-index
// map holding entries in (snapshot-index, last-index], with the tail term cached for O(1) access.
type RaftNodeState struct {
	Id int64
	Term int64
	Role RaftRole
	VotedFor *int64
	Log map[int64]RaftLogEntry
	LastIndex int64
	LastTerm int64
	CommitIndex int64
	LastApplied int64
	SnapshotIndex int64
	SnapshotTerm int64
	SnapshotKv map[string]string
	Kv map[string]string
	NextIndex map[int64]int64
	MatchIndex map[int64]int64
	Alive bool
}

func makeRaftnodestate(id int64, term int64, role RaftRole, votedFor *int64, log map[int64]RaftLogEntry, lastIndex int64, lastTerm int64, commitIndex int64, lastApplied int64, snapshotIndex int64, snapshotTerm int64, snapshotKv map[string]string, kv map[string]string, nextIndex map[int64]int64, matchIndex map[int64]int64, alive bool) RaftNodeState {
	return RaftNodeState{Id: id, Term: term, Role: role, VotedFor: votedFor, Log: log, LastIndex: lastIndex, LastTerm: lastTerm, CommitIndex: commitIndex, LastApplied: lastApplied, SnapshotIndex: snapshotIndex, SnapshotTerm: snapshotTerm, SnapshotKv: snapshotKv, Kv: kv, NextIndex: nextIndex, MatchIndex: matchIndex, Alive: alive}
}

// Typed result payload returned to a client for one correlated request reference.
type RaftResult interface {
	isRaftResult()
}

type ResBool struct {
	Ok bool
}

func (ResBool) isRaftResult() {}

type ResVal struct {
	Val *string
}

func (ResVal) isRaftResult() {}

type ResNotLeader struct {
	Hint int64
}

func (ResNotLeader) isRaftResult() {}

type ResLeader struct {
	LeaderId int64
}

func (ResLeader) isRaftResult() {}

type ResState struct {
	St *RaftNodeState
}

func (ResState) isRaftResult() {}

type ResStats struct {
	Forwarded int64
	Dropped int64
	Duplicated int64
	Reordered int64
}

func (ResStats) isRaftResult() {}

// Reply messages delivered to client actors; every RaftReply carries its request reference.
type RaftReplyMsg interface {
	isRaftReplyMsg()
}

type RaftRefReply struct {
	Ref int64
}

func (RaftRefReply) isRaftReplyMsg() {}

type RaftReply struct {
	Ref int64
	Res RaftResult
}

func (RaftReply) isRaftReplyMsg() {}

// Raft peer-to-peer RPCs and replies; rounds let a leader confirm ReadIndex heartbeat quorums.
type RaftRpc interface {
	isRaftRpc()
}

type RpcVoteReq struct {
	Term int64
	LastIndex int64
	LastTerm int64
}

func (RpcVoteReq) isRaftRpc() {}

type RpcVoteResp struct {
	Term int64
	Granted bool
}

func (RpcVoteResp) isRaftRpc() {}

type RpcAppendReq struct {
	Term int64
	PrevIndex int64
	PrevTerm int64
	Entries []RaftLogEntry
	LeaderCommit int64
	Round int64
}

func (RpcAppendReq) isRaftRpc() {}

type RpcAppendResp struct {
	Term int64
	Success bool
	MatchIdx int64
	Round int64
}

func (RpcAppendResp) isRaftRpc() {}

type RpcSnapReq struct {
	Term int64
	LastIndex int64
	LastTerm int64
	Kv map[string]string
	Round int64
}

func (RpcSnapReq) isRaftRpc() {}

type RpcSnapResp struct {
	Term int64
	Success bool
	LastIndex int64
	Round int64
}

func (RpcSnapResp) isRaftRpc() {}

// Client commands accepted by a leader replica.
type RaftClientReq interface {
	isRaftClientReq()
}

type ClientWrite struct {
	Cmd RaftCommand
}

func (ClientWrite) isRaftClientReq() {}

type ClientRead struct {
	Key string
}

func (ClientRead) isRaftClientReq() {}

// Messages accepted by each autonomous replica actor.
type RaftNodeMsg interface {
	isRaftNodeMsg()
}

type NodeRpc struct {
	From int64
	Rpc RaftRpc
}

func (NodeRpc) isRaftNodeMsg() {}

type NodeClient struct {
	ReplyTo AlPid[RaftReplyMsg]
	Ref int64
	Req RaftClientReq
}

func (NodeClient) isRaftNodeMsg() {}

type NodeInspect struct {
	ReplyTo AlPid[RaftReplyMsg]
	Ref int64
}

func (NodeInspect) isRaftNodeMsg() {}

type NodeCompact struct {
	ReplyTo AlPid[RaftReplyMsg]
	Ref int64
}

func (NodeCompact) isRaftNodeMsg() {}

type NodeTick struct{}

func (NodeTick) isRaftNodeMsg() {}

type NodeCrash struct{}

func (NodeCrash) isRaftNodeMsg() {}

type NodeRestart struct{}

func (NodeRestart) isRaftNodeMsg() {}

type NodeStop struct{}

func (NodeStop) isRaftNodeMsg() {}

// Messages accepted by a replica's private heartbeat ticker actor.
type RaftTickMsg interface {
	isRaftTickMsg()
}

type TickStop struct{}

func (TickStop) isRaftTickMsg() {}

// Messages accepted by the transport router (peer RPC forwarding, discovery, and test controls).
type RaftRouterMsg interface {
	isRaftRouterMsg()
}

type RouterAttach struct {
	Nodes map[int64]AlPid[RaftNodeMsg]
}

func (RouterAttach) isRaftRouterMsg() {}

type RouterRpc struct {
	From int64
	To int64
	Rpc RaftRpc
}

func (RouterRpc) isRaftRouterMsg() {}

type RouterRole struct {
	Id int64
	Term int64
	Role RaftRole
}

func (RouterRole) isRaftRouterMsg() {}

type RouterNewRef struct {
	ReplyTo AlPid[RaftReplyMsg]
}

func (RouterNewRef) isRaftRouterMsg() {}

type RouterClient struct {
	ReplyTo AlPid[RaftReplyMsg]
	Ref int64
	Target int64
	Req RaftClientReq
}

func (RouterClient) isRaftRouterMsg() {}

type RouterInspect struct {
	ReplyTo AlPid[RaftReplyMsg]
	Ref int64
	Id int64
}

func (RouterInspect) isRaftRouterMsg() {}

type RouterLeader struct {
	ReplyTo AlPid[RaftReplyMsg]
	Ref int64
}

func (RouterLeader) isRaftRouterMsg() {}

type RouterPartition struct {
	ReplyTo AlPid[RaftReplyMsg]
	Ref int64
	GroupA []int64
	GroupB []int64
}

func (RouterPartition) isRaftRouterMsg() {}

type RouterHeal struct {
	ReplyTo AlPid[RaftReplyMsg]
	Ref int64
}

func (RouterHeal) isRaftRouterMsg() {}

type RouterAlive struct {
	ReplyTo AlPid[RaftReplyMsg]
	Ref int64
	Id int64
	Alive bool
}

func (RouterAlive) isRaftRouterMsg() {}

type RouterSnapshot struct {
	ReplyTo AlPid[RaftReplyMsg]
	Ref int64
}

func (RouterSnapshot) isRaftRouterMsg() {}

type RouterChaos struct {
	ReplyTo AlPid[RaftReplyMsg]
	Ref int64
	DropEvery int64
	DupEvery int64
	ReorderEvery int64
}

func (RouterChaos) isRaftRouterMsg() {}

type RouterStats struct {
	ReplyTo AlPid[RaftReplyMsg]
	Ref int64
}

func (RouterStats) isRaftRouterMsg() {}

type RouterStop struct {
	ReplyTo AlPid[RaftReplyMsg]
	Ref int64
}

func (RouterStop) isRaftRouterMsg() {}

// Opaque handle to a running Raft transport router and its replica actors.
type RaftCluster struct {
	Size int64
	Router AlPid[RaftRouterMsg]
}

func makeRaftcluster(size int64, router AlPid[RaftRouterMsg]) RaftCluster {
	return RaftCluster{Size: size, Router: router}
}

// A leader-side client write waiting for its log index to commit in the recorded term.
type RaftPendWrite struct {
	Term int64
	ReplyTo AlPid[RaftReplyMsg]
	Ref int64
}

func makeRaftpendwrite(term int64, replyTo AlPid[RaftReplyMsg], ref int64) RaftPendWrite {
	return RaftPendWrite{Term: term, ReplyTo: replyTo, Ref: ref}
}

// A leader-side ReadIndex read waiting for a heartbeat quorum acknowledging round or later.
type RaftPendRead struct {
	Round int64
	ReplyTo AlPid[RaftReplyMsg]
	Ref int64
	Key string
}

func makeRaftpendread(round int64, replyTo AlPid[RaftReplyMsg], ref int64, key string) RaftPendRead {
	return RaftPendRead{Round: round, ReplyTo: replyTo, Ref: ref, Key: key}
}

// Actor-private runtime of one replica: Raft state plus votes, rounds, and pending client calls.
type RaftNodeRt struct {
	St RaftNodeState
	N int64
	Router AlPid[RaftRouterMsg]
	Votes map[int64]bool
	LeaderHint int64
	Round int64
	Acked map[int64]int64
	PendW map[int64]RaftPendWrite
	PendR []RaftPendRead
	Down bool
	Idle int64
	Ticker *AlPid[RaftTickMsg]
}

func makeRaftnodert(st RaftNodeState, n int64, router AlPid[RaftRouterMsg], votes map[int64]bool, leaderHint int64, round int64, acked map[int64]int64, pendW map[int64]RaftPendWrite, pendR []RaftPendRead, down bool, idle int64, ticker *AlPid[RaftTickMsg]) RaftNodeRt {
	return RaftNodeRt{St: st, N: n, Router: router, Votes: votes, LeaderHint: leaderHint, Round: round, Acked: acked, PendW: pendW, PendR: pendR, Down: down, Idle: idle, Ticker: ticker}
}

// Transport router state: replica pids, partition labels, liveness, discovery table, cached leader, and chaos.
type RaftRouterSt struct {
	N int64
	Nodes map[int64]AlPid[RaftNodeMsg]
	Groups map[int64]int64
	Alive map[int64]bool
	Terms map[int64]int64
	Roles map[int64]RaftRole
	CachedLeader int64
	NextRef int64
	DropEvery int64
	DupEvery int64
	ReorderEvery int64
	Counter int64
	HeldFrom int64
	HeldTo int64
	Held *RaftRpc
	StatFwd int64
	StatDrop int64
	StatDup int64
	StatReord int64
}

func makeRaftrouterst(n int64, nodes map[int64]AlPid[RaftNodeMsg], groups map[int64]int64, alive map[int64]bool, terms map[int64]int64, roles map[int64]RaftRole, cachedLeader int64, nextRef int64, dropEvery int64, dupEvery int64, reorderEvery int64, counter int64, heldFrom int64, heldTo int64, held *RaftRpc, statFwd int64, statDrop int64, statDup int64, statReord int64) RaftRouterSt {
	return RaftRouterSt{N: n, Nodes: nodes, Groups: groups, Alive: alive, Terms: terms, Roles: roles, CachedLeader: cachedLeader, NextRef: nextRef, DropEvery: dropEvery, DupEvery: dupEvery, ReorderEvery: reorderEvery, Counter: counter, HeldFrom: heldFrom, HeldTo: heldTo, Held: held, StatFwd: statFwd, StatDrop: statDrop, StatDup: statDup, StatReord: statReord}
}

// Thread a struct through a sequence of (setter-fn value) updates in left-to-right order.
// macro
func setSt(st any, updates ...any) any {
	go_ := func(self any, acc any, us any) any {
		if (us == nil) {
			return acc
		} else {
			return self(self, []any{alHead(alHead(us)), acc, alHead(alTail(alHead(us)))}, alTail(us))
		}
	}
	return go_(go_, st, updates)
}

// Emit a correlated router control RPC allocating ref via new-ref and awaiting reply up to 2000 ms.
// macro
func rcall(cluster any, msgCtor any, args ...any) any {
	return []any{
		alSym("let"),
		[]any{[]any{alSym("__ref"), []any{alSym("new-ref"), cluster}}},
		[]any{
			alSym("router-call"),
			cluster,
			alSym("__ref"),
			alCons(msgCtor, alCons([]any{alSym("self")}, alCons(alSym("__ref"), args))),
			2000,
		},
	}
}

// Emit a correlated router RPC and extract one RaftResult variant, returning default on nil or mismatch.
// macro
func rcallAs(cluster any, msgCtor any, args any, default_ any, pat any, expr any) any {
	return []any{
		alSym("let"),
		[]any{[]any{alSym("__res"), alCons(alSym("rcall"), alCons(cluster, alCons(msgCtor, args)))}},
		[]any{
			alSym("if"),
			[]any{alSym("null"), alSym("__res")},
			default_,
			[]any{alSym("match"), alSym("__res"), []any{pat, expr}, []any{alSym("_"), default_}},
		},
	}
}

// Logical clock period in milliseconds: one heartbeat per tick on leaders.
// local
func tickMs() int64 {
	return 25
}

// Maximum number of entries shipped in one AppendEntries RPC.
// local
func maxBatch() int64 {
	return 128
}

// Applied entries retained past the snapshot before automatic compaction triggers.
// local
func compactThreshold() int64 {
	return 256
}

// Staggered election timeout in ticks without leader contact (6..6+2(n-1)), varying per term
// so replicas rarely split votes.
// local
func electionTicks(st RaftNodeState, n int64) int64 {
	slots := func() any { if (n > 0) { return n }; return 1 }()
	return alWrap((6 + alWrap((2 * alMod(alWrap((raftnodestateId(st) + alWrap((3 * raftnodestateTerm(st))))), slots)))))
}

// Return true when votes form a strict majority of total replicas.
func raftMajority(votes int64, total int64) bool {
	return ((total > 0) && (alWrap((votes * 2)) > total))
}

// Compare candidate and voter log tails using Raft's term-first ordering.
func raftLogUpToDate(candidateTerm int64, candidateIndex int64, voterTerm int64, voterIndex int64) bool {
	return ((candidateTerm > voterTerm) ||
		((candidateTerm == voterTerm) && (candidateIndex >= voterIndex)))
}

// Return the term at an absolute index honoring the snapshot boundary, or -1 when absent.
func raftTermAt(st RaftNodeState, index int64) int64 {
	snap := raftnodestateSnapshotIndex(st)
	if (index < snap) {
		return -1
	} else if (index == snap) {
		return raftnodestateSnapshotTerm(st)
	} else if (index > raftnodestateLastIndex(st)) {
		return -1
	} else if (index == raftnodestateLastIndex(st)) {
		return raftnodestateLastTerm(st)
	} else {
		m := raftnodestateLog(st)
		if alHas(m, index) {
			return raftlogentryTerm(alGet(m, index))
		} else {
			return -1
		}
	}
}

// Count entries retained after the snapshot boundary.
func raftLogLength(st RaftNodeState) int64 {
	return alWrap((raftnodestateLastIndex(st) - raftnodestateSnapshotIndex(st)))
}

// Collect retained entries with indices in [from, to] into a chronological list.
// local
func logRange(m map[int64]RaftLogEntry, from int64, to int64, acc []RaftLogEntry) []RaftLogEntry {
	if (to < from) {
		return acc
	} else {
		return logRange(
			m,
			from,
			alWrap((to - 1)),
			func() any { if alHas(m, to) { return alCons(m[to], acc) }; return acc }(),
		)
	}
}

// Return every retained entry of a replica as a chronological list (tests and inspection).
func raftLogEntries(st RaftNodeState) []RaftLogEntry {
	return logRange(
		raftnodestateLog(st),
		alWrap((raftnodestateSnapshotIndex(st) + 1)),
		raftnodestateLastIndex(st),
		nil,
	)
}

// Copy retained entries in [from, to] into a fresh indexed map (faster than dropping a large prefix).
// local
func logCopyRange(src map[int64]RaftLogEntry, from int64, to int64, acc map[int64]RaftLogEntry) map[int64]RaftLogEntry {
	if (from > to) {
		return acc
	} else {
		return logCopyRange(
			src,
			alWrap((from + 1)),
			to,
			func() any { if alHas(src, from) { return alPut(acc, from, src[from]) }; return acc }(),
		)
	}
}

// Remove every entry with index in [from, to] from the indexed log.
// local
func logDropRange(m map[int64]RaftLogEntry, from int64, to int64) map[int64]RaftLogEntry {
	if (from > to) {
		return m
	} else {
		return logDropRange(
			func() any { if alHas(m, from) { return alDel(m, from) }; return m }(),
			alWrap((from + 1)),
			to,
		)
	}
}

// Append one entry at last-index + 1 in O(log n), updating the cached tail index and term.
// local
func stAppend(st RaftNodeState, e RaftLogEntry) RaftNodeState {
	return setSt(
		st,
		raftnodestateWithLog(alPut(raftnodestateLog(st), raftlogentryIndex(e), e)),
		raftnodestateWithLastIndex(raftlogentryIndex(e)),
		raftnodestateWithLastTerm(raftlogentryTerm(e)),
	)
}

// Drop every entry after keep-index (conflict truncation), recomputing the cached tail.
// local
func stTruncateAfter(st RaftNodeState, keepIndex int64) RaftNodeState {
	keepTerm := raftTermAt(st, keepIndex)
	return setSt(
		st,
		raftnodestateWithLog(logDropRange(raftnodestateLog(st), alWrap((keepIndex + 1)), raftnodestateLastIndex(st))),
		raftnodestateWithLastIndex(keepIndex),
		raftnodestateWithLastTerm(keepTerm),
	)
}

// Insert chronological entries into an indexed log map.
// local
func logIndexList(entries []RaftLogEntry, acc map[int64]RaftLogEntry) map[int64]RaftLogEntry {
	if (entries == nil) {
		return acc
	} else {
		return logIndexList(alTail(entries), alPut(acc, raftlogentryIndex(alHead(entries)), alHead(entries)))
	}
}

// Return the last entry of a chronological list, or nil when empty.
// local
func listLastEntry(entries []RaftLogEntry) *RaftLogEntry {
	if (entries == nil) {
		return nil
	} else if (alTail(entries) == nil) {
		return alSliceHeadOpt(entries)
	} else {
		return listLastEntry(alTail(entries))
	}
}

// Narrow a caller-supplied role symbol into RaftRole (e.g. before make-raftnodestate), aborting on an
// unknown role.
func raftRoleOf(role AlSym) RaftRole {
	__xar_case_k := role
	switch __xar_case_k {
	case alSym("follower"):
		return alSym("follower")
	case alSym("candidate"):
		return alSym("candidate")
	case alSym("leader"):
		return alSym("leader")
	default:
		panic(alCat("raft: unknown role: ", alStr(role)))
	}
}

// Build a replica from a chronological entry list (unit tests); kv is rebuilt by applying commits.
// role stays a plain sym for existing callers and is narrowed (unknown roles abort) here.
func raftMakeNode(id int64, term int64, role0 AlSym, votedFor *int64, entries []RaftLogEntry, commitIndex int64, snapIdx int64, snapTerm int64) RaftNodeState {
	role := raftRoleOf(role0)
	last := listLastEntry(entries)
	lastIndex := func() any { if (last == nil) { return snapIdx }; return raftlogentryIndex(last) }()
	lastTerm := func() any { if (last == nil) { return snapTerm }; return raftlogentryTerm(last) }()
	return makeRaftnodestate(
		id,
		term,
		role,
		votedFor,
		logIndexList(entries, map[any]any{}),
		lastIndex,
		lastTerm,
		commitIndex,
		snapIdx,
		snapIdx,
		snapTerm,
		map[any]any{},
		map[any]any{},
		map[any]any{},
		map[any]any{},
		true,
	)
}

// Update term, step down to follower, and clear voted-for when rpc-term exceeds current term.
// local
func stepDownIfHigher(st RaftNodeState, rpcTerm int64) RaftNodeState {
	if (rpcTerm > raftnodestateTerm(st)) {
		return setSt(
			st,
			raftnodestateWithTerm(rpcTerm),
			raftnodestateWithRole(alSym("follower")),
			raftnodestateWithVotedFor(nil),
		)
	} else {
		return st
	}
}

// Transition a replica to follower in its current term without clearing voted-for.
// local
func becomeFollower(st RaftNodeState) RaftNodeState {
	if alEq(raftnodestateRole(st), alSym("follower")) {
		return st
	} else {
		return raftnodestateWithRole(st, alSym("follower"))
	}
}

// Apply one replicated key/value command atomically, returning updated map and CAS status.
// local
func applyCommandRes(kv map[string]string, cmd RaftCommand) struct{ Head map[string]string; Tail bool } {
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

// Apply entries in (last-applied, commit-index] one at a time, collecting (index . result) pairs.
// local
func applyCollect(st RaftNodeState, results []struct{ Head int64; Tail bool }) struct{ Head RaftNodeState; Tail []struct{ Head int64; Tail bool } } {
	idx := alWrap((raftnodestateLastApplied(st) + 1))
	m := raftnodestateLog(st)
	if ((idx > raftnodestateCommitIndex(st)) || (!(alHas(m, idx)))) {
		return struct{ Head RaftNodeState; Tail []struct{ Head int64; Tail bool } }{Head: st, Tail: results}
	} else {
		res := applyCommandRes(raftnodestateKv(st), raftlogentryCmd(alGet(m, idx)))
		return applyCollect(
			raftnodestateWithLastApplied(raftnodestateWithKv(st, alHead(res)), idx),
			alCons(alCons(idx, alTail(res)), results),
		)
	}
}

// Advance last-applied up to commit-index, applying newly committed entries to kv.
func raftApplyCommitted(st RaftNodeState) RaftNodeState {
	return alHead(applyCollect(st, nil))
}

// Evaluate RequestVote without effects, enforcing term, single-vote, and log freshness rules.
func raftRequestVote(st RaftNodeState, candidate int64, term int64, lastTerm int64, lastIndex int64) struct{ Head RaftNodeState; Tail bool } {
	if (term < raftnodestateTerm(st)) {
		return struct{ Head RaftNodeState; Tail bool }{Head: st, Tail: nil}
	} else {
		st1 := stepDownIfHigher(st, term)
		vf := raftnodestateVotedFor(st1)
		voteOk := ((vf == nil) || (vf == candidate))
		logOk := raftLogUpToDate(lastTerm, lastIndex, raftnodestateLastTerm(st1), raftnodestateLastIndex(st1))
		grant := alAnd(voteOk, func() any { return logOk })
		if alTruthy(grant) {
			voted := raftnodestateWithVotedFor(st1, candidate)
			return struct{ Head RaftNodeState; Tail bool }{Head: func() any { if (candidate == raftnodestateId(st1)) { return voted }; return becomeFollower(voted) }(), Tail: true}
		} else {
			return struct{ Head RaftNodeState; Tail bool }{Head: st1, Tail: nil}
		}
	}
}

// Process RequestVoteReply: step down on higher term, else report whether the vote counts now.
func raftHandleVoteReply(st RaftNodeState, replyTerm int64, granted bool) struct{ Head RaftNodeState; Tail bool } {
	if (replyTerm > raftnodestateTerm(st)) {
		return struct{ Head RaftNodeState; Tail bool }{Head: stepDownIfHigher(st, replyTerm), Tail: nil}
	} else {
		return struct{ Head RaftNodeState; Tail bool }{Head: st, Tail: alAnd(
			granted,
			func() any {
				return (alEq(raftnodestateRole(st), alSym("candidate")) && (replyTerm == raftnodestateTerm(st)))
			},
		)}
	}
}

// Initialize leader next-index and match-index maps for all peers.
// local
func initLeaderMaps(id int64, n int64, nextVal int64, ni map[int64]int64, mi map[int64]int64) struct{ Head map[int64]int64; Tail map[int64]int64 } {
	if (id >= n) {
		return struct{ Head map[int64]int64; Tail map[int64]int64 }{Head: ni, Tail: mi}
	} else {
		return initLeaderMaps(alWrap((id + 1)), n, nextVal, alPut(ni, id, nextVal), alPut(mi, id, 0))
	}
}

// Append a client command at last-index + 1 in the leader's current term (O(log n)).
func raftClientAppend(st RaftNodeState, cmd RaftCommand) RaftNodeState {
	idx := alWrap((raftnodestateLastIndex(st) + 1))
	id := raftnodestateId(st)
	st1 := stAppend(st, makeRaftlogentry(raftnodestateTerm(st), idx, cmd))
	return raftnodestateWithMatchIndex(
		raftnodestateWithNextIndex(st1, alPut(raftnodestateNextIndex(st1), id, alWrap((idx + 1)))),
		alPut(raftnodestateMatchIndex(st1), id, idx),
	)
}

// Promote a candidate: reset peer progress and append the current-term no-op entry so the
// new leader commits an entry of its own term (Raft section 8; required by ReadIndex).
func raftBecomeLeader(st RaftNodeState, n int64) RaftNodeState {
	maps := initLeaderMaps(0, n, alWrap((raftnodestateLastIndex(st) + 1)), map[any]any{}, map[any]any{})
	st1 := raftnodestateWithMatchIndex(
		raftnodestateWithNextIndex(raftnodestateWithRole(st, alSym("leader")), alHead(maps)),
		alTail(maps),
	)
	return raftClientAppend(st1, []any{alSym("noop"), "", "", ""})
}

// Single-pass contiguity check + conflict-only merge + entry count; returns (cons merged last-new)
// or nil if entries are non-contiguous, open a gap, or conflict with a committed/snapshot index.
// local
func mergeContiguous(st RaftNodeState, entries []RaftLogEntry, expectedIndex int64) *struct{ Head RaftNodeState; Tail int64 } {
	if (entries == nil) {
		return alCons(st, alWrap((expectedIndex - 1)))
	} else {
		e := alHead(entries)
		i := raftlogentryIndex(e)
		if (!(i == expectedIndex)) {
			return nil
		} else {
			snap := raftnodestateSnapshotIndex(st)
			last := raftnodestateLastIndex(st)
			nextExp := alWrap((expectedIndex + 1))
			if (i < snap) {
				return mergeContiguous(st, alTail(entries), nextExp)
			} else if (i == snap) {
				if (raftlogentryTerm(e) == raftnodestateSnapshotTerm(st)) {
					return mergeContiguous(st, alTail(entries), nextExp)
				} else {
					panic("non-exhaustive")
				}
			} else if (i > alWrap((last + 1))) {
				return nil
			} else if (i == alWrap((last + 1))) {
				return mergeContiguous(stAppend(st, e), alTail(entries), nextExp)
			} else if (raftTermAt(st, i) == raftlogentryTerm(e)) {
				return mergeContiguous(st, alTail(entries), nextExp)
			} else if (i <= raftnodestateCommitIndex(st)) {
				return nil
			} else {
				return mergeContiguous(stAppend(stTruncateAfter(st, alWrap((i - 1))), e), alTail(entries), nextExp)
			}
		}
	}
}

// Evaluate AppendEntries: term monotonicity, prev-index/prev-term match, conflict-only
// truncation, and a monotonic commit-index bounded by the last new entry, then apply.
func raftAppendEntries(st RaftNodeState, term int64, prevIndex int64, prevTerm int64, entries []RaftLogEntry, leaderCommit int64) struct{ Head RaftNodeState; Tail bool } {
	if (term < raftnodestateTerm(st)) {
		return struct{ Head RaftNodeState; Tail bool }{Head: st, Tail: nil}
	} else {
		st1 := becomeFollower(stepDownIfHigher(st, term))
		if (prevIndex < 0) {
			return struct{ Head RaftNodeState; Tail bool }{Head: st1, Tail: nil}
		} else if ((prevIndex >= raftnodestateSnapshotIndex(st1)) && (!(raftTermAt(st1, prevIndex) == prevTerm))) {
			return struct{ Head RaftNodeState; Tail bool }{Head: st1, Tail: nil}
		} else if (entries == nil) {
			oldCommit := raftnodestateCommitIndex(st1)
			cand := func() any { if (leaderCommit < prevIndex) { return leaderCommit }; return prevIndex }()
			newCommit := func() any { if (cand > oldCommit) { return cand }; return oldCommit }()
			if (newCommit > oldCommit) {
				return struct{ Head RaftNodeState; Tail bool }{Head: raftApplyCommitted(raftnodestateWithCommitIndex(st1, newCommit)), Tail: true}
			} else {
				return struct{ Head RaftNodeState; Tail bool }{Head: func() any { if (oldCommit > raftnodestateLastApplied(st1)) { return raftApplyCommitted(st1) }; return st1 }(), Tail: true}
			}
		} else {
			res := mergeContiguous(st1, entries, alWrap((prevIndex + 1)))
			if (res == nil) {
				return struct{ Head RaftNodeState; Tail bool }{Head: st1, Tail: nil}
			} else {
				merged := alHead(res)
				lastNew := alTail(res)
				oldCommit := raftnodestateCommitIndex(merged)
				cand := func() any { if (leaderCommit < lastNew) { return leaderCommit }; return lastNew }()
				newCommit := func() any { if (cand > oldCommit) { return cand }; return oldCommit }()
				st2 := func() any { if (newCommit > oldCommit) { return raftnodestateWithCommitIndex(merged, newCommit) }; return merged }()
				return struct{ Head RaftNodeState; Tail bool }{Head: func() any { if (newCommit > raftnodestateLastApplied(st2)) { return raftApplyCommitted(st2) }; return st2 }(), Tail: true}
			}
		}
	}
}

// Count replicas in [0, n) whose match-index is at least idx (the leader counts its tail).
// local
func countReplicated(id int64, n int64, idx int64, leaderId int64, leaderLast int64, matchMap map[int64]int64, acc int64) int64 {
	if (id >= n) {
		return acc
	} else {
		mi := func() any { if (id == leaderId) { return leaderLast }; return alMapGetOr(matchMap, id, 0) }()
		return countReplicated(
			alWrap((id + 1)),
			n,
			idx,
			leaderId,
			leaderLast,
			matchMap,
			func() any { if (mi >= idx) { return alWrap((acc + 1)) }; return acc }(),
		)
	}
}

// Scan current-term entries downward from start-idx for the highest majority-replicated index
// (Figure 8); entries from older terms are never committed by counting replicas.
// local
func findFigure8Commit(st RaftNodeState, n int64, curTerm int64, curCommit int64, idx int64) int64 {
	if (idx <= curCommit) {
		return curCommit
	} else if (!(raftTermAt(st, idx) == curTerm)) {
		return curCommit
	} else if alTruthy(raftMajority(
		countReplicated(
			0,
			n,
			idx,
			raftnodestateId(st),
			raftnodestateLastIndex(st),
			raftnodestateMatchIndex(st),
			0,
		),
		n,
	)) {
		return idx
	} else {
		return findFigure8Commit(st, n, curTerm, curCommit, alWrap((idx - 1)))
	}
}

// Raise a leader's commit-index under Figure 8 scanning downward from start-idx.
// local
func advanceCommitFrom(st RaftNodeState, n int64, startIdx int64) RaftNodeState {
	curCommit := raftnodestateCommitIndex(st)
	if ((!(alEq(raftnodestateRole(st), alSym("leader")))) || (startIdx <= curCommit)) {
		return st
	} else {
		best := findFigure8Commit(st, n, raftnodestateTerm(st), curCommit, startIdx)
		if (best > curCommit) {
			return raftnodestateWithCommitIndex(st, best)
		} else {
			return st
		}
	}
}

// Raise a leader's commit-index under the Figure 8 rule without applying entries.
// local
func advanceCommitIndex(st RaftNodeState, n int64) RaftNodeState {
	return advanceCommitFrom(st, n, raftnodestateLastIndex(st))
}

// Advance leader commit-index strictly under Raft's Figure 8 rule and apply committed entries.
func raftAdvanceCommit(st RaftNodeState, n int64) RaftNodeState {
	return raftApplyCommitted(advanceCommitIndex(st, n))
}

// AppendEntriesReply core: step down on higher term, raise match-index monotonically, back off
// next-index on rejection (match-idx then carries the follower's last-index hint), commit.
// local
func appendReplyCore(st RaftNodeState, peer int64, replyTerm int64, success bool, matchIdx int64, n int64) RaftNodeState {
	if (replyTerm > raftnodestateTerm(st)) {
		return stepDownIfHigher(st, replyTerm)
	} else if ((!(alEq(raftnodestateRole(st), alSym("leader")))) || (replyTerm < raftnodestateTerm(st))) {
		return st
	} else if alTruthy(success) {
		oldMatch := alMapGetOr(raftnodestateMatchIndex(st), peer, 0)
		newMatch := func() any { if (matchIdx > oldMatch) { return matchIdx }; return oldMatch }()
		capped := func() any { if (newMatch > raftnodestateLastIndex(st)) { return raftnodestateLastIndex(st) }; return newMatch }()
		st1 := raftnodestateWithMatchIndex(
			raftnodestateWithNextIndex(st, alPut(raftnodestateNextIndex(st), peer, alWrap((capped + 1)))),
			alPut(raftnodestateMatchIndex(st), peer, capped),
		)
		if ((capped > oldMatch) && (capped > raftnodestateCommitIndex(st1))) {
			return advanceCommitFrom(st1, n, capped)
		} else {
			return st1
		}
	} else {
		oldNext := alMapGetOr(raftnodestateNextIndex(st), peer, alWrap((raftnodestateLastIndex(st) + 1)))
		floor := alWrap((alMapGetOr(raftnodestateMatchIndex(st), peer, 0) + 1))
		hinted := alWrap((matchIdx + 1))
		dec := func() any { if (hinted < alWrap((oldNext - 1))) { return hinted }; return alWrap((oldNext - 1)) }()
		next := func() any { if (dec > floor) { return dec }; return floor }()
		return raftnodestateWithNextIndex(
			st,
			alPut(raftnodestateNextIndex(st), peer, func() any { if (next > 1) { return next }; return 1 }()),
		)
	}
}

// Handle AppendEntriesReply on a leader and apply any newly committed entries.
func raftHandleAppendReply(st RaftNodeState, peer int64, replyTerm int64, success bool, matchIdx int64, clusterSize int64) RaftNodeState {
	return raftApplyCommitted(appendReplyCore(st, peer, replyTerm, success, matchIdx, clusterSize))
}

// Evaluate InstallSnapshot: enforce term monotonicity and bounds, ignore stale snapshots, and
// retain the log suffix only when the snapshot's last entry matches the local log.
func raftInstallSnapshot(st RaftNodeState, term int64, lastIncludedIndex int64, lastIncludedTerm int64, snapKv map[string]string) struct{ Head RaftNodeState; Tail bool } {
	if ((term < raftnodestateTerm(st)) || (lastIncludedIndex <= 0) || (lastIncludedTerm < 0)) {
		return struct{ Head RaftNodeState; Tail bool }{Head: st, Tail: nil}
	} else {
		st1 := becomeFollower(stepDownIfHigher(st, term))
		if ((lastIncludedIndex <= raftnodestateCommitIndex(st1)) ||
			(lastIncludedIndex <= raftnodestateSnapshotIndex(st1))) {
			return struct{ Head RaftNodeState; Tail bool }{Head: st1, Tail: true}
		} else {
			sameEntry := (raftTermAt(st1, lastIncludedIndex) == lastIncludedTerm)
			newLog := func() any {
				if alTruthy(sameEntry) {
					if (lastIncludedIndex == raftnodestateLastIndex(st1)) {
						return map[any]any{}
					} else {
						return logDropRange(
							raftnodestateLog(st1),
							alWrap((raftnodestateSnapshotIndex(st1) + 1)),
							lastIncludedIndex,
						)
					}
				} else {
					return map[any]any{}
				}
			}()
			lastIndex := func() any { if alTruthy(sameEntry) { return raftnodestateLastIndex(st1) }; return lastIncludedIndex }()
			lastTerm := func() any { if alTruthy(sameEntry) { return raftnodestateLastTerm(st1) }; return lastIncludedTerm }()
			return struct{ Head RaftNodeState; Tail bool }{Head: makeRaftnodestate(
				raftnodestateId(st1),
				raftnodestateTerm(st1),
				alSym("follower"),
				raftnodestateVotedFor(st1),
				newLog,
				lastIndex,
				lastTerm,
				lastIncludedIndex,
				lastIncludedIndex,
				lastIncludedIndex,
				lastIncludedTerm,
				snapKv,
				snapKv,
				raftnodestateNextIndex(st1),
				raftnodestateMatchIndex(st1),
				raftnodestateAlive(st1),
			), Tail: true}
		}
	}
}

// InstallSnapshotReply core: step down on higher term; only a successful install advances
// the peer's match-index and next-index.
// local
func snapshotReplyCore(st RaftNodeState, peer int64, replyTerm int64, success bool, snapIndex int64, n int64) RaftNodeState {
	if (replyTerm > raftnodestateTerm(st)) {
		return stepDownIfHigher(st, replyTerm)
	} else if ((!(alEq(raftnodestateRole(st), alSym("leader")))) ||
		(replyTerm < raftnodestateTerm(st)) ||
		(!alTruthy(success))) {
		return st
	} else {
		oldMatch := alMapGetOr(raftnodestateMatchIndex(st), peer, 0)
		lastIdx := raftnodestateLastIndex(st)
		rawMatch := func() any { if (snapIndex > oldMatch) { return snapIndex }; return oldMatch }()
		capped := func() any { if (rawMatch < lastIdx) { return rawMatch }; return lastIdx }()
		st1 := raftnodestateWithMatchIndex(
			raftnodestateWithNextIndex(st, alPut(raftnodestateNextIndex(st), peer, alWrap((capped + 1)))),
			alPut(raftnodestateMatchIndex(st), peer, capped),
		)
		if ((capped > oldMatch) && (capped > raftnodestateCommitIndex(st1))) {
			return advanceCommitFrom(st1, n, capped)
		} else {
			return st1
		}
	}
}

// Handle InstallSnapshotReply on a leader, ignoring failed installs, and apply commits.
func raftHandleSnapshotReply(st RaftNodeState, peer int64, replyTerm int64, success bool, snapIndex int64, clusterSize int64) RaftNodeState {
	return raftApplyCommitted(snapshotReplyCore(st, peer, replyTerm, success, snapIndex, clusterSize))
}

// Compact applied entries up to last-applied into a snapshot, preserving the unapplied suffix.
// O(1) when all retained entries are compacted, or O(min(prefix, suffix)) otherwise.
func raftCompactLog(st RaftNodeState) RaftNodeState {
	st1 := func() any { if (raftnodestateCommitIndex(st) > raftnodestateLastApplied(st)) { return raftApplyCommitted(st) }; return st }()
	idx := raftnodestateLastApplied(st1)
	snap := raftnodestateSnapshotIndex(st1)
	tm := raftTermAt(st1, idx)
	if ((idx <= snap) || (tm < 0)) {
		return st1
	} else {
		last := raftnodestateLastIndex(st1)
		newLog := func() any {
			if (idx == last) {
				return map[any]any{}
			} else if (alWrap((last - idx)) < alWrap((idx - snap))) {
				return logCopyRange(raftnodestateLog(st1), alWrap((idx + 1)), last, map[any]any{})
			} else {
				return logDropRange(raftnodestateLog(st1), alWrap((snap + 1)), idx)
			}
		}()
		return raftnodestateWithSnapshotKv(
			raftnodestateWithSnapshotTerm(
				raftnodestateWithSnapshotIndex(raftnodestateWithLog(st1, newLog), idx),
				tm,
			),
			raftnodestateKv(st1),
		)
	}
}

// ReadIndex gate (Raft section 6.4): a leader may serve reads only after committing an entry
// from its current term, so its commit-index covers every previously committed write.
func raftReadReady(st RaftNodeState) bool {
	return (alEq(raftnodestateRole(st), alSym("leader")) &&
		(raftTermAt(st, raftnodestateCommitIndex(st)) == raftnodestateTerm(st)))
}

// Build the initial follower state for one replica.
// local
func initialState(id int64) RaftNodeState {
	return makeRaftnodestate(
		id,
		0,
		alSym("follower"),
		nil,
		map[any]any{},
		0,
		0,
		0,
		0,
		0,
		0,
		map[any]any{},
		map[any]any{},
		map[any]any{},
		map[any]any{},
		true,
	)
}

// Send one peer RPC through the transport router.
// local
// !caps: !actors
func rtSend(rt RaftNodeRt, to int64, rpc RaftRpc) bool {
	send(raftnodertRouter(rt), RouterRpc{From: raftnodestateId(raftnodertSt(rt)), To: to, Rpc: rpc})
	return true
}

// Build the AppendEntries (or InstallSnapshot when behind the snapshot) a leader owes a peer.
// local
func replicateRpc(st RaftNodeState, peer int64, round int64) RaftRpc {
	last := raftnodestateLastIndex(st)
	rawNi := alMapGetOr(raftnodestateNextIndex(st), peer, alWrap((last + 1)))
	ni := func() any { if (rawNi > alWrap((last + 1))) { return alWrap((last + 1)) }; return rawNi }()
	snap := raftnodestateSnapshotIndex(st)
	if (ni <= snap) {
		return RpcSnapReq{Term: raftnodestateTerm(st), LastIndex: snap, LastTerm: raftnodestateSnapshotTerm(st), Kv: raftnodestateSnapshotKv(st), Round: round}
	} else {
		prev := alWrap((ni - 1))
		cap_2 := alWrap((prev + maxBatch()))
		hi := func() any { if (cap_2 < last) { return cap_2 }; return last }()
		return RpcAppendReq{Term: raftnodestateTerm(st), PrevIndex: prev, PrevTerm: raftTermAt(st, prev), Entries: logRange(raftnodestateLog(st), ni, hi, nil), LeaderCommit: raftnodestateCommitIndex(st), Round: round}
	}
}

// Send every peer the replication RPC it is owed, sharing a prebuilt RPC for peers at fast-ni.
// local
// !caps: !actors
func broadcastAppendFast(rt RaftNodeRt, peer int64, fastNi int64, fastRpc *RaftRpc) bool {
	st := raftnodertSt(rt)
	if (peer >= raftnodertN(rt)) {
		return true
	} else if (peer == raftnodestateId(st)) {
		return broadcastAppendFast(rt, alWrap((peer + 1)), fastNi, fastRpc)
	} else {
		last := raftnodestateLastIndex(st)
		rawNi := alMapGetOr(raftnodestateNextIndex(st), peer, alWrap((last + 1)))
		ni := func() any { if (rawNi > alWrap((last + 1))) { return alWrap((last + 1)) }; return rawNi }()
		rpc := func() any { if ((!(fastRpc == nil)) && (ni == fastNi)) { return fastRpc }; return replicateRpc(st, peer, raftnodertRound(rt)) }()
		rtSend(rt, peer, rpc)
		return broadcastAppendFast(rt, alWrap((peer + 1)), fastNi, fastRpc)
	}
}

// Send every peer the replication RPC it is owed in the current round, prebuilding the common
// caught-up RPC once (heartbeat or single new entry) to avoid per-peer log-range allocations.
// local
// !caps: !actors
func broadcastAppend(rt RaftNodeRt, peer int64) bool {
	st := raftnodertSt(rt)
	last := raftnodestateLastIndex(st)
	snap := raftnodestateSnapshotIndex(st)
	round := raftnodertRound(rt)
	fastNi := func() any { if (last > snap) { return last }; return alWrap((last + 1)) }()
	fastRpc := func() any {
		if (last > snap) {
			prev := alWrap((last - 1))
			return RpcAppendReq{Term: raftnodestateTerm(st), PrevIndex: prev, PrevTerm: raftTermAt(st, prev), Entries: func() any {
				m := raftnodestateLog(st)
				if alHas(m, last) {
					return []any{alGet(m, last)}
				} else {
					return nil
				}
			}(), LeaderCommit: raftnodestateCommitIndex(st), Round: round}
		} else {
			return RpcAppendReq{Term: raftnodestateTerm(st), PrevIndex: last, PrevTerm: raftnodestateLastTerm(st), Entries: nil, LeaderCommit: raftnodestateCommitIndex(st), Round: round}
		}
	}()
	return broadcastAppendFast(rt, peer, fastNi, fastRpc)
}

// Send RequestVote for the candidate's current term to every peer.
// local
// !caps: !actors
func broadcastVote(rt RaftNodeRt, peer int64) bool {
	st := raftnodertSt(rt)
	if (peer >= raftnodertN(rt)) {
		return true
	} else if (peer == raftnodestateId(st)) {
		return broadcastVote(rt, alWrap((peer + 1)))
	} else {
		rtSend(
			rt,
			peer,
			RpcVoteReq{Term: raftnodestateTerm(st), LastIndex: raftnodestateLastIndex(st), LastTerm: raftnodestateLastTerm(st)},
		)
		return broadcastVote(rt, alWrap((peer + 1)))
	}
}

// Start a new heartbeat/replication round (used by ticks and ReadIndex confirmation).
// local
// !caps: !actors
func leaderRound(rt RaftNodeRt) RaftNodeRt {
	rt1 := raftnodertWithRound(rt, alWrap((raftnodertRound(rt) + 1)))
	broadcastAppend(rt1, 0)
	return rt1
}

// Become leader once a strict majority granted votes: append the no-op and replicate it.
// local
// !caps: !actors
func maybeWin(rt RaftNodeRt) RaftNodeRt {
	st := raftnodertSt(rt)
	n := raftnodertN(rt)
	if (alEq(raftnodestateRole(st), alSym("candidate")) &&
		alTruthy(raftMajority(alLen(raftnodertVotes(rt)), n))) {
		rt1 := raftnodertWithAcked(
			raftnodertWithLeaderHint(raftnodertWithSt(rt, raftBecomeLeader(st, n)), raftnodestateId(st)),
			map[any]any{},
		)
		return leaderRound(rt1)
	} else {
		return rt
	}
}

// Election timeout: increment term, vote for self, and request votes from every peer.
// local
// !caps: !actors
func startElection(rt RaftNodeRt) RaftNodeRt {
	st := raftnodertSt(rt)
	id := raftnodestateId(st)
	st1 := raftnodestateWithVotedFor(
		raftnodestateWithRole(
			raftnodestateWithTerm(st, alWrap((raftnodestateTerm(st) + 1))),
			alSym("candidate"),
		),
		id,
	)
	rt1 := raftnodertWithLeaderHint(
		raftnodertWithVotes(raftnodertWithSt(rt, st1), alPut(map[any]any{}, id, true)),
		-1,
	)
	broadcastVote(rt1, 0)
	return maybeWin(rt1)
}

// Record that a peer acknowledged leadership for a heartbeat round in the current term.
// local
func noteAck(rt RaftNodeRt, peer int64, round int64) RaftNodeRt {
	old := alMapGetOr(raftnodertAcked(rt), peer, 0)
	if (round > old) {
		return raftnodertWithAcked(rt, alPut(raftnodertAcked(rt), peer, round))
	} else {
		return rt
	}
}

// Handle one peer RPC or reply asynchronously, replying through the router where required.
// local
// !caps: !actors
func nodeHandleRpc(rt RaftNodeRt, from int64, rpc RaftRpc) RaftNodeRt {
	st := raftnodertSt(rt)
	cur := raftnodestateTerm(st)
	n := raftnodertN(rt)
	__xar_m := rpc
	if __xar_v, ok := __xar_m.(RpcVoteReq); ok {
		term := __xar_v.Term
		_ = term
		lastIndex := __xar_v.LastIndex
		_ = lastIndex
		lastTerm := __xar_v.LastTerm
		_ = lastTerm
		r := raftRequestVote(st, from, term, lastTerm, lastIndex)
		rtSend(rt, from, RpcVoteResp{Term: raftnodestateTerm(alHead(r)), Granted: alTail(r)})
		rt1 := raftnodertWithSt(rt, alHead(r))
		if alTruthy(alTail(r)) {
			return raftnodertWithIdle(rt1, 0)
		} else {
			return rt1
		}
	}
	if __xar_v, ok := __xar_m.(RpcVoteResp); ok {
		term := __xar_v.Term
		_ = term
		granted := __xar_v.Granted
		_ = granted
		r := raftHandleVoteReply(st, term, granted)
		rt1 := raftnodertWithSt(rt, alHead(r))
		if alTruthy(alTail(r)) {
			return maybeWin(raftnodertWithVotes(rt1, alPut(raftnodertVotes(rt1), from, true)))
		} else {
			return rt1
		}
	}
	if __xar_v, ok := __xar_m.(RpcAppendReq); ok {
		term := __xar_v.Term
		_ = term
		prevIndex := __xar_v.PrevIndex
		_ = prevIndex
		prevTerm := __xar_v.PrevTerm
		_ = prevTerm
		entries := __xar_v.Entries
		_ = entries
		leaderCommit := __xar_v.LeaderCommit
		_ = leaderCommit
		round := __xar_v.Round
		_ = round
		r := raftAppendEntries(st, term, prevIndex, prevTerm, entries, leaderCommit)
		st1 := alHead(r)
		ok := alTail(r)
		matchIdx := func() any { if alTruthy(ok) { return alWrap((prevIndex + alLen(entries))) }; return raftnodestateLastIndex(st1) }()
		rt1 := raftnodertWithSt(rt, st1)
		rtSend(
			rt,
			from,
			RpcAppendResp{Term: raftnodestateTerm(st1), Success: ok, MatchIdx: matchIdx, Round: round},
		)
		if (term >= cur) {
			return raftnodertWithIdle(raftnodertWithLeaderHint(rt1, from), 0)
		} else {
			return rt1
		}
	}
	if __xar_v, ok := __xar_m.(RpcAppendResp); ok {
		term := __xar_v.Term
		_ = term
		success := __xar_v.Success
		_ = success
		matchIdx := __xar_v.MatchIdx
		_ = matchIdx
		round := __xar_v.Round
		_ = round
		st1 := appendReplyCore(st, from, term, success, matchIdx, n)
		rt1 := raftnodertWithSt(rt, st1)
		current := ((term == cur) && alEq(raftnodestateRole(st1), alSym("leader")))
		if (!alTruthy(current)) {
			return rt1
		} else {
			rt2 := noteAck(rt1, from, round)
			if ((!alTruthy(success)) ||
				(alMapGetOr(raftnodestateMatchIndex(st1), from, 0) < raftnodestateLastIndex(st1))) {
				rtSend(rt2, from, replicateRpc(st1, from, raftnodertRound(rt2)))
			} else {
				_ = true
			}
			return rt2
		}
	}
	if __xar_v, ok := __xar_m.(RpcSnapReq); ok {
		term := __xar_v.Term
		_ = term
		lastIndex := __xar_v.LastIndex
		_ = lastIndex
		lastTerm := __xar_v.LastTerm
		_ = lastTerm
		kv := __xar_v.Kv
		_ = kv
		round := __xar_v.Round
		_ = round
		r := raftInstallSnapshot(st, term, lastIndex, lastTerm, kv)
		st1 := alHead(r)
		rt1 := raftnodertWithSt(rt, st1)
		rtSend(
			rt,
			from,
			RpcSnapResp{Term: raftnodestateTerm(st1), Success: alTail(r), LastIndex: lastIndex, Round: round},
		)
		if (term >= cur) {
			return raftnodertWithIdle(raftnodertWithLeaderHint(rt1, from), 0)
		} else {
			return rt1
		}
	}
	if __xar_v, ok := __xar_m.(RpcSnapResp); ok {
		term := __xar_v.Term
		_ = term
		success := __xar_v.Success
		_ = success
		lastIndex := __xar_v.LastIndex
		_ = lastIndex
		round := __xar_v.Round
		_ = round
		st1 := snapshotReplyCore(st, from, term, success, lastIndex, n)
		rt1 := raftnodertWithSt(rt, st1)
		current := ((term == cur) && alEq(raftnodestateRole(st1), alSym("leader")))
		if (!alTruthy(current)) {
			return rt1
		} else {
			rt2 := noteAck(rt1, from, round)
			if (alMapGetOr(raftnodestateMatchIndex(st1), from, 0) < raftnodestateLastIndex(st1)) {
				rtSend(rt2, from, replicateRpc(st1, from, raftnodertRound(rt2)))
			} else {
				_ = true
			}
			return rt2
		}
	}
	panic("non-exhaustive")
}

// Accept a client write or ReadIndex read on the leader, or redirect with the leader hint.
// local
// !caps: !actors
func nodeHandleClient(rt RaftNodeRt, replyTo AlPid[RaftReplyMsg], ref int64, req RaftClientReq) RaftNodeRt {
	st := raftnodertSt(rt)
	if (!(alEq(raftnodestateRole(st), alSym("leader")))) {
		send(replyTo, RaftReply{Ref: ref, Res: ResNotLeader{Hint: raftnodertLeaderHint(rt)}})
		return rt
	} else {
		__xar_m := req
		if __xar_v, ok := __xar_m.(ClientWrite); ok {
			cmd := __xar_v.Cmd
			_ = cmd
			st1 := raftClientAppend(st, cmd)
			idx := raftnodestateLastIndex(st1)
			pw := makeRaftpendwrite(raftnodestateTerm(st1), replyTo, ref)
			rt1 := raftnodertWithPendW(raftnodertWithSt(rt, st1), alPut(raftnodertPendW(rt), idx, pw))
			broadcastAppend(rt1, 0)
			return rt1
		}
		if __xar_v, ok := __xar_m.(ClientRead); ok {
			key := __xar_v.Key
			_ = key
			round := alWrap((raftnodertRound(rt) + 1))
			pr := makeRaftpendread(round, replyTo, ref, key)
			return leaderRound(raftnodertWithPendR(rt, alCons(pr, raftnodertPendR(rt))))
		}
		panic("non-exhaustive")
	}
}

// Reply to pending writes whose indices were just applied, confirming only entries whose
// committed term matches the term in which the client's command was appended.
// local
// !caps: !actors
func answerWrites(rt RaftNodeRt, results []struct{ Head int64; Tail bool }) RaftNodeRt {
	if (results == nil) {
		return rt
	} else {
		idx := alHead(alHead(results))
		ok := alTail(alHead(results))
		pend := raftnodertPendW(rt)
		if (!(alHas(pend, idx))) {
			return answerWrites(rt, alTail(results))
		} else {
			pw := alGet(pend, idx)
			send(
				raftpendwriteReplyTo(pw),
				RaftReply{Ref: raftpendwriteRef(pw), Res: ResBool{Ok: alAnd(ok, func() any { return (raftTermAt(raftnodertSt(rt), idx) == raftpendwriteTerm(pw)) })}},
			)
			return answerWrites(raftnodertWithPendW(rt, alDel(pend, idx)), alTail(results))
		}
	}
}

// Report every pending write in keys as not acknowledged (leadership lost or replica crashed).
// local
// !caps: !actors
func failWrites(keys []int64, pend map[int64]RaftPendWrite) bool {
	if (keys == nil) {
		return true
	} else {
		pw := pend[alHead(keys)]
		send(raftpendwriteReplyTo(pw), RaftReply{Ref: raftpendwriteRef(pw), Res: ResBool{Ok: nil}})
		return failWrites(alTail(keys), pend)
	}
}

// Report every pending read as unavailable after leadership loss.
// local
// !caps: !actors
func failReads(reads []RaftPendRead) bool {
	if (reads == nil) {
		return true
	} else {
		pr := alHead(reads)
		send(raftpendreadReplyTo(pr), RaftReply{Ref: raftpendreadRef(pr), Res: ResVal{Val: nil}})
		return failReads(alTail(reads))
	}
}

// Count replicas (self included) that acknowledged a heartbeat round at least round.
// local
func countAcked(id int64, n int64, selfId int64, acked map[int64]int64, round int64, acc int64) int64 {
	if (id >= n) {
		return acc
	} else {
		return countAcked(
			alWrap((id + 1)),
			n,
			selfId,
			acked,
			round,
			func() any { if ((id == selfId) || (alMapGetOr(acked, id, 0) >= round)) { return alWrap((acc + 1)) }; return acc }(),
		)
	}
}

// Serve every pending read whose heartbeat round reached a quorum once the ReadIndex gate holds.
// local
// !caps: !actors
func answerReads(rt RaftNodeRt, reads []RaftPendRead, keep []RaftPendRead) RaftNodeRt {
	if (reads == nil) {
		return raftnodertWithPendR(rt, keep)
	} else {
		pr := alHead(reads)
		st := raftnodertSt(rt)
		ready := alAnd(
			raftReadReady(st),
			func() any {
				return raftMajority(
					countAcked(
						0,
						raftnodertN(rt),
						raftnodestateId(st),
						raftnodertAcked(rt),
						raftpendreadRound(pr),
						0,
					),
					raftnodertN(rt),
				)
			},
		)
		if alTruthy(ready) {
			kv := raftnodestateKv(st)
			key := raftpendreadKey(pr)
			send(
				raftpendreadReplyTo(pr),
				RaftReply{Ref: raftpendreadRef(pr), Res: ResVal{Val: func() any { if alHas(kv, key) { return alGet(kv, key) }; return nil }()}},
			)
			return answerReads(rt, alTail(reads), keep)
		} else {
			return answerReads(rt, alTail(reads), alCons(pr, keep))
		}
	}
}

// Announce a term or role change to the router's discovery table.
// local
// !caps: !actors
func announce(rt RaftNodeRt) bool {
	st := raftnodertSt(rt)
	send(
		raftnodertRouter(rt),
		RouterRole{Id: raftnodestateId(st), Term: raftnodestateTerm(st), Role: raftnodestateRole(st)},
	)
	return true
}

// After each event: commit (for 1-node clusters), apply newly committed entries, answer or fail
// pending client calls, auto-compact, and announce term/role changes.
// local
// !caps: !actors
func nodeProgress(old RaftNodeState, rt RaftNodeRt) RaftNodeRt {
	st0 := raftnodertSt(rt)
	st := func() any { if (raftnodertN(rt) == 1) { return advanceCommitIndex(st0, 1) }; return st0 }()
	rt1 := func() any {
		if (raftnodestateCommitIndex(st) > raftnodestateLastApplied(st)) {
			ap := applyCollect(st, nil)
			return answerWrites(raftnodertWithSt(rt, alHead(ap)), alTail(ap))
		} else if alEq(st, st0) {
			return rt
		} else {
			return raftnodertWithSt(rt, st)
		}
	}()
	leader := alEq(raftnodestateRole(raftnodertSt(rt1)), alSym("leader"))
	rt2 := func() any {
		if alTruthy(leader) {
			if (raftnodertPendR(rt1) == nil) {
				return rt1
			} else {
				return answerReads(rt1, raftnodertPendR(rt1), nil)
			}
		} else if ((alLen(raftnodertPendW(rt1)) == 0) && (raftnodertPendR(rt1) == nil)) {
			return rt1
		} else {
			failWrites(mapKeys(raftnodertPendW(rt1)), raftnodertPendW(rt1))
			failReads(raftnodertPendR(rt1))
			return raftnodertWithPendR(raftnodertWithPendW(rt1, map[any]any{}), nil)
		}
	}()
	st2 := raftnodertSt(rt2)
	rt3 := func() any { if (alWrap((raftnodestateLastApplied(st2) - raftnodestateSnapshotIndex(st2))) >= compactThreshold()) { return raftnodertWithSt(rt2, raftCompactLog(st2)) }; return rt2 }()
	if ((!(raftnodestateTerm(old) == raftnodestateTerm(st2))) ||
		(!(alEq(raftnodestateRole(old), raftnodestateRole(st2))))) {
		announce(rt3)
	} else {
		_ = true
	}
	return rt3
}

// Crash: drop volatile leader/candidate state and pending calls while keeping persistent state.
// local
// !caps: !actors
func nodeCrash(rt RaftNodeRt) RaftNodeRt {
	st := raftnodertSt(rt)
	st1 := raftnodestateWithAlive(raftnodestateWithRole(st, alSym("follower")), nil)
	rt1 := raftnodertWithDown(
		raftnodertWithPendR(
			raftnodertWithPendW(
				raftnodertWithVotes(raftnodertWithSt(rt, st1), map[any]any{}),
				map[any]any{},
			),
			nil,
		),
		true,
	)
	announce(rt1)
	return rt1
}

// Restart: recover term, vote, log and snapshot; rebuild kv from the snapshot and relearn commits.
// local
// !caps: !actors
func nodeRestart(rt RaftNodeRt) RaftNodeRt {
	st := raftnodertSt(rt)
	snap := raftnodestateSnapshotIndex(st)
	st1 := makeRaftnodestate(
		raftnodestateId(st),
		raftnodestateTerm(st),
		alSym("follower"),
		raftnodestateVotedFor(st),
		raftnodestateLog(st),
		raftnodestateLastIndex(st),
		raftnodestateLastTerm(st),
		snap,
		snap,
		snap,
		raftnodestateSnapshotTerm(st),
		raftnodestateSnapshotKv(st),
		raftnodestateSnapshotKv(st),
		map[any]any{},
		map[any]any{},
		true,
	)
	rt1 := raftnodertWithIdle(
		raftnodertWithLeaderHint(
			raftnodertWithAcked(raftnodertWithDown(raftnodertWithSt(rt, st1), nil), map[any]any{}),
			-1,
		),
		0,
	)
	announce(rt1)
	return rt1
}

// Logical clock tick: leaders heartbeat; followers and candidates count ticks without leader
// contact and start an election once the staggered timeout elapses.
// local
// !caps: !actors
func nodeTick(rt RaftNodeRt) RaftNodeRt {
	st := raftnodertSt(rt)
	idle := alWrap((raftnodertIdle(rt) + 1))
	__xar_case_k := raftnodestateRole(st)
	switch __xar_case_k {
	case alSym("leader"):
		return leaderRound(rt)
	case alSym("follower"), alSym("candidate"):
		if (idle >= electionTicks(st, raftnodertN(rt))) {
			return startElection(raftnodertWithIdle(rt, 0))
		} else {
			return raftnodertWithIdle(rt, idle)
		}
	default:
		panic("non-exhaustive")
	}
}

// Stop the private ticker actor, if one was started.
// local
// !caps: !actors
func stopTicker(rt RaftNodeRt) AlSym {
	tk := raftnodertTicker(rt)
	if (tk == nil) {
		return alSym("stopped")
	} else {
		send(tk, TickStop{})
		return alSym("stopped")
	}
}

// Private ticker actor: sends one NodeTick per period until told to stop.
// local
// !caps: !actors
func tickLoop(node AlPid[RaftNodeMsg]) AlSym {
	__xar_msg := alRecvTimeout(tickMs()) // recv-match
	if __xar_msg == nil {
		send(node, NodeTick{})
		return tickLoop(node)
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if _, ok := __xar_m.(TickStop); ok {
			return alSym("stopped")
		}
		panic("non-exhaustive")
	}
}

// Crashed replica loop: no timers; drops RPCs and client calls until restarted or stopped.
// local
// !caps: !actors
func nodeDownLoop(rt RaftNodeRt) AlSym {
	__xar_msg := alRecv() // recv-match
	if _, ok := __xar_msg.(NodeRestart); ok {
		return nodeLoop(nodeRestart(rt))
	}
	if __xar_v, ok := __xar_msg.(NodeInspect); ok {
		replyTo := __xar_v.ReplyTo
		_ = replyTo
		ref := __xar_v.Ref
		_ = ref
		send(replyTo, RaftReply{Ref: ref, Res: ResState{St: raftnodertSt(rt)}})
		return nodeDownLoop(rt)
	}
	if __xar_v, ok := __xar_msg.(NodeCompact); ok {
		replyTo := __xar_v.ReplyTo
		_ = replyTo
		ref := __xar_v.Ref
		_ = ref
		send(replyTo, RaftReply{Ref: ref, Res: ResBool{Ok: nil}})
		return nodeDownLoop(rt)
	}
	if _, ok := __xar_msg.(NodeRpc); ok {
		return nodeDownLoop(rt)
	}
	if _, ok := __xar_msg.(NodeClient); ok {
		return nodeDownLoop(rt)
	}
	if _, ok := __xar_msg.(NodeTick); ok {
		return nodeDownLoop(rt)
	}
	if _, ok := __xar_msg.(NodeCrash); ok {
		return nodeDownLoop(rt)
	}
	if _, ok := __xar_msg.(NodeStop); ok {
		return stopTicker(rt)
	}
	panic("non-exhaustive")
}

// Autonomous replica actor loop handling RPCs, client calls, timers, and fault injection.
// local
// !caps: !actors
func nodeLoop(rt RaftNodeRt) AlSym {
	old := raftnodertSt(rt)
	__xar_msg := alRecv() // recv-match
	if __xar_v, ok := __xar_msg.(NodeRpc); ok {
		from := __xar_v.From
		_ = from
		rpc := __xar_v.Rpc
		_ = rpc
		return nodeLoop(nodeProgress(old, nodeHandleRpc(rt, from, rpc)))
	}
	if __xar_v, ok := __xar_msg.(NodeClient); ok {
		replyTo := __xar_v.ReplyTo
		_ = replyTo
		ref := __xar_v.Ref
		_ = ref
		req := __xar_v.Req
		_ = req
		return nodeLoop(nodeProgress(old, nodeHandleClient(rt, replyTo, ref, req)))
	}
	if __xar_v, ok := __xar_msg.(NodeInspect); ok {
		replyTo := __xar_v.ReplyTo
		_ = replyTo
		ref := __xar_v.Ref
		_ = ref
		send(replyTo, RaftReply{Ref: ref, Res: ResState{St: raftnodertSt(rt)}})
		return nodeLoop(rt)
	}
	if __xar_v, ok := __xar_msg.(NodeCompact); ok {
		replyTo := __xar_v.ReplyTo
		_ = replyTo
		ref := __xar_v.Ref
		_ = ref
		st1 := raftCompactLog(raftnodertSt(rt))
		send(replyTo, RaftReply{Ref: ref, Res: ResBool{Ok: (raftnodestateSnapshotIndex(st1) > 0)}})
		return nodeLoop(raftnodertWithSt(rt, st1))
	}
	if _, ok := __xar_msg.(NodeCrash); ok {
		return nodeDownLoop(nodeCrash(rt))
	}
	if _, ok := __xar_msg.(NodeRestart); ok {
		return nodeLoop(rt)
	}
	if _, ok := __xar_msg.(NodeTick); ok {
		return nodeLoop(nodeProgress(old, nodeTick(rt)))
	}
	if _, ok := __xar_msg.(NodeStop); ok {
		return stopTicker(rt)
	}
	panic("non-exhaustive")
}

// Replica actor entry: start the private ticker, then run the event loop (no idle :after timers).
// local
// !caps: !actors
func nodeStart(rt RaftNodeRt) AlSym {
	return nodeLoop(raftnodertWithTicker(rt, spawn(tickLoop, []any{self()})))
}

// Spawn every replica actor bound to the router and return the id -> pid map.
// local
// !caps: !actors
func spawnNodes(id int64, n int64, router AlPid[RaftRouterMsg], nodes map[int64]AlPid[RaftNodeMsg]) map[int64]AlPid[RaftNodeMsg] {
	if (id >= n) {
		return nodes
	} else {
		rt := makeRaftnodert(
			initialState(id),
			n,
			router,
			map[any]any{},
			-1,
			0,
			map[any]any{},
			map[any]any{},
			nil,
			nil,
			0,
			nil,
		)
		p := spawn(nodeStart, []any{rt})
		return spawnNodes(alWrap((id + 1)), n, router, alPut(nodes, id, p))
	}
}

// Return the partition label of one node id (default 0).
// local
func nodeGroup(groups map[int64]int64, id int64) int64 {
	return alNarrow[int64](alMapGetOr(groups, id, 0))
}

// Return true when a node id is in range and currently alive.
// local
func routerAliveP(rs RaftRouterSt, id int64) bool {
	return ((id >= 0) && (id < raftrouterstN(rs)) && alTruthy(alMapGetOr(raftrouterstAlive(rs), id, nil)))
}

// Return true when two live nodes share a partition component.
// local
func routerLinkP(rs RaftRouterSt, a int64, b int64) bool {
	return (alTruthy(routerAliveP(rs, a)) &&
		alTruthy(routerAliveP(rs, b)) &&
		(nodeGroup(raftrouterstGroups(rs), a) == nodeGroup(raftrouterstGroups(rs), b)))
}

// Count live nodes carrying one partition label.
// local
func liveInGroup(rs RaftRouterSt, id int64, group int64, acc int64) int64 {
	if (id >= raftrouterstN(rs)) {
		return acc
	} else {
		return liveInGroup(
			rs,
			alWrap((id + 1)),
			group,
			func() any { if (alTruthy(routerAliveP(rs, id)) && (nodeGroup(raftrouterstGroups(rs), id) == group)) { return alWrap((acc + 1)) }; return acc }(),
		)
	}
}

// Discovery: the highest-term live self-announced leader whose component holds a majority.
// local
func routerBestLeader(rs RaftRouterSt, id int64, best int64, bestTerm int64) int64 {
	if (id >= raftrouterstN(rs)) {
		return best
	} else {
		term := alMapGetOr(raftrouterstTerms(rs), id, 0)
		if (alTruthy(routerAliveP(rs, id)) &&
			alEq(alMapGetOr(raftrouterstRoles(rs), id, alSym("follower")), alSym("leader")) &&
			alTruthy(raftMajority(liveInGroup(rs, 0, nodeGroup(raftrouterstGroups(rs), id), 0), raftrouterstN(rs))) &&
			(term > bestTerm)) {
			return routerBestLeader(rs, alWrap((id + 1)), id, term)
		} else {
			return routerBestLeader(rs, alWrap((id + 1)), best, bestTerm)
		}
	}
}

// Recompute and cache the discovered majority-backed leader id after topology/role changes.
// local
func routerRefreshLeader(rs RaftRouterSt) RaftRouterSt {
	return raftrouterstWithCachedLeader(rs, routerBestLeader(rs, 0, -1, -1))
}

// Deliver one RPC to a node when the link is currently up.
// local
// !caps: !actors
func routerDeliver(rs RaftRouterSt, from int64, to int64, rpc RaftRpc) bool {
	if alTruthy(routerLinkP(rs, from, to)) {
		send(alGet(raftrouterstNodes(rs), to), NodeRpc{From: from, Rpc: rpc})
		return true
	} else {
		panic("non-exhaustive")
	}
}

// Return true when a chaos period is enabled and divides the message counter.
// local
func chaosHit(every int64, counter int64) bool {
	return ((every > 0) && (alMod(counter, every) == 0))
}

// Release a message held back for reordering (it is now delivered after a later message).
// local
// !caps: !actors
func releaseHeld(rs RaftRouterSt) RaftRouterSt {
	held := raftrouterstHeld(rs)
	if (held == nil) {
		return rs
	} else {
		routerDeliver(rs, raftrouterstHeldFrom(rs), raftrouterstHeldTo(rs), held)
		return raftrouterstWithHeld(rs, nil)
	}
}

// Forward one peer RPC, applying partitions, liveness, and deterministic drop/dup/reorder chaos.
// Fast-paths the common zero-chaos case without modulo arithmetic or HAMT stat updates.
// local
// !caps: !actors
func routerForward(rs RaftRouterSt, from int64, to int64, rpc RaftRpc) RaftRouterSt {
	if (!(alTruthy(routerLinkP(rs, from, to)))) {
		return raftrouterstWithStatDrop(rs, alWrap((raftrouterstStatDrop(rs) + 1)))
	} else if ((raftrouterstDropEvery(rs) == 0) &&
		(raftrouterstDupEvery(rs) == 0) &&
		(raftrouterstReorderEvery(rs) == 0) &&
		(raftrouterstHeld(rs) == nil)) {
		send(alGet(raftrouterstNodes(rs), to), NodeRpc{From: from, Rpc: rpc})
		return raftrouterstWithStatFwd(
			raftrouterstWithCounter(rs, alWrap((raftrouterstCounter(rs) + 1))),
			alWrap((raftrouterstStatFwd(rs) + 1)),
		)
	} else {
		c := alWrap((raftrouterstCounter(rs) + 1))
		rs1 := raftrouterstWithCounter(rs, c)
		if alTruthy(chaosHit(raftrouterstDropEvery(rs1), c)) {
			return raftrouterstWithStatDrop(rs1, alWrap((raftrouterstStatDrop(rs1) + 1)))
		} else if alTruthy(chaosHit(raftrouterstDupEvery(rs1), c)) {
			routerDeliver(rs1, from, to, rpc)
			routerDeliver(rs1, from, to, rpc)
			return releaseHeld(
				raftrouterstWithStatDup(
					raftrouterstWithStatFwd(rs1, alWrap((raftrouterstStatFwd(rs1) + 1))),
					alWrap((raftrouterstStatDup(rs1) + 1)),
				),
			)
		} else if (alTruthy(chaosHit(raftrouterstReorderEvery(rs1), c)) && (raftrouterstHeld(rs1) == nil)) {
			return setSt(
				rs1,
				raftrouterstWithStatReord(alWrap((raftrouterstStatReord(rs1) + 1))),
				raftrouterstWithHeldFrom(from),
				raftrouterstWithHeldTo(to),
				raftrouterstWithHeld(rpc),
			)
		} else {
			routerDeliver(rs1, from, to, rpc)
			return releaseHeld(raftrouterstWithStatFwd(rs1, alWrap((raftrouterstStatFwd(rs1) + 1))))
		}
	}
}

// Replace each listed in-range node's partition label.
// local
func labelGroup(ids []int64, label int64, groups map[int64]int64, n int64) map[int64]int64 {
	if (ids == nil) {
		return groups
	} else {
		id := alHead(ids)
		return labelGroup(
			alTail(ids),
			label,
			func() any { if ((id >= 0) && (id < n)) { return alPut(groups, id, label) }; return groups }(),
			n,
		)
	}
}

// Set every node's partition label to one value.
// local
func fillGroups(id int64, n int64, label int64, groups map[int64]int64) map[int64]int64 {
	if (id >= n) {
		return groups
	} else {
		return fillGroups(alWrap((id + 1)), n, label, alPut(groups, id, label))
	}
}

// Stop every replica actor in an id list.
// local
// !caps: !actors
func stopNodes(ids []int64, nodes map[int64]AlPid[RaftNodeMsg]) bool {
	if (ids == nil) {
		return true
	} else {
		send(nodes[alHead(ids)], NodeStop{})
		return stopNodes(alTail(ids), nodes)
	}
}

// Forward a request to a node actor, or reply with the fallback result when it is absent.
// local
// !caps: !actors
func routerToNode(rs RaftRouterSt, id int64, msg RaftNodeMsg, replyTo AlPid[RaftReplyMsg], ref int64, fallback RaftResult) bool {
	if ((id >= 0) && (id < raftrouterstN(rs)) && alHas(raftrouterstNodes(rs), id)) {
		send(alGet(raftrouterstNodes(rs), id), msg)
	} else {
		send(replyTo, RaftReply{Ref: ref, Res: fallback})
	}
	return true
}

// Transport router loop: blocks without timers, forwarding peer RPCs and serving controls.
// local
// !caps: !actors
func routerLoop(rs RaftRouterSt) AlSym {
	__xar_msg := alRecv() // recv-match
	if __xar_v, ok := __xar_msg.(RouterRpc); ok {
		from := __xar_v.From
		_ = from
		to := __xar_v.To
		_ = to
		rpc := __xar_v.Rpc
		_ = rpc
		return routerLoop(routerForward(rs, from, to, rpc))
	}
	if __xar_v, ok := __xar_msg.(RouterRole); ok {
		id := __xar_v.Id
		_ = id
		term := __xar_v.Term
		_ = term
		role := __xar_v.Role
		_ = role
		return routerLoop(
			routerRefreshLeader(
				raftrouterstWithRoles(
					raftrouterstWithTerms(rs, alPut(raftrouterstTerms(rs), id, term)),
					alPut(raftrouterstRoles(rs), id, role),
				),
			),
		)
	}
	if __xar_v, ok := __xar_msg.(RouterAttach); ok {
		nodes := __xar_v.Nodes
		_ = nodes
		return routerLoop(raftrouterstWithNodes(rs, nodes))
	}
	if __xar_v, ok := __xar_msg.(RouterNewRef); ok {
		replyTo := __xar_v.ReplyTo
		_ = replyTo
		send(replyTo, RaftRefReply{Ref: raftrouterstNextRef(rs)})
		return routerLoop(raftrouterstWithNextRef(rs, alWrap((raftrouterstNextRef(rs) + 1))))
	}
	if __xar_v, ok := __xar_msg.(RouterClient); ok {
		replyTo := __xar_v.ReplyTo
		_ = replyTo
		ref := __xar_v.Ref
		_ = ref
		target := __xar_v.Target
		_ = target
		req := __xar_v.Req
		_ = req
		tgt := func() any { if (target >= 0) { return target }; return raftrouterstCachedLeader(rs) }()
		if alTruthy(routerAliveP(rs, tgt)) {
			routerToNode(
				rs,
				tgt,
				NodeClient{ReplyTo: replyTo, Ref: ref, Req: req},
				replyTo,
				ref,
				ResNotLeader{Hint: -1},
			)
		} else {
			send(replyTo, RaftReply{Ref: ref, Res: ResNotLeader{Hint: -1}})
			_ = true
		}
		return routerLoop(rs)
	}
	if __xar_v, ok := __xar_msg.(RouterInspect); ok {
		replyTo := __xar_v.ReplyTo
		_ = replyTo
		ref := __xar_v.Ref
		_ = ref
		id := __xar_v.Id
		_ = id
		routerToNode(rs, id, NodeInspect{ReplyTo: replyTo, Ref: ref}, replyTo, ref, ResState{St: nil})
		return routerLoop(rs)
	}
	if __xar_v, ok := __xar_msg.(RouterLeader); ok {
		replyTo := __xar_v.ReplyTo
		_ = replyTo
		ref := __xar_v.Ref
		_ = ref
		send(replyTo, RaftReply{Ref: ref, Res: ResLeader{LeaderId: raftrouterstCachedLeader(rs)}})
		return routerLoop(rs)
	}
	if __xar_v, ok := __xar_msg.(RouterPartition); ok {
		replyTo := __xar_v.ReplyTo
		_ = replyTo
		ref := __xar_v.Ref
		_ = ref
		a := __xar_v.GroupA
		_ = a
		b := __xar_v.GroupB
		_ = b
		n := raftrouterstN(rs)
		g := labelGroup(b, 1, labelGroup(a, 0, fillGroups(0, n, 2, map[any]any{}), n), n)
		send(replyTo, RaftReply{Ref: ref, Res: ResBool{Ok: true}})
		return routerLoop(routerRefreshLeader(raftrouterstWithGroups(rs, g)))
	}
	if __xar_v, ok := __xar_msg.(RouterHeal); ok {
		replyTo := __xar_v.ReplyTo
		_ = replyTo
		ref := __xar_v.Ref
		_ = ref
		send(replyTo, RaftReply{Ref: ref, Res: ResBool{Ok: true}})
		return routerLoop(routerRefreshLeader(raftrouterstWithGroups(rs, fillGroups(0, raftrouterstN(rs), 0, map[any]any{}))))
	}
	if __xar_v, ok := __xar_msg.(RouterAlive); ok {
		replyTo := __xar_v.ReplyTo
		_ = replyTo
		ref := __xar_v.Ref
		_ = ref
		id := __xar_v.Id
		_ = id
		alive := __xar_v.Alive
		_ = alive
		if ((id >= 0) && (id < raftrouterstN(rs)) && alHas(raftrouterstNodes(rs), id)) {
			send(
				alGet(raftrouterstNodes(rs), id),
				func() any { if alTruthy(alive) { return NodeRestart{} }; return NodeCrash{} }(),
			)
			send(replyTo, RaftReply{Ref: ref, Res: ResBool{Ok: true}})
			return routerLoop(routerRefreshLeader(raftrouterstWithAlive(rs, alPut(raftrouterstAlive(rs), id, alive))))
		} else {
			send(replyTo, RaftReply{Ref: ref, Res: ResBool{Ok: nil}})
			return routerLoop(rs)
		}
	}
	if __xar_v, ok := __xar_msg.(RouterSnapshot); ok {
		replyTo := __xar_v.ReplyTo
		_ = replyTo
		ref := __xar_v.Ref
		_ = ref
		lid := raftrouterstCachedLeader(rs)
		routerToNode(rs, lid, NodeCompact{ReplyTo: replyTo, Ref: ref}, replyTo, ref, ResBool{Ok: nil})
		return routerLoop(rs)
	}
	if __xar_v, ok := __xar_msg.(RouterChaos); ok {
		replyTo := __xar_v.ReplyTo
		_ = replyTo
		ref := __xar_v.Ref
		_ = ref
		dropEvery := __xar_v.DropEvery
		_ = dropEvery
		dupEvery := __xar_v.DupEvery
		_ = dupEvery
		reorderEvery := __xar_v.ReorderEvery
		_ = reorderEvery
		rs1 := setSt(
			rs,
			raftrouterstWithDropEvery(dropEvery),
			raftrouterstWithDupEvery(dupEvery),
			raftrouterstWithReorderEvery(reorderEvery),
		)
		rs2 := func() any { if (reorderEvery > 0) { return rs1 }; return releaseHeld(rs1) }()
		send(replyTo, RaftReply{Ref: ref, Res: ResBool{Ok: true}})
		return routerLoop(rs2)
	}
	if __xar_v, ok := __xar_msg.(RouterStats); ok {
		replyTo := __xar_v.ReplyTo
		_ = replyTo
		ref := __xar_v.Ref
		_ = ref
		send(
			replyTo,
			RaftReply{Ref: ref, Res: ResStats{Forwarded: raftrouterstStatFwd(rs), Dropped: raftrouterstStatDrop(rs), Duplicated: raftrouterstStatDup(rs), Reordered: raftrouterstStatReord(rs)}},
		)
		return routerLoop(rs)
	}
	if __xar_v, ok := __xar_msg.(RouterStop); ok {
		replyTo := __xar_v.ReplyTo
		_ = replyTo
		ref := __xar_v.Ref
		_ = ref
		stopNodes(mapKeys(raftrouterstNodes(rs)), raftrouterstNodes(rs))
		send(replyTo, RaftReply{Ref: ref, Res: ResBool{Ok: true}})
		return alSym("stopped")
	}
	panic("non-exhaustive")
}

// Build the initial router state with every node alive in one component.
// local
func initialRouterSt(n int64) RaftRouterSt {
	return makeRaftrouterst(
		n,
		map[any]any{},
		fillGroups(0, n, 0, map[any]any{}),
		aliveAll(0, n, map[any]any{}),
		map[any]any{},
		map[any]any{},
		-1,
		1,
		0,
		0,
		0,
		0,
		-1,
		-1,
		nil,
		0,
		0,
		0,
		0,
	)
}

// Mark node ids [id, n) alive.
// local
func aliveAll(id int64, n int64, acc map[int64]bool) map[int64]bool {
	if (id >= n) {
		return acc
	} else {
		return aliveAll(alWrap((id + 1)), n, alPut(acc, id, true))
	}
}

// Allocate a fresh cluster-unique request reference (-1 when the router is unreachable).
// A late RaftRefReply from an earlier timed-out allocation is still unique, so it is safe to use.
// local
// !caps: !actors
func newRef(cluster RaftCluster) int64 {
	send(raftclusterRouter(cluster), RouterNewRef{ReplyTo: self()})
	__xar_msg := alRecvTimeout(2000) // recv-match
	if __xar_msg == nil {
		return -1
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(RaftRefReply); ok {
			r := __xar_v.Ref
			_ = r
			return r
		}
		panic("non-exhaustive")
	}
}

// Discard queued replies to older (timed-out) requests so they never answer a later call.
// local
// !caps: !actors
func drainStale(ref int64) bool {
	__xar_msg := alRecvTimeout(0) // recv-match
	if __xar_msg == nil {
		return true
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(RaftReply); ok {
			r := __xar_v.Ref
			_ = r
			if (r < ref) {
				return drainStale(ref)
			}
		}
		panic("non-exhaustive")
	}
}

// Wait at most timeout-ms for the reply carrying exactly ref; nil on timeout.
// local
// !caps: !actors
func awaitReply(ref int64, timeoutMs int64) *RaftResult {
	ms := func() any { if (timeoutMs > 0) { return timeoutMs }; return 0 }()
	__xar_msg := alRecvTimeout(ms) // recv-match
	if __xar_msg == nil {
		return nil
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(RaftReply); ok {
			r := __xar_v.Ref
			_ = r
			res := __xar_v.Res
			_ = res
			if (r == ref) {
				return res
			}
		}
		panic("non-exhaustive")
	}
}

// Send one correlated control request to the router and await its typed result.
// local
// !caps: !actors
func routerCall(cluster RaftCluster, ref int64, msg RaftRouterMsg, timeoutMs int64) *RaftResult {
	if (ref < 0) {
		return nil
	} else {
		drainStale(ref)
		send(raftclusterRouter(cluster), msg)
		return awaitReply(ref, timeoutMs)
	}
}

// Sleep for ms milliseconds without consuming any mailbox message.
// local
// !caps: !actors
func sleepMs(ms int64) bool {
	__xar_msg := alRecvTimeout(ms) // recv-match
	if __xar_msg == nil {
		return true
	} else {
		panic("non-exhaustive")
	}
}

// Route one client request (target -1 = discovered leader) with a strict per-attempt deadline;
// untargeted calls retry redirects while budget remains.
// local
// !caps: !actors
func clientCall(cluster RaftCluster, target int64, req RaftClientReq, budget int64) *RaftResult {
	ref := newRef(cluster)
	if (ref < 0) {
		return nil
	} else {
		drainStale(ref)
		send(
			raftclusterRouter(cluster),
			RouterClient{ReplyTo: self(), Ref: ref, Target: target, Req: req},
		)
		res := awaitReply(ref, budget)
		if (res == nil) {
			return nil
		} else if ((target < 0) &&
			(budget > 20) &&
			alTruthy(func() any {
				__xar_m := res
				if _, ok := __xar_m.(ResNotLeader); ok {
					return true
				}
				return nil
			}())) {
			sleepMs(15)
			return clientCall(cluster, target, req, alWrap((budget - 20)))
		} else {
			return res
		}
	}
}

// Extract a boolean outcome; any other result or a timeout is nil (not acknowledged).
// local
func resultBool(res *RaftResult) bool {
	if (res == nil) {
		return nil
	} else {
		__xar_m := res
		if __xar_v, ok := __xar_m.(ResBool); ok {
			ok := __xar_v.Ok
			_ = ok
			return ok
		}
		return nil
	}
}

// Extract a read value; redirects, timeouts and other results are nil.
// local
func resultVal(res *RaftResult) *string {
	if (res == nil) {
		return nil
	} else {
		__xar_m := res
		if __xar_v, ok := __xar_m.(ResVal); ok {
			v := __xar_v.Val
			_ = v
			return v
		}
		return nil
	}
}

// Start n autonomous replicas plus the router and wait (up to 3 s) for an elected leader.
// !caps: !actors
func raftClusterStart(n int64) RaftCluster {
	if (n <= 0) {
		panic("raft-cluster-start: n must be positive")
	} else {
		router := spawn(routerLoop, []any{initialRouterSt(n)})
		nodes := spawnNodes(0, n, router, map[any]any{})
		cluster := makeRaftcluster(n, router)
		send(router, RouterAttach{Nodes: nodes})
		raftAwaitLeader(cluster, 3000)
		return cluster
	}
}

// Linearizable put via the discovered leader; nil means not acknowledged within timeout-ms.
// !caps: !actors
func raftKvPut(cluster RaftCluster, key string, val string, timeoutMs int64) bool {
	return resultBool(clientCall(cluster, -1, ClientWrite{Cmd: []any{alSym("put"), key, val, ""}}, timeoutMs))
}

// Put submitted directly to one replica (fails on followers, stale or minority leaders).
// !caps: !actors
func raftKvPutOn(cluster RaftCluster, nodeId int64, key string, val string, timeoutMs int64) bool {
	return resultBool(clientCall(cluster, nodeId, ClientWrite{Cmd: []any{alSym("put"), key, val, ""}}, timeoutMs))
}

// Linearizable ReadIndex get via the discovered leader (nil when absent or unavailable).
// !caps: !actors
func raftKvGet(cluster RaftCluster, key string, timeoutMs int64) *string {
	return resultVal(clientCall(cluster, -1, ClientRead{Key: key}, timeoutMs))
}

// ReadIndex get on one replica (nil on followers, partitioned or not-yet-ready leaders).
// !caps: !actors
func raftKvGetOn(cluster RaftCluster, nodeId int64, key string, timeoutMs int64) *string {
	return resultVal(clientCall(cluster, nodeId, ClientRead{Key: key}, timeoutMs))
}

// Replicated delete via the discovered leader.
// !caps: !actors
func raftKvDel(cluster RaftCluster, key string, timeoutMs int64) bool {
	return resultBool(clientCall(cluster, -1, ClientWrite{Cmd: []any{alSym("del"), key, "", ""}}, timeoutMs))
}

// Replicated delete submitted directly to one replica.
// !caps: !actors
func raftKvDelOn(cluster RaftCluster, nodeId int64, key string, timeoutMs int64) bool {
	return resultBool(clientCall(cluster, nodeId, ClientWrite{Cmd: []any{alSym("del"), key, "", ""}}, timeoutMs))
}

// Atomic compare-and-set through the replicated log (t only when committed and matched).
// !caps: !actors
func raftKvCas(cluster RaftCluster, key string, expected string, newVal string, timeoutMs int64) bool {
	return resultBool(clientCall(cluster, -1, ClientWrite{Cmd: []any{alSym("cas"), key, expected, newVal}}, timeoutMs))
}

// Atomic compare-and-set submitted directly to one replica.
// !caps: !actors
func raftKvCasOn(cluster RaftCluster, nodeId int64, key string, expected string, newVal string, timeoutMs int64) bool {
	return resultBool(
		clientCall(
			cluster,
			nodeId,
			ClientWrite{Cmd: []any{alSym("cas"), key, expected, newVal}},
			timeoutMs,
		),
	)
}

// Split the transport into group-a, group-b, and a third group of all unlisted nodes.
// !caps: !actors
func raftPartition(cluster RaftCluster, groupA []int64, groupB []int64) bool {
	return resultBool(rcall(cluster, routerpartition, groupA, groupB))
}

// Restore full transport connectivity.
// !caps: !actors
func raftHeal(cluster RaftCluster) bool {
	return resultBool(rcall(cluster, routerheal))
}

// Crash one replica: it stops participating but keeps persistent state for restart.
// !caps: !actors
func raftKillNode(cluster RaftCluster, id int64) bool {
	return resultBool(rcall(cluster, routeralive, id, nil))
}

// Restart one replica; it catches up from AppendEntries or an InstallSnapshot.
// !caps: !actors
func raftRestartNode(cluster RaftCluster, id int64) bool {
	return resultBool(rcall(cluster, routeralive, id, true))
}

// Enable deterministic transport chaos: drop, duplicate, or reorder every k-th peer RPC (0 = off).
// !caps: !actors
func raftSetChaos(cluster RaftCluster, dropEvery int64, dupEvery int64, reorderEvery int64) bool {
	return resultBool(rcall(cluster, routerchaos, dropEvery, dupEvery, reorderEvery))
}

// Return #(forwarded dropped duplicated reordered) peer RPC counters, or nil on timeout.
// !caps: !actors
func raftChaosStats(cluster RaftCluster) *[]any {
	return rcallAs(
		cluster,
		routerstats,
		nil,
		nil,
		ResStats{Forwarded: f, Dropped: d, Duplicated: u, Reordered: r},
		[]any{f, d, u, r},
	)
}

// Return the discovered majority-backed leader id, or -1 while none is known.
// !caps: !actors
func raftLeader(cluster RaftCluster) int64 {
	return rcallAs(cluster, routerleader, nil, -1, ResLeader{LeaderId: id}, id)
}

// Poll for a majority-backed leader for up to timeout-ms, returning its id or -1.
// !caps: !actors
func raftAwaitLeader(cluster RaftCluster, timeoutMs int64) int64 {
	lid := raftLeader(cluster)
	if ((lid >= 0) || (timeoutMs <= 0)) {
		return lid
	} else {
		sleepMs(10)
		return raftAwaitLeader(cluster, alWrap((timeoutMs - 10)))
	}
}

// Return a snapshot of one replica's Raft state (alive is nil while crashed), or nil.
// !caps: !actors
func raftNodeState(cluster RaftCluster, id int64) *RaftNodeState {
	return rcallAs(cluster, routerinspect, id(), nil, ResState{St: st}, st)
}

// Compact the discovered leader at lastApplied; lagging peers then receive InstallSnapshot.
// !caps: !actors
func raftSnapshot(cluster RaftCluster) bool {
	return resultBool(rcall(cluster, routersnapshot))
}

// Stop the router and every replica actor.
// !caps: !actors
func raftClusterStop(cluster RaftCluster) bool {
	return resultBool(rcall(cluster, routerstop))
}

