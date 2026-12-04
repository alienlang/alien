// [Alien pure view (go) | 37 fns, 3 structs | 29 effectful]
// effects: spawn=3
package acr_cluster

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
	default:
		return 0
	}
}
func alSub(s any, i, j int64) any {
	switch x := s.(type) {
	case string:
		return x[i:j]
	case []any:
		return x[i:j]
	default:
		return nil
	}
}
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alIsPair(x any) bool { _, ok := x.(AlPair); return ok }
func alGet(m map[any]any, k any) any { return m[k] }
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
func alDel(m map[any]any, k any) map[any]any {
	out := make(map[any]any, len(m))
	for mk, mv := range m { if mk != k { out[mk] = mv } }
	return out
}
func alAssert(ok bool, kind string) { if !ok { panic(kind + " contract failed") } }
func alRecvTimeout(ms int64) any { _ = ms; return nil }

// module acr_cluster

// export: clusternode, clustertlslistener, clusterregmsg, demonitor, cluster-start, cluster-reg-pid, cluster-connect, cluster-register, cluster-whereis, cluster-unregister, cluster-nodes, cluster-stop, cluster-tls-listen, cluster-tls-port, cluster-tls-stop, cluster-tls-connect-pinned, cluster-tls-send, cluster-tls-close

// import acr_net as net

// import acr_tls as tls

// Opaque actor handle stored in the cluster registry (the registry only monitors and returns it).
type RegTargetPid = AlPid[AlSym]

// Serializable name->pid entry used during peer synchronization.
type RegAlistEntry = struct{ Head string; Tail []RegTargetPid }

// Reply messages sent back to local cluster-* callers.
type RegCallerReply = struct{ Head AlSym; Tail []any /* bool | *RegTargetPid | []int64 */ }

// Messages accepted by a cluster registry coordinator actor (local commands and peer gossip).
type ClusterRegMsg interface {
	isClusterRegMsg()
}

type RegCmdRegister struct {
	ReplyTo AlPid[RegCallerReply]
	Name string
	TargetPid RegTargetPid
}

func (RegCmdRegister) isClusterRegMsg() {}

type RegCmdWhereis struct {
	ReplyTo AlPid[RegCallerReply]
	Name string
}

func (RegCmdWhereis) isClusterRegMsg() {}

type RegCmdUnregister struct {
	ReplyTo AlPid[RegCallerReply]
	Name string
}

func (RegCmdUnregister) isClusterRegMsg() {}

type RegCmdNodes struct {
	ReplyTo AlPid[RegCallerReply]
}

func (RegCmdNodes) isClusterRegMsg() {}

type RegCmdAddPeer struct {
	ReplyTo AlPid[RegCallerReply]
	PeerNid int64
	PeerHost string
	PeerRegPid AlPid[ClusterRegMsg]
}

func (RegCmdAddPeer) isClusterRegMsg() {}

type RegCmdStop struct {
	ReplyTo AlPid[RegCallerReply]
}

func (RegCmdStop) isClusterRegMsg() {}

type RegPeerHello struct {
	FromNid int64
	FromHost string
	FromPort int64
	FromReg AlPid[ClusterRegMsg]
	FromAlist []RegAlistEntry
	Waiter AlPid[RegCallerReply]
}

func (RegPeerHello) isClusterRegMsg() {}

type RegPeerHelloAck struct {
	FromNid int64
	FromReg AlPid[ClusterRegMsg]
	FromAlist []RegAlistEntry
	Waiter AlPid[RegCallerReply]
}

func (RegPeerHelloAck) isClusterRegMsg() {}

type RegPeerReg struct {
	Name string
	TargetPid RegTargetPid
}

func (RegPeerReg) isClusterRegMsg() {}

type RegPeerUnreg struct {
	Name string
	TargetPid RegTargetPid
}

func (RegPeerUnreg) isClusterRegMsg() {}

// Handle to a running local ACR cluster registry node.
type ClusterNode struct {
	NodeId int64
	Port int64
	RegPid AlPid[ClusterRegMsg]
}

func makeClusternode(nodeId int64, port int64, regPid AlPid[ClusterRegMsg]) ClusterNode {
	return ClusterNode{NodeId: nodeId, Port: port, RegPid: regPid}
}

// Handle to a running TLS 1.3 encrypted inter-node RPC listener.
type ClusterTlsListener struct {
	Lfd int64
	Port int64
	CertDer string
	PubKey string
	SrvPid AlPid[AlSym]
}

func makeClustertlslistener(lfd int64, port int64, certDer string, pubKey string, srvPid AlPid[AlSym]) ClusterTlsListener {
	return ClusterTlsListener{Lfd: lfd, Port: port, CertDer: certDer, PubKey: pubKey, SrvPid: srvPid}
}

// Frame read result pairing the updated TLS connection with payload and buffered tail bytes.
type TlsReadChunk = struct{ Head tls.Tlsconnection; Tail struct{ Head string; Tail string } }

// Non-inlinable hook stub rewritten by src/xa_acr_pass.aln to (call.rt (sym rt_acr_demonitor) ref).
// Calls (self) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// !caps: !actors
func __acr_rt_demonitor(ref int64) bool {
	_s := self()
	if alTruthy(pidp(_s)) {
		return (ref >= 0)
	} else {
		panic("non-exhaustive")
	}
}

// Cancel an active remote monitor by reference so subsequent :DOWN notifications are dropped.
// !caps: !actors
func demonitor(ref int64) bool {
	return __acr_rt_demonitor(ref)
}

// Convert a name->pid registry map into a serializable list of (list name pid) entries.
// local
func namesToAlistLoop(ks []string, names map[string]RegTargetPid, acc []RegAlistEntry) []RegAlistEntry {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		if alHas(names, k) {
			return namesToAlistLoop(alTail(ks), names, alCons(alCons(k, alCons(alGet(names, k), nil)), acc))
		} else {
			return namesToAlistLoop(alTail(ks), names, acc)
		}
	}
}

// Serialize all active registry name bindings for initial peer synchronization.
// local
func namesToAlist(names map[string]RegTargetPid) []RegAlistEntry {
	return namesToAlistLoop(mapKeys(names), names, nil)
}

// Broadcast a wire message to every connected peer registry actor in peers.
// local
// !caps: (!actors !try)
func broadcastPeersLoop[M any](ks []int64, peers map[int64]AlPid[M], msg M) bool {
	if (ks == nil) {
		return true
	} else {
		nid := alHead(ks)
		if alHas(peers, nid) {
			pp := alGet(peers, nid)
			xaTry(
				func() any {
					return send(pp, msg)
				},
			)
		}
		return broadcastPeersLoop(alTail(ks), peers, msg)
	}
}

// Best-effort broadcast to all peer registry actors without failing on a racing disconnect.
// local
// !caps: (!actors !try)
func broadcastPeers[M any](peers map[int64]AlPid[M], msg M) bool {
	return broadcastPeersLoop(mapKeys(peers), peers, msg)
}

// Demonitor every remote monitor ref stored in a string->ref map.
// local
// !caps: !actors
func demonitorStrRefs(ks []string, m map[string]int64) bool {
	if (ks == nil) {
		return true
	} else {
		k := alHead(ks)
		if alHas(m, k) {
			demonitor(alGet(m, k))
		}
		return demonitorStrRefs(alTail(ks), m)
	}
}

// Demonitor every remote monitor ref stored in an i64->ref map.
// local
// !caps: !actors
func demonitorI64Refs(ks []int64, m map[int64]int64) bool {
	if (ks == nil) {
		return true
	} else {
		k := alHead(ks)
		if alHas(m, k) {
			demonitor(alGet(m, k))
		}
		return demonitorI64Refs(alTail(ks), m)
	}
}

// Collect all registered names currently bound to target-pid.
// local
func findNamesForPid(ks []string, names map[string]RegTargetPid, target RegTargetPid, acc []string) []string {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		if (alHas(names, k) && alEqual(alGet(names, k), target)) {
			return findNamesForPid(alTail(ks), names, target, alCons(k, acc))
		} else {
			return findNamesForPid(alTail(ks), names, target, acc)
		}
	}
}

// Remove a list of names from names and broadcast peer-unreg notices for dead-pid.
// local
// !caps: (!actors !try)
func evictNamesLoop(ks []string, names map[string]RegTargetPid, peers map[int64]AlPid[ClusterRegMsg], deadPid RegTargetPid) map[string]RegTargetPid {
	if (ks == nil) {
		return names
	} else {
		k := alHead(ks)
		broadcastPeers(peers, RegPeerUnreg{Name: k, TargetPid: deadPid})
		return evictNamesLoop(alTail(ks), alDel(names, k), peers, deadPid)
	}
}

// Install a monitor on target-pid (local or remote) and update name/monitor tracking maps.
// Returns (vec names2 rmon-names2 name-rmons2).
// local
// !caps: (!actors !dyn)
func regBindName(name string, target RegTargetPid, names map[string]RegTargetPid, rmonNames map[int64]string, nameRmons map[string]int64) []any {
	hadOld := alHas(nameRmons, name)
	oldRef := func() any { if alTruthy(hadOld) { return alGet(nameRmons, name) }; return 0 }()
	_dm := func() any { if alTruthy(hadOld) { return demonitor(oldRef) }; return nil }()
	rmonNames1 := func() any { if alTruthy(hadOld) { return alDel(rmonNames, oldRef) }; return rmonNames }()
	nameRmons1 := func() any { if alTruthy(hadOld) { return alDel(nameRmons, name) }; return nameRmons }()
	mref := monitor(target)
	names2 := alPut(names, name, target)
	if numberp(mref) {
		var r int64 = alWrap((mref + 0))
		return []any{names2, alPut(rmonNames1, r, name), alPut(nameRmons1, name, r)}
	} else {
		return []any{names2, rmonNames1, nameRmons1}
	}
}

// Merge a synced (list (list name pid) ...) alist from a peer into local registry state.
// local
// !caps: (!actors !dyn)
func regMergeAlist(entries []RegAlistEntry, names map[string]RegTargetPid, rmonNames map[int64]string, nameRmons map[string]int64) []any {
	if (entries == nil) {
		return []any{names, rmonNames, nameRmons}
	} else {
		ent := alHead(entries)
		if (pairp(ent) &&
			stringp(alHead(ent)) &&
			pairp(alTail(ent)) &&
			alTruthy(pidp(alHead(alTail(ent))))) {
			nm := alHead(ent)
			tp := alHead(alTail(ent))
			upd := regBindName(nm, tp, names, rmonNames, nameRmons)
			return regMergeAlist(alTail(entries), alAt(upd, 0), alAt(upd, 1), alAt(upd, 2))
		} else {
			return regMergeAlist(alTail(entries), names, rmonNames, nameRmons)
		}
	}
}

// Add or replace a peer registry actor entry, installing a remote monitor on peer-reg-pid.
// Returns (vec peers2 peer-rmons2 node-rmons2).
// local
// !caps: (!actors !dyn)
func regTrackPeer(peerNid int64, peerReg AlPid[ClusterRegMsg], peers map[int64]AlPid[ClusterRegMsg], peerRmons map[int64]int64, nodeRmons map[int64]int64) []any {
	hadOld := alHas(nodeRmons, peerNid)
	oldRef := func() any { if alTruthy(hadOld) { return alGet(nodeRmons, peerNid) }; return 0 }()
	_dm := func() any { if alTruthy(hadOld) { return demonitor(oldRef) }; return nil }()
	peerRmons1 := func() any { if alTruthy(hadOld) { return alDel(peerRmons, oldRef) }; return peerRmons }()
	nodeRmons1 := func() any { if alTruthy(hadOld) { return alDel(nodeRmons, peerNid) }; return nodeRmons }()
	peers1 := alPut(peers, peerNid, peerReg)
	mref := monitor(peerReg)
	if numberp(mref) {
		var r int64 = alWrap((mref + 0))
		return []any{peers1, alPut(peerRmons1, r, peerNid), alPut(nodeRmons1, peerNid, r)}
	} else {
		return []any{peers1, peerRmons1, nodeRmons1}
	}
}

// Erase the message-type parameter of a pid for storage in the heterogeneous named registry.
// The registry never sends user messages to registered pids; it only monitors and returns them.
// local
func regErasePid[M any](p AlPid[M]) RegTargetPid {
	return nth(0, []any{p, alSym("pid")})
}

// Main registry actor event loop handling local commands, peer gossip, and :DOWN eviction.
// local
// !caps: (!net !actors !try !dyn)
func regLoop(myNid int64, myPort int64, names map[string]RegTargetPid, peers map[int64]AlPid[ClusterRegMsg], rmonNames map[int64]string, nameRmons map[string]int64, peerRmons map[int64]int64, nodeRmons map[int64]int64) AlSym {
	msg := recv()
	if pairp(msg) {
		tag := alHead(msg)
		if alEq(tag, alSym("down")) {
			deadPid := nth(1, msg)
			victims := func() any { if alTruthy(pidp(deadPid)) { return findNamesForPid(mapKeys(names), names, deadPid, nil) }; return nil }()
			names2 := func() any { if (victims == nil) { return names }; return evictNamesLoop(victims, names, peers, deadPid) }()
			return regLoop(myNid, myPort, names2, peers, rmonNames, nameRmons, peerRmons, nodeRmons)
		} else if alEq(tag, alSym(":down")) {
			ref := nth(1, msg)
			deadPid := nth(2, msg)
			isName := (numberp(ref) && alHas(rmonNames, ref))
			nm := func() any { if alTruthy(isName) { return alGet(rmonNames, ref) }; return "" }()
			rmonNames1 := func() any { if alTruthy(isName) { return alDel(rmonNames, ref) }; return rmonNames }()
			evictNm := alAnd(isName, func() any { return (alHas(names, nm) && alEqual(alGet(names, nm), deadPid)) })
			names1 := func() any { if alTruthy(evictNm) { return alDel(names, nm) }; return names }()
			nameRmons1 := func() any { if alTruthy(evictNm) { return alDel(nameRmons, nm) }; return nameRmons }()
			isPeer := (numberp(ref) && alHas(peerRmons, ref))
			pnid := func() any { if alTruthy(isPeer) { return alGet(peerRmons, ref) }; return -1 }()
			peerRmons1 := func() any { if alTruthy(isPeer) { return alDel(peerRmons, ref) }; return peerRmons }()
			peers1 := func() any { if (alTruthy(isPeer) && alHas(peers, pnid) && alEqual(alGet(peers, pnid), deadPid)) { return alDel(peers, pnid) }; return peers }()
			nodeRmons1 := func() any { if (alTruthy(isPeer) && alHas(nodeRmons, pnid) && (alGet(nodeRmons, pnid) == ref)) { return alDel(nodeRmons, pnid) }; return nodeRmons }()
			return regLoop(myNid, myPort, names1, peers1, rmonNames1, nameRmons1, peerRmons1, nodeRmons1)
		} else {
			return regLoop(myNid, myPort, names, peers, rmonNames, nameRmons, peerRmons, nodeRmons)
		}
	} else if alTruthy(clusterregmsgP(msg)) {
		__xar_m := msg
		if __xar_v, ok := __xar_m.(RegCmdRegister); ok {
			replyTo := __xar_v.ReplyTo
			_ = replyTo
			nm := __xar_v.Name
			_ = nm
			tp := __xar_v.TargetPid
			_ = tp
			upd := regBindName(nm, tp, names, rmonNames, nameRmons)
			names2 := alAt(upd, 0)
			rmonNames2 := alAt(upd, 1)
			nameRmons2 := alAt(upd, 2)
			broadcastPeers(peers, RegPeerReg{Name: nm, TargetPid: tp})
			send(replyTo, []any{alSym("reg-ok"), true})
			return regLoop(myNid, myPort, names2, peers, rmonNames2, nameRmons2, peerRmons, nodeRmons)
		}
		if __xar_v, ok := __xar_m.(RegCmdWhereis); ok {
			replyTo := __xar_v.ReplyTo
			_ = replyTo
			nm := __xar_v.Name
			_ = nm
			res := func() any { if alHas(names, nm) { return alGet(names, nm) }; return nil }()
			send(replyTo, []any{alSym("whereis-reply"), res})
			return regLoop(myNid, myPort, names, peers, rmonNames, nameRmons, peerRmons, nodeRmons)
		}
		if __xar_v, ok := __xar_m.(RegCmdUnregister); ok {
			replyTo := __xar_v.ReplyTo
			_ = replyTo
			nm := __xar_v.Name
			_ = nm
			had := alHas(names, nm)
			oldPid := func() any { if alTruthy(had) { return alGet(names, nm) }; return self() }()
			hadR := alHas(nameRmons, nm)
			oldRef := func() any { if alTruthy(hadR) { return alGet(nameRmons, nm) }; return 0 }()
			_dm := func() any { if alTruthy(hadR) { return demonitor(oldRef) }; return nil }()
			names2 := func() any { if alTruthy(had) { return alDel(names, nm) }; return names }()
			rmonNames2 := func() any { if alTruthy(hadR) { return alDel(rmonNames, oldRef) }; return rmonNames }()
			nameRmons2 := func() any { if alTruthy(hadR) { return alDel(nameRmons, nm) }; return nameRmons }()
			if alTruthy(had) {
				broadcastPeers(peers, RegPeerUnreg{Name: nm, TargetPid: oldPid})
			}
			send(replyTo, []any{alSym("unreg-ok"), had})
			return regLoop(myNid, myPort, names2, peers, rmonNames2, nameRmons2, peerRmons, nodeRmons)
		}
		if __xar_v, ok := __xar_m.(RegCmdNodes); ok {
			replyTo := __xar_v.ReplyTo
			_ = replyTo
			send(replyTo, []any{alSym("nodes-reply"), alCons(myNid, mapKeys(peers))})
			return regLoop(myNid, myPort, names, peers, rmonNames, nameRmons, peerRmons, nodeRmons)
		}
		if __xar_v, ok := __xar_m.(RegCmdAddPeer); ok {
			replyTo := __xar_v.ReplyTo
			_ = replyTo
			peerNid := __xar_v.PeerNid
			_ = peerNid
			peerHost := __xar_v.PeerHost
			_ = peerHost
			peerReg := __xar_v.PeerRegPid
			_ = peerReg
			pupd := regTrackPeer(peerNid, peerReg, peers, peerRmons, nodeRmons)
			peers2 := alAt(pupd, 0)
			peerRmons2 := alAt(pupd, 1)
			nodeRmons2 := alAt(pupd, 2)
			xaTry(
				func() any {
					return send(
						peerReg,
						RegPeerHello{FromNid: myNid, FromHost: peerHost, FromPort: myPort, FromReg: self(), FromAlist: namesToAlist(names), Waiter: replyTo},
					)
				},
			)
			return regLoop(myNid, myPort, names, peers2, rmonNames, nameRmons, peerRmons2, nodeRmons2)
		}
		if __xar_v, ok := __xar_m.(RegPeerHello); ok {
			fromNid := __xar_v.FromNid
			_ = fromNid
			fromHost := __xar_v.FromHost
			_ = fromHost
			fromPort := __xar_v.FromPort
			_ = fromPort
			fromReg := __xar_v.FromReg
			_ = fromReg
			fromAlist := __xar_v.FromAlist
			_ = fromAlist
			waiter := __xar_v.Waiter
			_ = waiter
			_conn := func() any {
				if ((!(alHas(peers, fromNid))) && stringp(fromHost) && numberp(fromPort) && (fromPort > 0)) {
					return xaTry(
						func() any {
							return nodeConnect(fromNid, fromHost, fromPort)
						},
					)
				} else {
					return nil
				}
			}()
			pupd := regTrackPeer(fromNid, fromReg, peers, peerRmons, nodeRmons)
			peers2 := alAt(pupd, 0)
			peerRmons2 := alAt(pupd, 1)
			nodeRmons2 := alAt(pupd, 2)
			mupd := regMergeAlist(fromAlist, names, rmonNames, nameRmons)
			names2 := alAt(mupd, 0)
			rmonNames2 := alAt(mupd, 1)
			nameRmons2 := alAt(mupd, 2)
			xaTry(
				func() any {
					return send(
						fromReg,
						RegPeerHelloAck{FromNid: myNid, FromReg: self(), FromAlist: namesToAlist(names), Waiter: waiter},
					)
				},
			)
			return regLoop(myNid, myPort, names2, peers2, rmonNames2, nameRmons2, peerRmons2, nodeRmons2)
		}
		if __xar_v, ok := __xar_m.(RegPeerHelloAck); ok {
			_fromNid := __xar_v.FromNid
			_ = _fromNid
			_fromReg := __xar_v.FromReg
			_ = _fromReg
			fromAlist := __xar_v.FromAlist
			_ = fromAlist
			waiter := __xar_v.Waiter
			_ = waiter
			mupd := regMergeAlist(fromAlist, names, rmonNames, nameRmons)
			names2 := alAt(mupd, 0)
			rmonNames2 := alAt(mupd, 1)
			nameRmons2 := alAt(mupd, 2)
			if alTruthy(pidp(waiter)) {
				send(waiter, []any{alSym("peer-connected"), true})
			}
			return regLoop(myNid, myPort, names2, peers, rmonNames2, nameRmons2, peerRmons, nodeRmons)
		}
		if __xar_v, ok := __xar_m.(RegPeerReg); ok {
			nm := __xar_v.Name
			_ = nm
			tp := __xar_v.TargetPid
			_ = tp
			upd := regBindName(nm, tp, names, rmonNames, nameRmons)
			return regLoop(myNid, myPort, alAt(upd, 0), peers, alAt(upd, 1), alAt(upd, 2), peerRmons, nodeRmons)
		}
		if __xar_v, ok := __xar_m.(RegPeerUnreg); ok {
			nm := __xar_v.Name
			_ = nm
			tp := __xar_v.TargetPid
			_ = tp
			matches := (alHas(names, nm) && alEqual(alGet(names, nm), tp))
			hadR := alAnd(matches, func() any { return alHas(nameRmons, nm) })
			oldRef := func() any { if alTruthy(hadR) { return alGet(nameRmons, nm) }; return 0 }()
			_dm := func() any { if alTruthy(hadR) { return demonitor(oldRef) }; return nil }()
			names2 := func() any { if alTruthy(matches) { return alDel(names, nm) }; return names }()
			rmonNames2 := func() any { if alTruthy(hadR) { return alDel(rmonNames, oldRef) }; return rmonNames }()
			nameRmons2 := func() any { if alTruthy(hadR) { return alDel(nameRmons, nm) }; return nameRmons }()
			return regLoop(myNid, myPort, names2, peers, rmonNames2, nameRmons2, peerRmons, nodeRmons)
		}
		if __xar_v, ok := __xar_m.(RegCmdStop); ok {
			replyTo := __xar_v.ReplyTo
			_ = replyTo
			demonitorStrRefs(mapKeys(nameRmons), nameRmons)
			demonitorI64Refs(mapKeys(nodeRmons), nodeRmons)
			send(replyTo, []any{alSym("stopped"), true})
			return alSym("stopped")
		}
		panic("non-exhaustive")
	} else {
		return regLoop(myNid, myPort, names, peers, rmonNames, nameRmons, peerRmons, nodeRmons)
	}
}

// Start a local ACR distributed node listener on (node-id, port) and spawn its registry actor.
// !caps: (!net !actors !try !dyn)
func clusterStart(nodeId int64, port int64) ClusterNode {
	nodeListen(nodeId, port)
	parent := self()
	rpid := spawn(
		func() any {
			send(parent, []any{alSym("reg-ready"), self()})
			return regLoop(
				nodeId,
				port,
				map[any]any{},
				map[any]any{},
				map[any]any{},
				map[any]any{},
				map[any]any{},
				map[any]any{},
			)
		},
		nil,
	)
	__xar_msg := alRecvTimeout(5000) // recv-match
	if __xar_msg == nil {
		panic("cluster-start: registry startup timeout")
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if (alIsPair(__xar_m) &&
			(alHead(__xar_m) == alSym("reg-ready")) &&
			(alIsPair(alTail(__xar_m)) && (alTail(alTail(__xar_m)) == nil))) {
			p := alHead(alTail(__xar_m))
			_ = p
			return makeClusternode(nodeId, port, p)
		}
		panic("non-exhaustive")
	}
}

// Return the registry coordinator actor pid of a running ClusterNode.
func clusterRegPid(cluster ClusterNode) AlPid[ClusterRegMsg] {
	return clusternodeRegPid(cluster)
}

// Connect this cluster node to a remote peer node, install bidirectional remote monitors, and sync names.
// !caps: (!net !actors !dyn)
func clusterConnect(cluster ClusterNode, peerNodeId int64, host string, peerPort int64, peerRegPid AlPid[ClusterRegMsg]) bool {
	nodeConnect(peerNodeId, host, peerPort)
	send(
		clusternodeRegPid(cluster),
		RegCmdAddPeer{ReplyTo: self(), PeerNid: peerNodeId, PeerHost: host, PeerRegPid: peerRegPid},
	)
	__xar_msg := alRecvTimeout(5000) // recv-match
	if __xar_msg == nil {
		return nil
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if (alIsPair(__xar_m) &&
			(alHead(__xar_m) == alSym("peer-connected")) &&
			(alIsPair(alTail(__xar_m)) && (alTail(alTail(__xar_m)) == nil))) {
			ok := alHead(alTail(__xar_m))
			_ = ok
			return (!(ok == nil))
		}
		panic("non-exhaustive")
	}
}

// Register target-pid under global cluster name, replicating to peers and monitoring target-pid for exit.
// !caps: (!actors !dyn)
func clusterRegister[M any](cluster ClusterNode, name string, targetPid AlPid[M]) bool {
	send(
		clusternodeRegPid(cluster),
		RegCmdRegister{ReplyTo: self(), Name: name, TargetPid: regErasePid(targetPid)},
	)
	__xar_msg := alRecvTimeout(5000) // recv-match
	if __xar_msg == nil {
		return nil
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if (alIsPair(__xar_m) &&
			(alHead(__xar_m) == alSym("reg-ok")) &&
			(alIsPair(alTail(__xar_m)) && (alTail(alTail(__xar_m)) == nil))) {
			ok := alHead(alTail(__xar_m))
			_ = ok
			return (!(ok == nil))
		}
		panic("non-exhaustive")
	}
}

// Look up the live pid (local or remote) registered under name across the cluster, or return nil.
// !caps: (!actors !dyn)
func clusterWhereis[M any](cluster ClusterNode, name string) *AlPid[M] {
	send(clusternodeRegPid(cluster), RegCmdWhereis{ReplyTo: self(), Name: name})
	__xar_msg := alRecvTimeout(5000) // recv-match
	if __xar_msg == nil {
		return nil
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if (alIsPair(__xar_m) &&
			(alHead(__xar_m) == alSym("whereis-reply")) &&
			(alIsPair(alTail(__xar_m)) && (alTail(alTail(__xar_m)) == nil))) {
			res := alHead(alTail(__xar_m))
			_ = res
			if alTruthy(pidp(res)) {
				return res
			} else {
				panic("non-exhaustive")
			}
		}
		panic("non-exhaustive")
	}
}

// Remove name from the cluster registry and propagate unregistration to connected peers.
// !caps: (!actors !dyn)
func clusterUnregister(cluster ClusterNode, name string) bool {
	send(clusternodeRegPid(cluster), RegCmdUnregister{ReplyTo: self(), Name: name})
	__xar_msg := alRecvTimeout(5000) // recv-match
	if __xar_msg == nil {
		return nil
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if (alIsPair(__xar_m) &&
			(alHead(__xar_m) == alSym("unreg-ok")) &&
			(alIsPair(alTail(__xar_m)) && (alTail(alTail(__xar_m)) == nil))) {
			ok := alHead(alTail(__xar_m))
			_ = ok
			return (!(ok == nil))
		}
		panic("non-exhaustive")
	}
}

// Return the list of currently connected live cluster node IDs (including this node).
// !caps: (!actors !dyn)
func clusterNodes(cluster ClusterNode) []int64 {
	send(clusternodeRegPid(cluster), RegCmdNodes{ReplyTo: self()})
	__xar_msg := alRecvTimeout(5000) // recv-match
	if __xar_msg == nil {
		return []any{clusternodeNodeId(cluster)}
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if (alIsPair(__xar_m) &&
			(alHead(__xar_m) == alSym("nodes-reply")) &&
			(alIsPair(alTail(__xar_m)) && (alTail(alTail(__xar_m)) == nil))) {
			ns := alHead(alTail(__xar_m))
			_ = ns
			return ns
		}
		panic("non-exhaustive")
	}
}

// Cleanly stop the local cluster registry actor and cancel its active remote monitors.
// !caps: (!actors !dyn)
func clusterStop(cluster ClusterNode) bool {
	send(clusternodeRegPid(cluster), RegCmdStop{ReplyTo: self()})
	__xar_msg := alRecvTimeout(5000) // recv-match
	if __xar_msg == nil {
		return nil
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if (alIsPair(__xar_m) &&
			(alHead(__xar_m) == alSym("stopped")) &&
			(alIsPair(alTail(__xar_m)) && (alTail(alTail(__xar_m)) == nil))) {
			ok := alHead(alTail(__xar_m))
			_ = ok
			return (!(ok == nil))
		}
		panic("non-exhaustive")
	}
}

// Encode an unsigned 32-bit frame length in big-endian byte order.
// local
func tlsEncodeU32Be(n int64) string {
	return alCat(bytesByte((alShr(n, 24) & 255)), bytesByte((alShr(n, 16) & 255)), bytesByte((alShr(n, 8) & 255)), bytesByte((n & 255)))
}

// Decode a 4-byte big-endian unsigned integer from the front of s.
// local
func tlsDecodeU32Be(s string) int64 {
	return (alWrap(alShl(alAt(s, 0), 24)) | (alWrap(alShl(alAt(s, 1), 16)) | (alWrap(alShl(alAt(s, 2), 8)) | alAt(s, 3))))
}

// Gather decrypted records in reverse order, then join once. Keep only the final record's suffix
// as the next frame's buffer. Bound consecutive empty records, which do not advance the frame.
// local
// !caps: !io
func tlsReadChunks(conn tls.Tlsconnection, want int64, timeoutMs int64, parts []string, emptyLeft int64) *TlsReadChunk {
	rd := tls.acrTlsRead(conn, timeoutMs)
	if (rd == nil) {
		return nil
	} else if alEq(alTail(rd), alSym("eof")) {
		return nil
	} else {
		var chunk string = alTail(rd)
		n := alLen(chunk)
		next := alHead(rd)
		if (n == 0) {
			if (emptyLeft == 0) {
				return nil
			} else {
				return tlsReadChunks(next, want, timeoutMs, parts, alWrap((emptyLeft - 1)))
			}
		} else if (n < want) {
			return tlsReadChunks(next, alWrap((want - n)), timeoutMs, alCons(chunk, parts), 16)
		} else {
			piece := func() any { if (want == n) { return chunk }; return alSub(chunk, 0, want) }()
			rest := func() any { if (want == n) { return "" }; return alSub(chunk, want, n) }()
			payload := func() any { if (parts == nil) { return piece }; return bytesConcat(reverse(alCons(piece, parts))) }()
			return alCons(next, alCons(payload, rest))
		}
	}
}

// Consume an already-buffered frame without joining or copying bytes beyond its end.
// local
// !caps: !io
func tlsReadExact(conn tls.Tlsconnection, want int64, timeoutMs int64, acc string) *TlsReadChunk {
	n := alLen(acc)
	if (want == n) {
		return alCons(conn, alCons(acc, ""))
	} else if (want == 0) {
		return alCons(conn, alCons("", acc))
	} else if (want < n) {
		return alCons(conn, alCons(alSub(acc, 0, want), alSub(acc, want, n)))
	} else {
		return tlsReadChunks(
			conn,
			alWrap((want - n)),
			timeoutMs,
			func() any { if (n == 0) { return nil }; return []any{acc} }(),
			16,
		)
	}
}

// Read one length-prefixed frame ([u32-be len][payload], max 4 MiB) over TLS 1.3.
// Caller retains ownership of conn on nil and must close it.
// local
// !caps: !io
func tlsReadFrame(conn tls.Tlsconnection, timeoutMs int64, buf string) *TlsReadChunk {
	hdr := tlsReadExact(conn, 4, timeoutMs, buf)
	if (hdr == nil) {
		return nil
	} else {
		conn1 := alHead(hdr)
		hlenStr := alHead(alTail(hdr))
		rest1 := alTail(alTail(hdr))
		plen := tlsDecodeU32Be(hlenStr)
		if ((plen < 0) || (plen > 4194304)) {
			return nil
		} else {
			return tlsReadExact(conn1, plen, timeoutMs, rest1)
		}
	}
}

// Write one length-prefixed frame ([u32-be len][payload], max 4 MiB) over TLS 1.3.
// Returning nil is always terminal and closes the underlying socket (including >4 MiB errors).
// local
// !caps: !io
func tlsWriteFrame(conn tls.Tlsconnection, payload string) *tls.Tlsconnection {
	plen := alLen(payload)
	if (plen > 4194304) {
		tls.acrTlsClose(conn)
		return nil
	} else {
		return tls.acrTlsWrite(conn, alCat(tlsEncodeU32Be(plen), payload))
	}
}

// Serve persistent length-prefixed encrypted RPC frames on one accepted TLS 1.3 connection.
// Closes the accepted socket on EOF, read/frame errors, handler exceptions, and >4 MiB replies.
// local
// !caps: (!io !try !dyn)
func tlsConnLoop(conn tls.Tlsconnection, handler func(string) string, buf string) bool {
	fr := tlsReadFrame(conn, 30000, buf)
	if (fr == nil) {
		return tls.acrTlsClose(conn)
	} else {
		conn1 := alHead(fr)
		req := alHead(alTail(fr))
		rest := alTail(alTail(fr))
		hr := xaTry(
			func() any {
				return handler(req)
			},
		)
		if (!(vecp(hr) && alEq(alAt(hr, 0), alSym("ok")) && stringp(alAt(hr, 1)))) {
			tls.acrTlsClose(conn1)
			return nil
		} else {
			var resp string = alAt(hr, 1)
			conn2 := tlsWriteFrame(conn1, resp)
			if (conn2 == nil) {
				return nil
			} else {
				return tlsConnLoop(conn2, handler, rest)
			}
		}
	}
}

// Accept TLS 1.3 peer connections in a green actor loop and spawn a handler actor per tunnel.
// Continues accepting after client handshake failures (e.g. bad pin) and exits cleanly on 'stop or closed lfd.
// local
// !caps: (!io !fs-ro !actors !try !dyn)
func tlsAcceptLoop(lfd int64, certDer string, privSeed string, handler func(string) string, fastErrs int64) bool {
	stopMsg := recvTimeout(0)
	if (pairp(stopMsg) && alEq(alTail(stopMsg), alSym("stop"))) {
		return true
	} else {
		t0 := sysTimeNs()
		conn := tls.acrTlsAccept(lfd, certDer, privSeed, 60000)
		if (!(conn == nil)) {
			spawn(
				func() any {
					return tlsConnLoop(conn, handler, "")
				},
				nil,
			)
			return tlsAcceptLoop(lfd, certDer, privSeed, handler, 0)
		} else {
			stop2 := recvTimeout(0)
			elapsed := alWrap((sysTimeNs() - t0))
			if (pairp(stop2) && alEq(alTail(stop2), alSym("stop"))) {
				return true
			} else if ((elapsed < 5000000) && (fastErrs >= 8)) {
				return nil
			} else {
				return tlsAcceptLoop(
					lfd,
					certDer,
					privSeed,
					handler,
					func() any { if (elapsed < 5000000) { return alWrap((fastErrs + 1)) }; return 0 }(),
				)
			}
		}
	}
}

// Start a TLS 1.3 encrypted inter-node RPC listener (port=0 picks an ephemeral port).
// handler maps each decrypted request payload string to its response payload string.
// !caps: (!io !fs-ro !actors !try !dyn)
func clusterTlsListen(port int64, certDer string, privSeed string, handler func(string) string) ClusterTlsListener {
	pub := tls.acrTlsCertPubkey(certDer)
	if ((pub == nil) || (!(alLen(pub) == 32))) {
		panic("cluster-tls-listen: invalid Ed25519 certificate")
	} else {
		lr := net.acrTcpListen(port)
		lfd := alHead(lr)
		actualPort := alTail(lr)
		parent := self()
		spid := spawn(
			func() any {
				send(parent, []any{alSym("tls-ready"), actualPort})
				return tlsAcceptLoop(lfd, certDer, privSeed, handler, 0)
			},
			nil,
		)
		__xar_msg := alRecvTimeout(5000) // recv-match
		if __xar_msg == nil {
			net.acrTcpClose(lfd)
			panic("cluster-tls-listen: startup timeout")
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if (alIsPair(__xar_m) &&
				(alHead(__xar_m) == alSym("tls-ready")) &&
				(alIsPair(alTail(__xar_m)) && (alTail(alTail(__xar_m)) == nil))) {
				p := alHead(alTail(__xar_m))
				_ = p
				return makeClustertlslistener(lfd, p, certDer, pub, spid)
			}
			panic("non-exhaustive")
		}
	}
}

// Return the bound TCP port of a running ClusterTlsListener.
func clusterTlsPort(listener ClusterTlsListener) int64 {
	return clustertlslistenerPort(listener)
}

// Stop a running ClusterTlsListener by signaling its accept actor and closing its listening socket.
// !caps: (!io !actors)
func clusterTlsStop(listener ClusterTlsListener) bool {
	send(clustertlslistenerSrvPid(listener), alSym("stop"))
	return net.acrTcpClose(clustertlslistenerLfd(listener))
}

// Open a TLS 1.3 encrypted inter-node tunnel pinned to the peer's 32-byte Ed25519 public key.
// Rejects any non-32-byte pin or mismatched server certificate key.
// !caps: (!io !fs-ro)
func clusterTlsConnectPinned(host string, port int64, expectedPub string, timeoutMs int64) *tls.Tlsconnection {
	if (!(alLen(expectedPub) == 32)) {
		return nil
	} else {
		return tls.acrTlsConnectPinned(host, port, expectedPub, timeoutMs)
	}
}

// Send an encrypted length-prefixed payload over a TLS 1.3 tunnel and await its encrypted reply.
// Returns (cons updated-conn reply-str); nil is terminal and closes the socket cleanly on all errors/timeouts.
// !caps: !io
func clusterTlsSend(conn tls.Tlsconnection, payload string, timeoutMs int64) P {
	result := func() P {
		conn1 := tlsWriteFrame(conn, payload)
		if (conn1 == nil) {
			return nil
		} else {
			fr := tlsReadFrame(conn1, timeoutMs, "")
			if (fr == nil) {
				tls.acrTlsClose(conn1)
				return nil
			} else {
				return alCons(alHead(fr), alHead(alTail(fr)))
			}
		}
	}()
	alAssert(alTruthy(pair(tls.tlsconnection, str)), "ensures")
	return result
}

// Send TLS 1.3 close_notify and close the encrypted inter-node tunnel socket.
// !caps: !io
func clusterTlsClose(conn tls.Tlsconnection) bool {
	return tls.acrTlsClose(conn)
}

