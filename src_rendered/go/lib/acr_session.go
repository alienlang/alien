// [Alien pure view (go) | 29 fns, 12 structs | 20 effectful]
// effects: spawn=4
package acr_session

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
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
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
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alIsPair(x any) bool { _, ok := x.(AlPair); return ok }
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
func alHas(m map[any]any, k any) bool { _, ok := m[k]; return ok }
func alRecv() any { return nil }
func alRecvTimeout(ms int64) any { _ = ms; return nil }

// module acr_session

// export: sessionclosed, make-sessionclosed, sessionclosed-p, sessionclosed-reason, sessionreply, make-sessionreply, sessionreply-p, sessionreply-value, sessionresult, replychan, session-spawn, session-spawn-bounded, session-close, session-call, sessionwire, sessionpeer, session-send, session-recv, select, offer, offer-p, offer-right, session-select, session-offer, boundedchan, boundedreceiver, bounded-chan-new, bounded-chan-send, bounded-chan-recv, bounded-chan-close, protocol, protocolstep, protocolend, protocolsend, protocolrecv, protocoloffer, protocolselect, protocol-dual, protocol-compatible-p, protocol-deadlock-free-p

// In-band terminal result for an abandoned, crashed or closed session.
type SessionClosed struct {
	Reason AlSym
}

func makeSessionclosed(reason AlSym) SessionClosed {
	return SessionClosed{Reason: reason}
}

// A success wrapper distinguishes even a nil payload from abandonment.
type SessionReply[A any] struct {
	Value A
}

func makeSessionreply[A any](value A) SessionReply[A] {
	return SessionReply[A]{Value: value}
}

// Result of a reply or receive, including peer failure.
type SessionResult[A any] = any /* SessionReply[A] | SessionClosed */

// Per-call wire envelope. The fresh worker pid is the correlation key.
type ReplyFrame[A any] interface {
	isReplyFrame()
}

type SessionAnswer[A any] struct {
	From AlPid[AlSym]
	Result SessionResult[A]
}

func (SessionAnswer[A]) isReplyFrame() {}

// A private-to-the-call, typed destination for the worker's single reply.
type ReplyChan[A any] = AlPid[ReplyFrame[A]]

// Wire protocol for a credited binary conversation (excluding runtime DOWN notices).
type SessionWire[A any] interface {
	isSessionWire()
}

type SessionData[A any] struct {
	From AlPid[AlSym]
	Value A
}

func (SessionData[A]) isSessionWire() {}

type Select[A any] struct {
	From AlPid[AlSym]
	Right bool
}

func (Select[A]) isSessionWire() {}

type SessionAck[A any] struct {
	From AlPid[AlSym]
	Count int64
}

func (SessionAck[A]) isSessionWire() {}

type SessionPeerDown[A any] struct {
	From AlPid[AlSym]
	Reason AlSym
}

func (SessionPeerDown[A]) isSessionWire() {}

// The accepted arm of an external choice.
type Offer struct {
	Right bool
}

func makeOffer(right bool) Offer {
	return Offer{Right: right}
}

// The two wire types are fixed together so data receives infer the payload
// from the endpoint, not from an unrelated caller-chosen return annotation.
type SessionPeer[Incoming any, Outgoing any] struct {
	Local AlPid[SessionWire[Incoming]]
	Remote AlPid[SessionWire[Outgoing]]
}

func makeSessionpeer[Incoming any, Outgoing any](local AlPid[SessionWire[Incoming]], remote AlPid[SessionWire[Outgoing]]) SessionPeer[Incoming, Outgoing] {
	return SessionPeer[Incoming, Outgoing]{Local: local, Remote: remote}
}

// Start a local typed worker with an explicit per-lane credit window.
// Each endpoint monitors its peer; call session-close or receive DOWN to finish cleanly.
// !caps: (!actors !e)
func sessionSpawnBounded[Incoming any, Outgoing any, Ignored any](capacity int64, worker func(SessionPeer[Outgoing, Incoming]) Ignored) SessionPeer[Incoming, Outgoing] {
	if (capacity <= 0) {
		panic("session-spawn-bounded: capacity must be positive")
	} else {
		var ownerId AlPid[AlSym] = self()
		var owner AlPid[SessionWire[Incoming]] = self()
		rawPeer := spawn(
			func() any {
				monitor(owner)
				var local AlPid[SessionWire[Outgoing]] = self()
				send(local, SessionAck{From: ownerId, Count: capacity})
				return worker(makeSessionpeer(local, owner))
			},
			nil,
		)
		var peerId AlPid[AlSym] = rawPeer
		var peer AlPid[SessionWire[Outgoing]] = rawPeer
		monitor(peer)
		send(owner, SessionAck{From: peerId, Count: capacity})
		return makeSessionpeer(owner, peer)
	}
}

// Start a local typed worker with a default credit window of 2 per lane
// (safe under ALIEN_ACR_MAX_MBOX=4).
// !caps: (!actors !e)
func sessionSpawn[Incoming any, Outgoing any, Ignored any](worker func(SessionPeer[Outgoing, Incoming]) Ignored) SessionPeer[Incoming, Outgoing] {
	return sessionSpawnBounded(2, worker)
}

// Consume the worker's terminal notification so successful calls leave no DOWN behind.
// local
// !caps: !actors
func awaitDown[M any](peer AlPid[M]) AlSym {
	__xar_msg := alRecv() // recv-match
	if (alIsPair(__xar_msg) &&
		(alHead(__xar_msg) == alSym("down")) &&
		(alIsPair(alTail(__xar_msg)) &&
			(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
		from := alHead(alTail(__xar_msg))
		_ = from
		reason := alHead(alTail(alTail(__xar_msg)))
		_ = reason
		if alEqual(from, peer) {
			return reason
		}
	}
	panic("non-exhaustive")
}

// Run a call in a fresh, gated worker. Returning nil abandons the reply;
// returning a result publishes it once, before the worker exits. Crashes
// and normal abandonment need no timeout or cooperation from the worker.
// !caps: (!actors !e)
func sessionCall[Req any, Res any](handler func(Req) *SessionResult[Res], request Req) SessionResult[Res] {
	var replyTo ReplyChan[Res] = self()
	var worker AlPid[AlSym] = spawn(
		func() any {
			monitor(replyTo)
			__xar_msg := alRecv() // recv-match
			if (__xar_msg == alSym("start")) {
				result := handler(request)
				if (result == nil) {
					return nil
				} else {
					return send(replyTo, SessionAnswer{From: self(), Result: result})
				}
			}
			if (alIsPair(__xar_msg) &&
				(alHead(__xar_msg) == alSym("down")) &&
				(alIsPair(alTail(__xar_msg)) &&
					(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
				from := alHead(alTail(__xar_msg))
				_ = from
				if alEqual(from, replyTo) {
					return nil
				}
			}
			return nil
		},
		nil,
	)
	monitor(worker)
	send(worker, alSym("start"))
	__xar_msg := alRecv() // recv-match
	if __xar_v, ok := __xar_msg.(SessionAnswer); ok {
		from := __xar_v.From
		_ = from
		result := __xar_v.Result
		_ = result
		if alEqual(from, worker) {
			awaitDown(worker)
			return result
		}
	}
	if (alIsPair(__xar_msg) &&
		(alHead(__xar_msg) == alSym("down")) &&
		(alIsPair(alTail(__xar_msg)) &&
			(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
		from := alHead(alTail(__xar_msg))
		_ = from
		reason := alHead(alTail(alTail(__xar_msg)))
		_ = reason
		if alEqual(from, worker) {
			return makeSessionclosed(reason)
		}
	}
	panic("non-exhaustive")
}

// Drain any queued credit acks from peer without blocking.
// local
// !caps: !actors
func sessionDrainAcks[M any](peer AlPid[M]) bool {
	__xar_msg := alRecvTimeout(0) // recv-match
	if __xar_msg == nil {
		return true
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(SessionAck); ok {
			from := __xar_v.From
			_ = from
			if alEqual(from, peer) {
				return sessionDrainAcks(peer)
			}
		}
		panic("non-exhaustive")
	}
}

// Spend one outgoing credit before sending a frame; record peer DOWN if observed.
// local
// !caps: !actors
func sessionSpend[A any, B any](endpoint SessionPeer[A, B]) bool {
	owner := sessionpeerLocal(endpoint)
	peer := sessionpeerRemote(endpoint)
	if (!(alEqual(self(), owner))) {
		return nil
	} else {
		dead := func() any {
			__xar_msg := alRecvTimeout(0) // recv-match
			if __xar_msg == nil {
				return nil
			} else {
				__xar_m := alAt(__xar_msg, 1)
				if __xar_v, ok := __xar_m.(SessionPeerDown); ok {
					from := __xar_v.From
					_ = from
					reason := __xar_v.Reason
					_ = reason
					if alEqual(from, peer) {
						send(owner, SessionPeerDown{From: from, Reason: reason})
						return true
					}
				}
				if (alIsPair(__xar_m) &&
					(alHead(__xar_m) == alSym("down")) &&
					(alIsPair(alTail(__xar_m)) &&
						(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
					from := alHead(alTail(__xar_m))
					_ = from
					reason := alHead(alTail(alTail(__xar_m)))
					_ = reason
					if alEqual(from, peer) {
						sessionDrainAcks(peer)
						send(owner, SessionPeerDown{From: from, Reason: reason})
						return true
					}
				}
				return nil
			}
		}()
		if alTruthy(dead) {
			return nil
		} else {
			__xar_msg := alRecv() // recv-match
			if __xar_v, ok := __xar_msg.(SessionAck); ok {
				from := __xar_v.From
				_ = from
				count := __xar_v.Count
				_ = count
				if alEqual(from, peer) {
					if (count > 1) {
						send(owner, SessionAck{From: from, Count: alWrap((count - 1))})
					}
					return true
				}
			}
			if __xar_v, ok := __xar_msg.(SessionPeerDown); ok {
				from := __xar_v.From
				_ = from
				reason := __xar_v.Reason
				_ = reason
				if alEqual(from, peer) {
					send(owner, SessionPeerDown{From: from, Reason: reason})
					return nil
				}
			}
			if (alIsPair(__xar_msg) &&
				(alHead(__xar_msg) == alSym("down")) &&
				(alIsPair(alTail(__xar_msg)) &&
					(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
				from := alHead(alTail(__xar_msg))
				_ = from
				reason := alHead(alTail(alTail(__xar_msg)))
				_ = reason
				if alEqual(from, peer) {
					sessionDrainAcks(peer)
					send(owner, SessionPeerDown{From: from, Reason: reason})
					return nil
				}
			}
			panic("non-exhaustive")
		}
	}
}

// Send a credited typed data step to the peer in a local session.
// !caps: !actors
func sessionSend[A any, B any](endpoint SessionPeer[A, B], value B) bool {
	if alTruthy(sessionSpend(endpoint)) {
		send(sessionpeerRemote(endpoint), SessionData{From: self(), Value: value})
		return true
	} else {
		panic("non-exhaustive")
	}
}

// Receive the next frame from a monitored peer, returning one credit. A choice
// in a data step is an error, rather than a message to skip past.
// !caps: !actors
func sessionRecv[A any, B any](endpoint SessionPeer[A, B]) SessionResult[A] {
	peer := sessionpeerRemote(endpoint)
	if (!(alEqual(self(), sessionpeerLocal(endpoint)))) {
		return makeSessionclosed(alSym("not-owner"))
	} else {
		__xar_msg := alRecv() // recv-match
		if __xar_v, ok := __xar_msg.(SessionData); ok {
			from := __xar_v.From
			_ = from
			value := __xar_v.Value
			_ = value
			if alEqual(from, peer) {
				send(peer, SessionAck{From: self(), Count: 1})
				return makeSessionreply(value)
			}
		}
		if __xar_v, ok := __xar_msg.(Select); ok {
			from := __xar_v.From
			_ = from
			if alEqual(from, peer) {
				send(peer, SessionAck{From: self(), Count: 1})
				return makeSessionclosed(alSym("protocol"))
			}
		}
		if __xar_v, ok := __xar_msg.(SessionPeerDown); ok {
			from := __xar_v.From
			_ = from
			reason := __xar_v.Reason
			_ = reason
			if alEqual(from, peer) {
				sessionDrainAcks(peer)
				return makeSessionclosed(reason)
			}
		}
		if (alIsPair(__xar_msg) &&
			(alHead(__xar_msg) == alSym("down")) &&
			(alIsPair(alTail(__xar_msg)) &&
				(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
			from := alHead(alTail(__xar_msg))
			_ = from
			reason := alHead(alTail(alTail(__xar_msg)))
			_ = reason
			if alEqual(from, peer) {
				sessionDrainAcks(peer)
				return makeSessionclosed(reason)
			}
		}
		panic("non-exhaustive")
	}
}

// Choose the next branch (nil left, t right) for both session participants.
// !caps: !actors
func sessionSelect[A any, B any](endpoint SessionPeer[A, B], right bool) bool {
	if alTruthy(sessionSpend(endpoint)) {
		send(sessionpeerRemote(endpoint), Select{From: self(), Right: right})
		return true
	} else {
		panic("non-exhaustive")
	}
}

// Accept the peer's choice, returning one credit, or report a wrong step or peer exit.
// !caps: !actors
func sessionOffer[A any, B any](endpoint SessionPeer[A, B]) any /* Offer | SessionClosed */ {
	peer := sessionpeerRemote(endpoint)
	if (!(alEqual(self(), sessionpeerLocal(endpoint)))) {
		return makeSessionclosed(alSym("not-owner"))
	} else {
		__xar_msg := alRecv() // recv-match
		if __xar_v, ok := __xar_msg.(Select); ok {
			from := __xar_v.From
			_ = from
			right := __xar_v.Right
			_ = right
			if alEqual(from, peer) {
				send(peer, SessionAck{From: self(), Count: 1})
				return makeOffer(right)
			}
		}
		if __xar_v, ok := __xar_msg.(SessionData); ok {
			from := __xar_v.From
			_ = from
			if alEqual(from, peer) {
				send(peer, SessionAck{From: self(), Count: 1})
				return makeSessionclosed(alSym("protocol"))
			}
		}
		if __xar_v, ok := __xar_msg.(SessionPeerDown); ok {
			from := __xar_v.From
			_ = from
			reason := __xar_v.Reason
			_ = reason
			if alEqual(from, peer) {
				sessionDrainAcks(peer)
				return makeSessionclosed(reason)
			}
		}
		if (alIsPair(__xar_msg) &&
			(alHead(__xar_msg) == alSym("down")) &&
			(alIsPair(alTail(__xar_msg)) &&
				(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
			from := alHead(alTail(__xar_msg))
			_ = from
			reason := alHead(alTail(alTail(__xar_msg)))
			_ = reason
			if alEqual(from, peer) {
				sessionDrainAcks(peer)
				return makeSessionclosed(reason)
			}
		}
		panic("non-exhaustive")
	}
}

// Drain remaining peer frames and credits until the peer's terminal DOWN arrives.
// local
// !caps: !actors
func sessionJoinPeer[M any](peer AlPid[M]) any /* bool | SessionClosed */ {
	__xar_msg := alRecv() // recv-match
	if __xar_v, ok := __xar_msg.(SessionPeerDown); ok {
		from := __xar_v.From
		_ = from
		reason := __xar_v.Reason
		_ = reason
		if alEqual(from, peer) {
			sessionDrainAcks(peer)
			if alEq(reason, alSym("normal")) {
				return true
			} else {
				return makeSessionclosed(reason)
			}
		}
	}
	if (alIsPair(__xar_msg) &&
		(alHead(__xar_msg) == alSym("down")) &&
		(alIsPair(alTail(__xar_msg)) &&
			(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
		from := alHead(alTail(__xar_msg))
		_ = from
		reason := alHead(alTail(alTail(__xar_msg)))
		_ = reason
		if alEqual(from, peer) {
			sessionDrainAcks(peer)
			if alEq(reason, alSym("normal")) {
				return true
			} else {
				return makeSessionclosed(reason)
			}
		}
	}
	if __xar_v, ok := __xar_msg.(SessionAck); ok {
		from := __xar_v.From
		_ = from
		if alEqual(from, peer) {
			return sessionJoinPeer(peer)
		}
	}
	if __xar_v, ok := __xar_msg.(SessionData); ok {
		from := __xar_v.From
		_ = from
		if alEqual(from, peer) {
			return sessionJoinPeer(peer)
		}
	}
	if __xar_v, ok := __xar_msg.(Select); ok {
		from := __xar_v.From
		_ = from
		if alEqual(from, peer) {
			return sessionJoinPeer(peer)
		}
	}
	panic("non-exhaustive")
}

// Finish a local session cleanly when the owner ends on send/select, draining
// remaining credits and consuming the peer's DOWN notice with zero stale messages.
// !caps: !actors
func sessionClose[A any, B any](endpoint SessionPeer[A, B]) any /* bool | SessionClosed */ {
	peer := sessionpeerRemote(endpoint)
	if (!(alEqual(self(), sessionpeerLocal(endpoint)))) {
		return makeSessionclosed(alSym("not-owner"))
	} else {
		return sessionJoinPeer(peer)
	}
}

// The private consumer inbox holds only credited data, EOF, and local batch count.
type BoundedFrame[A any] interface {
	isBoundedFrame()
}

type BoundedItem[A any] struct {
	Value A
}

func (BoundedItem[A]) isBoundedFrame() {}

type BoundedEnd[A any] struct{}

func (BoundedEnd[A]) isBoundedFrame() {}

type BoundedPending[A any] struct {
	Count int64
}

func (BoundedPending[A]) isBoundedFrame() {}

// Single-shot acknowledgement from the coordinator to the producer.
type ChanReply interface {
	isChanReply()
}

type ChanAck struct {
	From AlPid[AlSym]
	Result any /* bool | SessionClosed */
}

func (ChanAck) isChanReply() {}

// Messages delivered to the per-channel credit and lifecycle coordinator.
type ChanCtrlMsg interface {
	isChanCtrlMsg()
}

type ChanBind struct {
	Worker AlPid[AlSym]
}

func (ChanBind) isChanCtrlMsg() {}

type ChanSendReq struct {
	Reply AlPid[ChanReply]
}

func (ChanSendReq) isChanCtrlMsg() {}

type ChanCloseReq struct {
	Reply AlPid[ChanReply]
}

func (ChanCloseReq) isChanCtrlMsg() {}

type ChanJoinReq struct {
	Reply AlPid[ChanReply]
}

func (ChanJoinReq) isChanCtrlMsg() {}

type ChanCredit struct {
	From AlPid[AlSym]
	Count int64
}

func (ChanCredit) isChanCtrlMsg() {}

type ChanDrained struct {
	From AlPid[AlSym]
}

func (ChanDrained) isChanCtrlMsg() {}

// An actor-local SPSC writer backed by a monitored credit coordinator.
type BoundedChan[A any] struct {
	Owner AlPid[ChanReply]
	Peer AlPid[BoundedFrame[A]]
	Ctrl AlPid[ChanCtrlMsg]
	Capacity int64
}

func makeBoundedchan[A any](owner AlPid[ChanReply], peer AlPid[BoundedFrame[A]], ctrl AlPid[ChanCtrlMsg], capacity int64) BoundedChan[A] {
	return BoundedChan[A]{Owner: owner, Peer: peer, Ctrl: ctrl, Capacity: capacity}
}

// The read capability belongs to the private consumer worker.
type BoundedReceiver[A any] struct {
	Reader AlPid[BoundedFrame[A]]
	Ctrl AlPid[ChanCtrlMsg]
	Batch int64
}

func makeBoundedreceiver[A any](reader AlPid[BoundedFrame[A]], ctrl AlPid[ChanCtrlMsg], batch int64) BoundedReceiver[A] {
	return BoundedReceiver[A]{Reader: reader, Ctrl: ctrl, Batch: batch}
}

// After the consumer dies, immediately answer further sends with SessionClosed
// and exit once the producer closes or terminates.
// local
// !caps: !actors
func chanCtrlDead(owner AlPid[ChanReply], reason AlSym) bool {
	__xar_msg := alRecv() // recv-match
	if __xar_v, ok := __xar_msg.(ChanSendReq); ok {
		reply := __xar_v.Reply
		_ = reply
		send(reply, ChanAck{From: self(), Result: makeSessionclosed(reason)})
		return chanCtrlDead(owner, reason)
	}
	if __xar_v, ok := __xar_msg.(ChanCloseReq); ok {
		reply := __xar_v.Reply
		_ = reply
		send(reply, ChanAck{From: self(), Result: makeSessionclosed(reason)})
		return true
	}
	if _, ok := __xar_msg.(ChanCredit); ok {
		return chanCtrlDead(owner, reason)
	}
	if _, ok := __xar_msg.(ChanDrained); ok {
		return chanCtrlDead(owner, reason)
	}
	if (alIsPair(__xar_msg) &&
		(alHead(__xar_msg) == alSym("down")) &&
		(alIsPair(alTail(__xar_msg)) &&
			(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
		from := alHead(alTail(__xar_msg))
		_ = from
		if alEqual(from, owner) {
			return true
		}
	}
	panic("non-exhaustive")
}

// Wait for both consumer EOF acknowledgement and exit before answering close.
// local
// !caps: !actors
func chanCtrlJoining(owner AlPid[ChanReply], worker AlPid[AlSym], drained bool, downReason *AlSym, joinWaiting bool) bool {
	if (alTruthy(joinWaiting) && (!(downReason == nil))) {
		if (alTruthy(drained) && alEq(downReason, alSym("normal"))) {
			send(owner, ChanAck{From: self(), Result: true})
		} else {
			send(owner, ChanAck{From: self(), Result: makeSessionclosed(downReason)})
		}
		return true
	} else {
		__xar_msg := alRecv() // recv-match
		if _, ok := __xar_msg.(ChanJoinReq); ok {
			return chanCtrlJoining(owner, worker, drained, downReason, true)
		}
		if __xar_v, ok := __xar_msg.(ChanCredit); ok {
			from := __xar_v.From
			_ = from
			if alEqual(from, worker) {
				return chanCtrlJoining(owner, worker, drained, downReason, joinWaiting)
			}
		}
		if __xar_v, ok := __xar_msg.(ChanDrained); ok {
			from := __xar_v.From
			_ = from
			if alEqual(from, worker) {
				return chanCtrlJoining(owner, worker, true, downReason, joinWaiting)
			}
		}
		if (alIsPair(__xar_msg) &&
			(alHead(__xar_msg) == alSym("down")) &&
			(alIsPair(alTail(__xar_msg)) &&
				(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
			from := alHead(alTail(__xar_msg))
			_ = from
			reason := alHead(alTail(alTail(__xar_msg)))
			_ = reason
			if alEqual(from, worker) {
				return chanCtrlJoining(owner, worker, drained, reason, joinWaiting)
			}
		}
		if (alIsPair(__xar_msg) &&
			(alHead(__xar_msg) == alSym("down")) &&
			(alIsPair(alTail(__xar_msg)) &&
				(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
			from := alHead(alTail(__xar_msg))
			_ = from
			if alEqual(from, owner) {
				return true
			}
		}
		panic("non-exhaustive")
	}
}

// Coordinate bounded channel credits and consumer failure notifications so the
// producer mailbox never fills with credit messages and never loses DOWN.
// local
// !caps: !actors
func chanCtrlLoop(owner AlPid[ChanReply], worker AlPid[AlSym], credits int64, waitingSend bool, waitingClose bool) bool {
	if (alTruthy(waitingSend) && (credits > 0)) {
		send(owner, ChanAck{From: self(), Result: true})
		return chanCtrlLoop(owner, worker, alWrap((credits - 1)), nil, nil)
	} else if (alTruthy(waitingClose) && (credits > 0)) {
		send(owner, ChanAck{From: self(), Result: true})
		return chanCtrlJoining(owner, worker, nil, nil, nil)
	} else {
		__xar_msg := alRecv() // recv-match
		if __xar_v, ok := __xar_msg.(ChanSendReq); ok {
			reply := __xar_v.Reply
			_ = reply
			if (credits > 0) {
				send(reply, ChanAck{From: self(), Result: true})
				return chanCtrlLoop(owner, worker, alWrap((credits - 1)), nil, nil)
			} else {
				return chanCtrlLoop(owner, worker, credits, true, nil)
			}
		}
		if __xar_v, ok := __xar_msg.(ChanCloseReq); ok {
			reply := __xar_v.Reply
			_ = reply
			if (credits > 0) {
				send(reply, ChanAck{From: self(), Result: true})
				return chanCtrlJoining(owner, worker, nil, nil, nil)
			} else {
				return chanCtrlLoop(owner, worker, credits, nil, true)
			}
		}
		if __xar_v, ok := __xar_msg.(ChanCredit); ok {
			from := __xar_v.From
			_ = from
			count := __xar_v.Count
			_ = count
			if alEqual(from, worker) {
				return chanCtrlLoop(owner, worker, alWrap((credits + count)), waitingSend, waitingClose)
			}
		}
		if (alIsPair(__xar_msg) &&
			(alHead(__xar_msg) == alSym("down")) &&
			(alIsPair(alTail(__xar_msg)) &&
				(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
			from := alHead(alTail(__xar_msg))
			_ = from
			reason := alHead(alTail(alTail(__xar_msg)))
			_ = reason
			if alEqual(from, worker) {
				if alTruthy(waitingClose) {
					send(owner, ChanAck{From: self(), Result: makeSessionclosed(reason)})
					return true
				} else if alTruthy(waitingSend) {
					send(owner, ChanAck{From: self(), Result: makeSessionclosed(reason)})
					return chanCtrlDead(owner, reason)
				} else {
					return chanCtrlDead(owner, reason)
				}
			}
		}
		if (alIsPair(__xar_msg) &&
			(alHead(__xar_msg) == alSym("down")) &&
			(alIsPair(alTail(__xar_msg)) &&
				(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
			from := alHead(alTail(__xar_msg))
			_ = from
			if alEqual(from, owner) {
				return true
			}
		}
		panic("non-exhaustive")
	}
}

// Start a private consumer and credit coordinator. Consumer credit returns are
// batched at ceil(capacity/2) so at most 2 credit messages can be in flight,
// preserving mailbox headroom for DOWN even when capacity == ALIEN_ACR_MAX_MBOX.
// !caps: (!actors !e)
func boundedChanNew[A any, Ignored any](capacity int64, consume func(BoundedReceiver[A]) Ignored) BoundedChan[A] {
	if (capacity <= 0) {
		panic("bounded-chan-new: capacity must be positive")
	} else {
		var owner AlPid[ChanReply] = self()
		batch := alWrap(alDiv(alWrap((capacity + 1)), 2))
		var ctrl AlPid[ChanCtrlMsg] = spawn(
			func() any {
				monitor(owner)
				__xar_msg := alRecv() // recv-match
				if __xar_v, ok := __xar_msg.(ChanBind); ok {
					worker := __xar_v.Worker
					_ = worker
					monitor(worker)
					return chanCtrlLoop(owner, worker, capacity, nil, nil)
				}
				if (alIsPair(__xar_msg) &&
					(alHead(__xar_msg) == alSym("down")) &&
					(alIsPair(alTail(__xar_msg)) &&
						(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
					from := alHead(alTail(__xar_msg))
					_ = from
					if alEqual(from, owner) {
						return true
					}
				}
				return nil
			},
			nil,
		)
		worker := spawn(
			func() any {
				var reader AlPid[BoundedFrame[A]] = self()
				return consume(makeBoundedreceiver(reader, ctrl, batch))
			},
			nil,
		)
		var peer AlPid[BoundedFrame[A]] = worker
		monitor(ctrl)
		send(ctrl, ChanBind{Worker: worker})
		return makeBoundedchan(owner, peer, ctrl, capacity)
	}
}

// Enqueue an item, blocking only when no credit is available. Repeated sends
// after SessionClosed return SessionClosed immediately without blocking.
// !caps: !actors
func boundedChanSend[A any](ch BoundedChan[A], value A) any /* bool | SessionClosed */ {
	owner := boundedchanOwner(ch)
	ctrl := boundedchanCtrl(ch)
	if (!(alEqual(self(), owner))) {
		return makeSessionclosed(alSym("not-owner"))
	} else {
		send(ctrl, ChanSendReq{Reply: owner})
		res := func() any {
			__xar_msg := alRecv() // recv-match
			if __xar_v, ok := __xar_msg.(ChanAck); ok {
				from := __xar_v.From
				_ = from
				result := __xar_v.Result
				_ = result
				if alEqual(from, ctrl) {
					return result
				}
			}
			if (alIsPair(__xar_msg) &&
				(alHead(__xar_msg) == alSym("down")) &&
				(alIsPair(alTail(__xar_msg)) &&
					(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
				from := alHead(alTail(__xar_msg))
				_ = from
				reason := alHead(alTail(alTail(__xar_msg)))
				_ = reason
				if alEqual(from, ctrl) {
					return makeSessionclosed(reason)
				}
			}
			return nil
		}()
		if alTruthy(sessionclosedP(res)) {
			return res
		} else {
			send(boundedchanPeer(ch), BoundedItem{Value: value})
			return true
		}
	}
}

// Pop any local batched credit count without blocking.
// local
// !caps: !actors
func boundedPopPending() int64 {
	__xar_msg := alRecvTimeout(0) // recv-match
	if __xar_msg == nil {
		return 0
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(BoundedPending); ok {
			count := __xar_v.Count
			_ = count
			return count
		}
		panic("non-exhaustive")
	}
}

// Consume the next item in FIFO order, batching credit returns so at most
// two credit messages can be in flight at once. EOF is final.
// !caps: !actors
func boundedChanRecv[A any](receiver BoundedReceiver[A]) SessionResult[A] {
	reader := boundedreceiverReader(receiver)
	ctrl := boundedreceiverCtrl(receiver)
	batch := boundedreceiverBatch(receiver)
	if (!(alEqual(self(), reader))) {
		return makeSessionclosed(alSym("not-owner"))
	} else {
		__xar_msg := alRecv() // recv-match
		if __xar_v, ok := __xar_msg.(BoundedItem); ok {
			value := __xar_v.Value
			_ = value
			if (batch <= 1) {
				send(ctrl, ChanCredit{From: self(), Count: 1})
			} else {
				n := alWrap((boundedPopPending() + 1))
				if (n >= batch) {
					send(ctrl, ChanCredit{From: self(), Count: n})
				} else {
					send(reader, BoundedPending{Count: n})
				}
			}
			return makeSessionreply(value)
		}
		if _, ok := __xar_msg.(BoundedEnd); ok {
			boundedPopPending()
			send(ctrl, ChanDrained{From: self()})
			return makeSessionclosed(alSym("closed"))
		}
		panic("non-exhaustive")
	}
}

// Send credited EOF and join the consumer. Closing after SessionClosed
// returns SessionClosed immediately without blocking and cleans up the coordinator.
// !caps: !actors
func boundedChanClose[A any](ch BoundedChan[A]) any /* bool | SessionClosed */ {
	owner := boundedchanOwner(ch)
	ctrl := boundedchanCtrl(ch)
	if (!(alEqual(self(), owner))) {
		return makeSessionclosed(alSym("not-owner"))
	} else {
		send(ctrl, ChanCloseReq{Reply: owner})
		__xar_msg := alRecv() // recv-match
		if __xar_v, ok := __xar_msg.(ChanAck); ok {
			from := __xar_v.From
			_ = from
			res := __xar_v.Result
			_ = res
			if alEqual(from, ctrl) {
				if alTruthy(sessionclosedP(res)) {
					awaitDown(ctrl)
					return res
				} else {
					send(boundedchanPeer(ch), BoundedEnd{})
					send(ctrl, ChanJoinReq{Reply: owner})
					__xar_msg_2 := alRecv() // recv-match
					if __xar_v_2, ok := __xar_msg_2.(ChanAck); ok {
						jfrom := __xar_v_2.From
						_ = jfrom
						done := __xar_v_2.Result
						_ = done
						if alEqual(jfrom, ctrl) {
							awaitDown(ctrl)
							return done
						}
					}
					if (alIsPair(__xar_msg_2) &&
						(alHead(__xar_msg_2) == alSym("down")) &&
						(alIsPair(alTail(__xar_msg_2)) &&
							(alIsPair(alTail(alTail(__xar_msg_2))) && (alTail(alTail(alTail(__xar_msg_2))) == nil)))) {
						jfrom := alHead(alTail(__xar_msg_2))
						_ = jfrom
						reason := alHead(alTail(alTail(__xar_msg_2)))
						_ = reason
						if alEqual(jfrom, ctrl) {
							return makeSessionclosed(reason)
						}
					}
					panic("non-exhaustive")
				}
			}
		}
		if (alIsPair(__xar_msg) &&
			(alHead(__xar_msg) == alSym("down")) &&
			(alIsPair(alTail(__xar_msg)) &&
				(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
			from := alHead(alTail(__xar_msg))
			_ = from
			reason := alHead(alTail(alTail(__xar_msg)))
			_ = reason
			if alEqual(from, ctrl) {
				return makeSessionclosed(reason)
			}
		}
		panic("non-exhaustive")
	}
}

// Finite graph node. Payload labels are application-level type names;
// choice edge order is significant (left then right).
type ProtocolStep interface {
	isProtocolStep()
}

type ProtocolEnd struct{}

func (ProtocolEnd) isProtocolStep() {}

type ProtocolSend struct {
	Label AlSym
	Next int64
}

func (ProtocolSend) isProtocolStep() {}

type ProtocolRecv struct {
	Label AlSym
	Next int64
}

func (ProtocolRecv) isProtocolStep() {}

type ProtocolOffer struct {
	Left int64
	Right int64
}

func (ProtocolOffer) isProtocolStep() {}

type ProtocolSelect struct {
	Left int64
	Right int64
}

func (ProtocolSelect) isProtocolStep() {}

// Node zero is the initial state; edges are zero-based indices, including back edges.
type Protocol = []ProtocolStep

// Swap node directions without changing the graph topology or labels.
// local
func dualStep(step ProtocolStep) ProtocolStep {
	__xar_m := step
	if _, ok := __xar_m.(ProtocolEnd); ok {
		return step
	}
	if __xar_v, ok := __xar_m.(ProtocolSend); ok {
		label := __xar_v.Label
		_ = label
		next := __xar_v.Next
		_ = next
		return ProtocolRecv{Label: label, Next: next}
	}
	if __xar_v, ok := __xar_m.(ProtocolRecv); ok {
		label := __xar_v.Label
		_ = label
		next := __xar_v.Next
		_ = next
		return ProtocolSend{Label: label, Next: next}
	}
	if __xar_v, ok := __xar_m.(ProtocolOffer); ok {
		left := __xar_v.Left
		_ = left
		right := __xar_v.Right
		_ = right
		return ProtocolSelect{Left: left, Right: right}
	}
	if __xar_v, ok := __xar_m.(ProtocolSelect); ok {
		left := __xar_v.Left
		_ = left
		right := __xar_v.Right
		_ = right
		return ProtocolOffer{Left: left, Right: right}
	}
	panic("non-exhaustive")
}

// Build the vector of dual nodes in original index order without apply-arity limits.
// local
func dualNodes(p Protocol, i int64, n int64, acc Protocol) Protocol {
	if (i >= n) {
		return acc
	} else {
		return dualNodes(p, alWrap((i + 1)), n, alPut(acc, i, dualStep(alAt(p, i))))
	}
}

// Construct the dual finite automaton, leaving malformed edges for validation.
func protocolDual(p Protocol) Protocol {
	return dualNodes(p, 0, alLen(p), p)
}

// Check that a state reference is valid before indexing.
// local
func validIndex(i int64, n int64) bool {
	return ((i >= 0) && (i < n))
}

// Reject malformed edges, even in unreachable states.
// local
func validNodes(p Protocol, i int64, n int64) bool {
	if (i >= n) {
		return true
	} else {
		return alAnd(
			func() any {
				__xar_m := alAt(p, i)
				if _, ok := __xar_m.(ProtocolEnd); ok {
					return true
				}
				if __xar_v, ok := __xar_m.(ProtocolSend); ok {
					next := __xar_v.Next
					_ = next
					return validIndex(next, n)
				}
				if __xar_v, ok := __xar_m.(ProtocolRecv); ok {
					next := __xar_v.Next
					_ = next
					return validIndex(next, n)
				}
				if __xar_v, ok := __xar_m.(ProtocolOffer); ok {
					l := __xar_v.Left
					_ = l
					r := __xar_v.Right
					_ = r
					return alAnd(validIndex(l, n), func() any { return validIndex(r, n) })
				}
				if __xar_v, ok := __xar_m.(ProtocolSelect); ok {
					l := __xar_v.Left
					_ = l
					r := __xar_v.Right
					_ = r
					return alAnd(validIndex(l, n), func() any { return validIndex(r, n) })
				}
				return nil
			}(),
			func() any {
				return validNodes(p, alWrap((i + 1)), n)
			},
		)
	}
}

// Compare one pair of node heads and enqueue their continuations.
// Nil is an empty worklist, not a mismatch, so mismatch uses a symbol.
// local
func dualEdges(a ProtocolStep, b ProtocolStep, todo []struct{ Head int64; Tail int64 }) any /* AlSym | []struct{ Head int64; Tail int64 } */ {
	__xar_m := alCons(a, b)
	if (alIsPair(__xar_m) && func() bool { _, ok := alHead(__xar_m).(ProtocolEnd); return ok }() && func() bool { _, ok := alTail(__xar_m).(ProtocolEnd); return ok }()) {
		return todo
	}
	if (alIsPair(__xar_m) && func() bool { _, ok := alHead(__xar_m).(ProtocolSend); return ok }() && func() bool { _, ok := alTail(__xar_m).(ProtocolRecv); return ok }()) {
		l := alHead(__xar_m).(ProtocolSend).Label
		_ = l
		n := alHead(__xar_m).(ProtocolSend).Next
		_ = n
		r := alTail(__xar_m).(ProtocolRecv).Label
		_ = r
		m := alTail(__xar_m).(ProtocolRecv).Next
		_ = m
		if alEq(l, r) {
			return alCons(alCons(n, m), todo)
		} else {
			return alSym("mismatch")
		}
	}
	if (alIsPair(__xar_m) && func() bool { _, ok := alHead(__xar_m).(ProtocolRecv); return ok }() && func() bool { _, ok := alTail(__xar_m).(ProtocolSend); return ok }()) {
		l := alHead(__xar_m).(ProtocolRecv).Label
		_ = l
		n := alHead(__xar_m).(ProtocolRecv).Next
		_ = n
		r := alTail(__xar_m).(ProtocolSend).Label
		_ = r
		m := alTail(__xar_m).(ProtocolSend).Next
		_ = m
		if alEq(l, r) {
			return alCons(alCons(n, m), todo)
		} else {
			return alSym("mismatch")
		}
	}
	if (alIsPair(__xar_m) && func() bool { _, ok := alHead(__xar_m).(ProtocolOffer); return ok }() && func() bool { _, ok := alTail(__xar_m).(ProtocolSelect); return ok }()) {
		l := alHead(__xar_m).(ProtocolOffer).Left
		_ = l
		r := alHead(__xar_m).(ProtocolOffer).Right
		_ = r
		m := alTail(__xar_m).(ProtocolSelect).Left
		_ = m
		n := alTail(__xar_m).(ProtocolSelect).Right
		_ = n
		return alCons(alCons(l, m), alCons(alCons(r, n), todo))
	}
	if (alIsPair(__xar_m) && func() bool { _, ok := alHead(__xar_m).(ProtocolSelect); return ok }() && func() bool { _, ok := alTail(__xar_m).(ProtocolOffer); return ok }()) {
		l := alHead(__xar_m).(ProtocolSelect).Left
		_ = l
		r := alHead(__xar_m).(ProtocolSelect).Right
		_ = r
		m := alTail(__xar_m).(ProtocolOffer).Left
		_ = m
		n := alTail(__xar_m).(ProtocolOffer).Right
		_ = n
		return alCons(alCons(l, m), alCons(alCons(r, n), todo))
	}
	return alSym("mismatch")
}

// Explore the product only once per pair; cycles and different node numbering are allowed.
// local
func dualWork(a Protocol, b Protocol, todo []struct{ Head int64; Tail int64 }, seen map[int64]map[int64]bool) bool {
	if (todo == nil) {
		return true
	} else {
		edge := alHead(todo)
		i := alHead(edge)
		j := alTail(edge)
		var row map[int64]bool = alMapGetOr(seen, i, map[any]any{})
		if alHas(row, j) {
			return dualWork(a, b, alTail(todo), seen)
		} else {
			next := dualEdges(alAt(a, i), alAt(b, j), alTail(todo))
			if symbolp(next) {
				return nil
			} else {
				return dualWork(a, b, next, alPut(seen, i, alPut(row, j, true)))
			}
		}
	}
}

// Validate both graphs and check exact duality at their initial states.
func protocolCompatibleP(a Protocol, b Protocol) bool {
	na := alLen(a)
	nb := alLen(b)
	return alAnd(
		(na > 0),
		func() any {
			return alAnd(
				(nb > 0),
				func() any {
					return alAnd(
						validNodes(a, 0, na),
						func() any {
							return alAnd(
								validNodes(b, 0, nb),
								func() any {
									return dualWork(a, b, []any{alCons(0, 0)}, map[any]any{})
								},
							)
						},
					)
				},
			)
		},
	)
}

// Exact duals with positive credit capacity can step until end under credited
// session lanes (session-spawn-bounded). This checks descriptors, not callbacks.
func protocolDeadlockFreeP(a Protocol, b Protocol, capacity int64) bool {
	return alAnd((capacity > 0), func() any { return protocolCompatibleP(a, b) })
}

