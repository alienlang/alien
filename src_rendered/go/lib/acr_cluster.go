// [Alien pure view (go) | 44 fns, 2 structs | 37 effectful]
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
func alDel(m map[any]any, k any) map[any]any {
	out := make(map[any]any, len(m))
	for mk, mv := range m { if mk != k { out[mk] = mv } }
	return out
}
func alAssert(ok bool, kind string) { if !ok { panic(kind + " contract failed") } }
func alRecvTimeout(ms int64) any { _ = ms; return nil }

// module acr_cluster

// export: clusternode, clustertlslistener, registrypid, demonitor, cluster-start, cluster-reg-pid, cluster-connect, cluster-register, cluster-whereis, cluster-unregister, cluster-nodes, cluster-stop, cluster-tls-listen, cluster-tls-port, cluster-tls-stop, cluster-tls-connect-pinned, cluster-tls-send, cluster-tls-close

// import acr_net as net

// import acr_tls as tls

// Opaque handles in registry snapshots are monitored, not sent service messages.
type ServicePid = AlPid[AlSym]

// Wire snapshots carry rows of the form (name target-pid).
type NameSnapshot = []struct{ Head string; Tail []ServicePid }

// Registry lists are a fixed-arity protocol between trusted cookie-sharing nodes.
// Embedded handles are erased on the wire and recovered at the receiving boundary.
type RegistryPid = AlPid[[]any /* AlSym | string | int64 | ServicePid | NameSnapshot */]

// Handle to a running local ACR cluster registry node.
type ClusterNode struct {
	NodeId int64
	Port int64
	RegPid RegistryPid
}

func makeClusternode(nodeId int64, port int64, regPid RegistryPid) ClusterNode {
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

// Keep a cursor into the last decrypted record so pipelined frames do not copy its suffix.
type TlsCursor = struct{ Head string; Tail int64 }

// Frame read result pairing updated TLS state and payload with the next record cursor.
type TlsReadChunk = struct{ Head tls.Tlsconnection; Tail struct{ Head string; Tail TlsCursor } }

// Keep the name table and both directions of the remote-monitor index in step.
type RegistryNames = []any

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
func namesToAlistLoop(ks []string, names map[string]ServicePid, acc NameSnapshot) NameSnapshot {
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
func namesToAlist(names map[string]ServicePid) NameSnapshot {
	return namesToAlistLoop(mapKeys(names), names, nil)
}

// Preserve the existing heterogeneous wire lists at the gradual mailbox boundary.
// local
// !caps: (!actors !dyn)
func sendWire[M any, N any](p AlPid[M], msg N) bool {
	wire := func() any { if (0 == 1) { return alSym("wire") }; return msg }()
	send(p, wire)
	return true
}

// Keep a failed asynchronous reply or gossip send from taking down the registry.
// local
// !caps: (!actors !try !dyn)
func regSend[M any, N any](p AlPid[M], msg N) bool {
	res := xaTry(
		func() any {
			return sendWire(p, msg)
		},
	)
	return alEq(alAt(res, 0), alSym("ok"))
}

// Broadcast a wire message to every connected peer registry actor in peers.
// local
// !caps: (!actors !try !dyn)
func broadcastPeersLoop[M any](ks []int64, peers map[int64]RegistryPid, msg M) bool {
	if (ks == nil) {
		return true
	} else {
		nid := alHead(ks)
		if alHas(peers, nid) {
			regSend(alGet(peers, nid), msg)
		}
		return broadcastPeersLoop(alTail(ks), peers, msg)
	}
}

// Best-effort broadcast to all peer registry actors without failing on a racing disconnect.
// local
// !caps: (!actors !try !dyn)
func broadcastPeers[M any](peers map[int64]RegistryPid, msg M) bool {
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
func findNamesForPid(ks []string, names map[string]ServicePid, target ServicePid, acc []string) []string {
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

// Remove a binding and retire both sides of its remote-monitor index together.
// local
// !caps: !actors
func regUnbindName(name string, names map[string]ServicePid, rmonNames map[int64]string, nameRmons map[string]int64) RegistryNames {
	ref := alMapGetOr(nameRmons, name, 0)
	if (ref == 0) {
		return []any{alDel(names, name), rmonNames, nameRmons}
	} else {
		demonitor(ref)
		return []any{alDel(names, name), alDel(rmonNames, ref), alDel(nameRmons, name)}
	}
}

// Retire all bindings for an exited local actor, including any monitor index entries.
// local
// !caps: (!actors !try !dyn)
func evictNamesLoop(ks []string, names map[string]ServicePid, peers map[int64]RegistryPid, deadPid ServicePid, rmonNames map[int64]string, nameRmons map[string]int64) RegistryNames {
	if (ks == nil) {
		return []any{names, rmonNames, nameRmons}
	} else {
		k := alHead(ks)
		upd := regUnbindName(k, names, rmonNames, nameRmons)
		broadcastPeers(peers, []any{alSym("peer-unreg"), k, deadPid})
		return evictNamesLoop(alTail(ks), alAt(upd, 0), peers, deadPid, alAt(upd, 1), alAt(upd, 2))
	}
}

// Replace a binding and rearm remote monitors across reconnects. An unchanged local binding
// already has a runtime watcher, which cannot be explicitly cancelled by reference.
// local
// !caps: (!actors !dyn)
func regBindName(name string, target ServicePid, names map[string]ServicePid, rmonNames map[int64]string, nameRmons map[string]int64) RegistryNames {
	oldRef := alMapGetOr(nameRmons, name, 0)
	if ((oldRef == 0) && alEqual(alMapGetOr(names, name, nil), target)) {
		return []any{names, rmonNames, nameRmons}
	} else {
		_dm := func() any { if (oldRef > 0) { return demonitor(oldRef) }; return nil }()
		rmonNames1 := func() any { if (oldRef > 0) { return alDel(rmonNames, oldRef) }; return rmonNames }()
		nameRmons1 := func() any { if (oldRef > 0) { return alDel(nameRmons, name) }; return nameRmons }()
		mref := monitor(target)
		names2 := alPut(names, name, target)
		if numberp(mref) {
			var r int64 = alWrap((mref + 0))
			return []any{names2, alPut(rmonNames1, r, name), alPut(nameRmons1, name, r)}
		} else {
			return []any{names2, rmonNames1, nameRmons1}
		}
	}
}

// Merge a synced (list (list name pid) ...) alist from a peer into local registry state.
// local
// !caps: (!actors !dyn)
func regMergeAlist(entries NameSnapshot, names map[string]ServicePid, rmonNames map[int64]string, nameRmons map[string]int64) RegistryNames {
	if (!pairp(entries)) {
		return []any{names, rmonNames, nameRmons}
	} else {
		ent := alHead(entries)
		if (pairp(ent) &&
			stringp(alHead(ent)) &&
			pairp(alTail(ent)) &&
			alTruthy(pidp(alHead(alTail(ent)))) &&
			(alTail(alTail(ent)) == nil)) {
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
func regTrackPeer(peerNid int64, peerReg RegistryPid, peers map[int64]RegistryPid, peerRmons map[int64]int64, nodeRmons map[int64]int64) []any {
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

// Bound dynamic wire integers before passing them to fixnum operations.
// local
// !caps: !dyn
func wireIdOk[A any](field A, minVal int64, maxVal int64) bool {
	n := func() any { if (0 == 1) { return alSym("wire") }; return field }()
	return (numberp(n) && (n >= minVal) && (n <= maxVal))
}

// Main registry actor event loop handling local commands, peer gossip, and :DOWN eviction.
// local
// !caps: (!net !actors !try !dyn)
func regLoop(myNid int64, myPort int64, names map[string]ServicePid, peers map[int64]RegistryPid, rmonNames map[int64]string, nameRmons map[string]int64, peerRmons map[int64]int64, nodeRmons map[int64]int64) AlSym {
	__xar_m := recv()
	if (alIsPair(__xar_m) &&
		(alHead(__xar_m) == alSym("cmd-register")) &&
		(alIsPair(alTail(__xar_m)) &&
			(alIsPair(alTail(alTail(__xar_m))) &&
				(alIsPair(alTail(alTail(alTail(__xar_m)))) && (alTail(alTail(alTail(alTail(__xar_m)))) == nil))))) {
		replyTo := alHead(alTail(__xar_m))
		_ = replyTo
		nm := alHead(alTail(alTail(__xar_m)))
		_ = nm
		tp := alHead(alTail(alTail(alTail(__xar_m))))
		_ = tp
		if (alTruthy(pidp(replyTo)) && stringp(nm) && alTruthy(pidp(tp))) {
			upd := regBindName(nm, tp, names, rmonNames, nameRmons)
			names2 := alAt(upd, 0)
			rmonNames2 := alAt(upd, 1)
			nameRmons2 := alAt(upd, 2)
			broadcastPeers(peers, []any{alSym("peer-reg"), nm, tp})
			regSend(replyTo, []any{alSym("reg-ok"), true})
			return regLoop(myNid, myPort, names2, peers, rmonNames2, nameRmons2, peerRmons, nodeRmons)
		}
	}
	if (alIsPair(__xar_m) &&
		(alHead(__xar_m) == alSym("cmd-whereis")) &&
		(alIsPair(alTail(__xar_m)) &&
			(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
		replyTo := alHead(alTail(__xar_m))
		_ = replyTo
		nm := alHead(alTail(alTail(__xar_m)))
		_ = nm
		if (alTruthy(pidp(replyTo)) && stringp(nm)) {
			res := alMapGetOr(names, nm, nil)
			regSend(replyTo, []any{alSym("whereis-reply"), res})
			return regLoop(myNid, myPort, names, peers, rmonNames, nameRmons, peerRmons, nodeRmons)
		}
	}
	if (alIsPair(__xar_m) &&
		(alHead(__xar_m) == alSym("cmd-unregister")) &&
		(alIsPair(alTail(__xar_m)) &&
			(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
		replyTo := alHead(alTail(__xar_m))
		_ = replyTo
		nm := alHead(alTail(alTail(__xar_m)))
		_ = nm
		if (alTruthy(pidp(replyTo)) && stringp(nm)) {
			oldPid := alMapGetOr(names, nm, nil)
			upd := regUnbindName(nm, names, rmonNames, nameRmons)
			if alTruthy(pidp(oldPid)) {
				broadcastPeers(peers, []any{alSym("peer-unreg"), nm, oldPid})
			}
			regSend(replyTo, []any{alSym("unreg-ok"), pidp(oldPid)})
			return regLoop(myNid, myPort, alAt(upd, 0), peers, alAt(upd, 1), alAt(upd, 2), peerRmons, nodeRmons)
		}
	}
	if (alIsPair(__xar_m) &&
		(alHead(__xar_m) == alSym("cmd-nodes")) &&
		(alIsPair(alTail(__xar_m)) && (alTail(alTail(__xar_m)) == nil))) {
		replyTo := alHead(alTail(__xar_m))
		_ = replyTo
		if alTruthy(pidp(replyTo)) {
			regSend(replyTo, []any{alSym("nodes-reply"), alCons(myNid, mapKeys(peers))})
			return regLoop(myNid, myPort, names, peers, rmonNames, nameRmons, peerRmons, nodeRmons)
		}
	}
	if (alIsPair(__xar_m) &&
		(alHead(__xar_m) == alSym("cmd-add-peer")) &&
		(alIsPair(alTail(__xar_m)) &&
			(alIsPair(alTail(alTail(__xar_m))) &&
				(alIsPair(alTail(alTail(alTail(__xar_m)))) &&
					(alIsPair(alTail(alTail(alTail(alTail(__xar_m))))) &&
						(alTail(alTail(alTail(alTail(alTail(__xar_m))))) == nil)))))) {
		replyTo := alHead(alTail(__xar_m))
		_ = replyTo
		peerNid := alHead(alTail(alTail(__xar_m)))
		_ = peerNid
		peerHost := alHead(alTail(alTail(alTail(__xar_m))))
		_ = peerHost
		peerReg := alHead(alTail(alTail(alTail(alTail(__xar_m)))))
		_ = peerReg
		if (alTruthy(pidp(replyTo)) &&
			alTruthy(wireIdOk(peerNid, 1, 4294967294)) &&
			(!(alEqual(peerNid, myNid))) &&
			stringp(peerHost) &&
			alTruthy(pidp(peerReg))) {
			if alTruthy(regSend(
				peerReg,
				[]any{alSym("peer-hello"), myNid, peerHost, myPort, self(), namesToAlist(names), replyTo},
			)) {
				pupd := regTrackPeer(peerNid, peerReg, peers, peerRmons, nodeRmons)
				return regLoop(myNid, myPort, names, alAt(pupd, 0), rmonNames, nameRmons, alAt(pupd, 1), alAt(pupd, 2))
			} else {
				regSend(replyTo, []any{alSym("peer-connected"), nil})
				return regLoop(myNid, myPort, names, peers, rmonNames, nameRmons, peerRmons, nodeRmons)
			}
		}
	}
	if (alIsPair(__xar_m) &&
		(alHead(__xar_m) == alSym("peer-hello")) &&
		(alIsPair(alTail(__xar_m)) &&
			(alIsPair(alTail(alTail(__xar_m))) &&
				(alIsPair(alTail(alTail(alTail(__xar_m)))) &&
					(alIsPair(alTail(alTail(alTail(alTail(__xar_m))))) &&
						(alIsPair(alTail(alTail(alTail(alTail(alTail(__xar_m)))))) &&
							(alIsPair(alTail(alTail(alTail(alTail(alTail(alTail(__xar_m))))))) &&
								(alTail(alTail(alTail(alTail(alTail(alTail(alTail(__xar_m))))))) == nil)))))))) {
		fromNid := alHead(alTail(__xar_m))
		_ = fromNid
		fromHost := alHead(alTail(alTail(__xar_m)))
		_ = fromHost
		fromPort := alHead(alTail(alTail(alTail(__xar_m))))
		_ = fromPort
		fromReg := alHead(alTail(alTail(alTail(alTail(__xar_m)))))
		_ = fromReg
		fromAlist := alHead(alTail(alTail(alTail(alTail(alTail(__xar_m))))))
		_ = fromAlist
		waiter := alHead(alTail(alTail(alTail(alTail(alTail(alTail(__xar_m)))))))
		_ = waiter
		if (alTruthy(wireIdOk(fromNid, 1, 4294967294)) &&
			(!(alEqual(fromNid, myNid))) &&
			stringp(fromHost) &&
			alTruthy(wireIdOk(fromPort, 0, 65535)) &&
			alTruthy(pidp(fromReg)) &&
			(pairp(fromAlist) || (fromAlist == nil)) &&
			alTruthy(pidp(waiter))) {
			if ((!(alHas(peers, fromNid))) && (fromPort > 0)) {
				xaTry(
					func() any {
						return nodeConnect(fromNid, fromHost, fromPort)
					},
				)
			}
			if alTruthy(regSend(fromReg, []any{alSym("peer-hello-ack"), myNid, self(), namesToAlist(names), waiter})) {
				pupd := regTrackPeer(fromNid, fromReg, peers, peerRmons, nodeRmons)
				mupd := regMergeAlist(fromAlist, names, rmonNames, nameRmons)
				return regLoop(
					myNid,
					myPort,
					alAt(mupd, 0),
					alAt(pupd, 0),
					alAt(mupd, 1),
					alAt(mupd, 2),
					alAt(pupd, 1),
					alAt(pupd, 2),
				)
			} else {
				return regLoop(myNid, myPort, names, peers, rmonNames, nameRmons, peerRmons, nodeRmons)
			}
		}
	}
	if (alIsPair(__xar_m) &&
		(alHead(__xar_m) == alSym("peer-hello-ack")) &&
		(alIsPair(alTail(__xar_m)) &&
			(alIsPair(alTail(alTail(__xar_m))) &&
				(alIsPair(alTail(alTail(alTail(__xar_m)))) &&
					(alIsPair(alTail(alTail(alTail(alTail(__xar_m))))) &&
						(alTail(alTail(alTail(alTail(alTail(__xar_m))))) == nil)))))) {
		fromNid := alHead(alTail(__xar_m))
		_ = fromNid
		fromReg := alHead(alTail(alTail(__xar_m)))
		_ = fromReg
		fromAlist := alHead(alTail(alTail(alTail(__xar_m))))
		_ = fromAlist
		waiter := alHead(alTail(alTail(alTail(alTail(__xar_m)))))
		_ = waiter
		if (alTruthy(wireIdOk(fromNid, 1, 4294967294)) &&
			alTruthy(pidp(fromReg)) &&
			alHas(peers, fromNid) &&
			alEqual(fromReg, alGet(peers, fromNid)) &&
			(pairp(fromAlist) || (fromAlist == nil)) &&
			alTruthy(pidp(waiter))) {
			mupd := regMergeAlist(fromAlist, names, rmonNames, nameRmons)
			names2 := alAt(mupd, 0)
			rmonNames2 := alAt(mupd, 1)
			nameRmons2 := alAt(mupd, 2)
			regSend(waiter, []any{alSym("peer-connected"), true})
			return regLoop(myNid, myPort, names2, peers, rmonNames2, nameRmons2, peerRmons, nodeRmons)
		}
	}
	if (alIsPair(__xar_m) &&
		(alHead(__xar_m) == alSym("peer-reg")) &&
		(alIsPair(alTail(__xar_m)) &&
			(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
		nm := alHead(alTail(__xar_m))
		_ = nm
		tp := alHead(alTail(alTail(__xar_m)))
		_ = tp
		if (stringp(nm) && alTruthy(pidp(tp))) {
			upd := regBindName(nm, tp, names, rmonNames, nameRmons)
			return regLoop(myNid, myPort, alAt(upd, 0), peers, alAt(upd, 1), alAt(upd, 2), peerRmons, nodeRmons)
		}
	}
	if (alIsPair(__xar_m) &&
		(alHead(__xar_m) == alSym("peer-unreg")) &&
		(alIsPair(alTail(__xar_m)) &&
			(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
		nm := alHead(alTail(__xar_m))
		_ = nm
		tp := alHead(alTail(alTail(__xar_m)))
		_ = tp
		if (stringp(nm) && alTruthy(pidp(tp))) {
			if alEqual(alMapGetOr(names, nm, nil), tp) {
				upd := regUnbindName(nm, names, rmonNames, nameRmons)
				return regLoop(myNid, myPort, alAt(upd, 0), peers, alAt(upd, 1), alAt(upd, 2), peerRmons, nodeRmons)
			} else {
				return regLoop(myNid, myPort, names, peers, rmonNames, nameRmons, peerRmons, nodeRmons)
			}
		}
	}
	if (alIsPair(__xar_m) &&
		(alHead(__xar_m) == alSym("down")) &&
		(alIsPair(alTail(__xar_m)) &&
			(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
		deadPid := alHead(alTail(__xar_m))
		_ = deadPid
		_reason := alHead(alTail(alTail(__xar_m)))
		_ = _reason
		if alTruthy(pidp(deadPid)) {
			victims := findNamesForPid(mapKeys(names), names, deadPid, nil)
			upd := evictNamesLoop(victims, names, peers, deadPid, rmonNames, nameRmons)
			return regLoop(myNid, myPort, alAt(upd, 0), peers, alAt(upd, 1), alAt(upd, 2), peerRmons, nodeRmons)
		}
	}
	if (alIsPair(__xar_m) &&
		(alHead(__xar_m) == alSym(":down")) &&
		(alIsPair(alTail(__xar_m)) &&
			(alIsPair(alTail(alTail(__xar_m))) &&
				(alIsPair(alTail(alTail(alTail(__xar_m)))) && (alTail(alTail(alTail(alTail(__xar_m)))) == nil))))) {
		ref := alHead(alTail(__xar_m))
		_ = ref
		deadPid := alHead(alTail(alTail(__xar_m)))
		_ = deadPid
		_reason := alHead(alTail(alTail(alTail(__xar_m))))
		_ = _reason
		if (numberp(ref) && alTruthy(pidp(deadPid))) {
			nm := alMapGetOr(rmonNames, ref, "")
			evictNm := (alHas(rmonNames, ref) &&
				alEqual(alMapGetOr(nameRmons, nm, nil), ref) &&
				alEqual(alMapGetOr(names, nm, nil), deadPid))
			rmonNames1 := func() any { if alTruthy(evictNm) { return alDel(rmonNames, ref) }; return rmonNames }()
			names1 := func() any { if alTruthy(evictNm) { return alDel(names, nm) }; return names }()
			nameRmons1 := func() any { if alTruthy(evictNm) { return alDel(nameRmons, nm) }; return nameRmons }()
			pnid := alMapGetOr(peerRmons, ref, -1)
			evictPeer := ((pnid >= 0) &&
				alEqual(alMapGetOr(nodeRmons, pnid, nil), ref) &&
				alEqual(alMapGetOr(peers, pnid, nil), deadPid))
			peerRmons1 := func() any { if alTruthy(evictPeer) { return alDel(peerRmons, ref) }; return peerRmons }()
			peers1 := func() any { if alTruthy(evictPeer) { return alDel(peers, pnid) }; return peers }()
			nodeRmons1 := func() any { if alTruthy(evictPeer) { return alDel(nodeRmons, pnid) }; return nodeRmons }()
			return regLoop(myNid, myPort, names1, peers1, rmonNames1, nameRmons1, peerRmons1, nodeRmons1)
		}
	}
	if (alIsPair(__xar_m) &&
		(alHead(__xar_m) == alSym("cmd-stop")) &&
		(alIsPair(alTail(__xar_m)) && (alTail(alTail(__xar_m)) == nil))) {
		replyTo := alHead(alTail(__xar_m))
		_ = replyTo
		if alTruthy(pidp(replyTo)) {
			demonitorStrRefs(mapKeys(nameRmons), nameRmons)
			demonitorI64Refs(mapKeys(nodeRmons), nodeRmons)
			regSend(replyTo, []any{alSym("stopped"), true})
			return alSym("stopped")
		}
	}
	return regLoop(myNid, myPort, names, peers, rmonNames, nameRmons, peerRmons, nodeRmons)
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
func clusterRegPid(cluster ClusterNode) RegistryPid {
	return clusternodeRegPid(cluster)
}

// Connect this cluster node to a remote peer node, install bidirectional remote monitors, and sync names.
// !caps: (!net !actors !dyn)
func clusterConnect(cluster ClusterNode, peerNodeId int64, host string, peerPort int64, peerRegPid RegistryPid) bool {
	if (peerNodeId == clusternodeNodeId(cluster)) {
		return nil
	} else {
		nodeConnect(peerNodeId, host, peerPort)
		sendWire(
			clusternodeRegPid(cluster),
			[]any{alSym("cmd-add-peer"), self(), peerNodeId, host, peerRegPid},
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
}

// Register target-pid under global cluster name, replicating to peers and monitoring target-pid for exit.
// !caps: (!actors !dyn)
func clusterRegister[M any](cluster ClusterNode, name string, targetPid AlPid[M]) bool {
	sendWire(clusternodeRegPid(cluster), []any{alSym("cmd-register"), self(), name, targetPid})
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
	sendWire(clusternodeRegPid(cluster), []any{alSym("cmd-whereis"), self(), name})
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
	sendWire(clusternodeRegPid(cluster), []any{alSym("cmd-unregister"), self(), name})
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
	sendWire(clusternodeRegPid(cluster), []any{alSym("cmd-nodes"), self()})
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
	sendWire(clusternodeRegPid(cluster), []any{alSym("cmd-stop"), self()})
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

// Reverse the low four bytes for big-endian frame lengths using one word read or write.
// local
func tlsSwapU32(n int64) int64 {
	return (alWrap(alShl((n & 255), 24)) | (alWrap(alShl((n & 65280), 8)) | ((alShr(n, 8) & 65280) | alShr(n, 24))))
}

// Share one monotonic budget across the header and all payload fragments.
// local
// !caps: !io
func tlsFrameDeadline(timeoutMs int64) int64 {
	if (timeoutMs <= 0) {
		return timeoutMs
	} else {
		return alWrap((sysTimeNs() + alWrap((func() any { if (timeoutMs > 86400000) { return 86400000 }; return timeoutMs }() * 1000000))))
	}
}

// Round positive remaining time up for TLS reads, preserving poll and unlimited modes.
// local
// !caps: !io
func tlsFrameMsLeft(deadline int64) int64 {
	if (deadline <= 0) {
		return deadline
	} else {
		left := alWrap((deadline - sysTimeNs()))
		if (left <= 0) {
			return 0
		} else {
			return alWrap((alWrap(alDiv(alWrap((left - 1)), 1000000)) + 1))
		}
	}
}

// Read one application record without restarting the frame's timeout budget.
// local
// !caps: !io
func tlsReadBefore[R any](conn tls.Tlsconnection, deadline int64) P {
	result := func() P {
		ms := tlsFrameMsLeft(deadline)
		if ((deadline > 0) && (ms == 0)) {
			return nil
		} else {
			return tls.acrTlsRead(conn, ms)
		}
	}()
	alAssert(alTruthy(pair(tls.tlsconnection, r)), "ensures")
	return result
}

// Keep the last decrypted record only if it contains unread bytes.
// local
func tlsCursor(buf string, off int64, n int64) TlsCursor {
	if (off == n) {
		return alCons("", 0)
	} else {
		return alCons(buf, off)
	}
}

// Gather decrypted records in reverse order, then join once. Bound consecutive empty records,
// which do not advance the frame.
// local
// !caps: !io
func tlsReadChunks(conn tls.Tlsconnection, want int64, deadline int64, parts []string, emptyLeft int64) *TlsReadChunk {
	rd := tlsReadBefore(conn, deadline)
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
				return tlsReadChunks(next, want, deadline, parts, alWrap((emptyLeft - 1)))
			}
		} else if (n < want) {
			return tlsReadChunks(next, alWrap((want - n)), deadline, alCons(chunk, parts), 16)
		} else {
			piece := func() any { if (want == n) { return chunk }; return alSub(chunk, 0, want) }()
			payload := func() any { if (parts == nil) { return piece }; return bytesConcat(reverse(alCons(piece, parts))) }()
			return alCons(next, alCons(payload, tlsCursor(chunk, want, n)))
		}
	}
}

// Validate the decoded length before accumulating any payload. Consume buffered data in place.
// local
// !caps: !io
func tlsFramePayload(conn tls.Tlsconnection, deadline int64, want int64, buf string, off int64) *TlsReadChunk {
	n := alLen(buf)
	end := alWrap((off + want))
	if (want > 4194304) {
		return nil
	} else if (end <= n) {
		return alCons(conn, alCons(func() any { if (want == 0) { return "" }; return alSub(buf, off, end) }(), tlsCursor(buf, end, n)))
	} else {
		return tlsReadChunks(
			conn,
			alWrap((end - n)),
			deadline,
			func() any { if (off == n) { return nil }; return []any{alSub(buf, off, n)} }(),
			16,
		)
	}
}

// Read the length at the cursor, assembling a separate header only if split across records.
// local
// !caps: !io
func tlsFrameInBuffer(conn tls.Tlsconnection, deadline int64, buf string, off int64, emptyLeft int64) *TlsReadChunk {
	n := alLen(buf)
	have := alWrap((n - off))
	if (have >= 4) {
		return tlsFramePayload(conn, deadline, tlsSwapU32(bytesU32At(buf, off)), buf, alWrap((off + 4)))
	} else if (have > 0) {
		header := tlsReadChunks(conn, alWrap((4 - have)), deadline, []any{alSub(buf, off, n)}, 16)
		if (header == nil) {
			return nil
		} else {
			data := alTail(header)
			cursor := alTail(data)
			return tlsFramePayload(
				alHead(header),
				deadline,
				tlsSwapU32(bytesU32At(alHead(data), 0)),
				alHead(cursor),
				alTail(cursor),
			)
		}
	} else if (emptyLeft == 0) {
		return nil
	} else {
		rd := tlsReadBefore(conn, deadline)
		if ((rd == nil) || alEq(alTail(rd), alSym("eof"))) {
			return nil
		} else {
			return tlsFrameInBuffer(alHead(rd), deadline, alTail(rd), 0, alWrap((emptyLeft - 1)))
		}
	}
}

// Bound the entire frame read; nil is terminal and the caller must release the socket.
// local
// !caps: !io
func tlsReadFrame(conn tls.Tlsconnection, timeoutMs int64, cursor TlsCursor) *TlsReadChunk {
	return tlsFrameInBuffer(conn, tlsFrameDeadline(timeoutMs), alHead(cursor), alTail(cursor), 16)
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
		return tls.acrTlsWrite(conn, alCat(bytesU32(tlsSwapU32(plen)), payload))
	}
}

// Serve persistent length-prefixed encrypted RPC frames on one accepted TLS 1.3 connection.
// Closes the accepted socket on EOF, read/frame errors, handler exceptions, and >4 MiB replies.
// local
// !caps: (!io !try !dyn)
func tlsConnLoop(conn tls.Tlsconnection, handler func(string) string, cursor TlsCursor) bool {
	fr := tlsReadFrame(conn, 30000, cursor)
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
					return tlsConnLoop(conn, handler, alCons("", 0))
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
			fr := tlsReadFrame(conn1, timeoutMs, alCons("", 0))
			if (fr == nil) {
				tls.acrTlsClose(conn1)
				return nil
			} else {
				data := alTail(fr)
				cursor := alTail(data)
				if alEqual(alHead(cursor), "") {
					return alCons(alHead(fr), alHead(data))
				} else {
					tls.acrTlsClose(alHead(fr))
					return nil
				}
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

