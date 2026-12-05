// [Alien pure view (js) | 62 fns, 3 structs | 47 effectful]
// effects: spawn=4
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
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
function al_sub(s, i, j) { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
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
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

// module acr_cluster

// export: clusternode, clustertlslistener, registrypid, demonitor, cluster-start, cluster-reg-pid, cluster-connect, cluster-register, cluster-whereis, cluster-unregister, cluster-nodes, cluster-stop, cluster-tls-listen, cluster-tls-port, cluster-tls-stop, cluster-tls-connect-pinned, cluster-tls-send, cluster-tls-close

// import acr_net as net

// import acr_tls as tls

// import acr_supervisor as sup

/** Opaque handles in registry snapshots are monitored, not sent service messages. */
/** @typedef {Pid<string>} AcrCluster__ServicePid */

/** Wire snapshots carry rows of the form (name target-pid). */
/** @typedef {readonly [string, readonly AcrCluster__ServicePid[]][]} AcrCluster__NameSnapshot */

/**
 * Registry lists are a fixed-arity protocol between trusted cookie-sharing nodes.
 * Embedded handles are erased on the wire and recovered at the receiving boundary.
 */
/** @typedef {Pid<readonly (string | bigint | AcrCluster__ServicePid | AcrCluster__NameSnapshot)[]>} AcrCluster__RegistryPid */

/** Handle to a running local ACR cluster registry node. */
class AcrCluster__ClusterNode {
  constructor(nodeId, port, regPid) {
    this.nodeId = nodeId;
    this.port = port;
    this.regPid = regPid;
    Object.freeze(this);
  }
}

/** Handle to a running TLS 1.3 encrypted inter-node RPC listener. */
class AcrCluster__ClusterTlsListener {
  constructor(lfd, port, certDer, pubKey, srvPid) {
    this.lfd = lfd;
    this.port = port;
    this.certDer = certDer;
    this.pubKey = pubKey;
    this.srvPid = srvPid;
    Object.freeze(this);
  }
}

/** Keep a cursor into the last decrypted record so pipelined frames do not copy its suffix. */
/** @typedef {[string, bigint]} AcrCluster__TlsCursor */

/** Frame read result pairing updated TLS state and payload with the next record cursor. */
/** @typedef {[tls.Tlsconnection, [string, AcrCluster__TlsCursor]]} AcrCluster__TlsReadChunk */

/** Keep bindings, the remote-monitor indexes, and the set of local watchers together. */
/** @typedef {[ReadonlyMap<string, AcrCluster__ServicePid>, ReadonlyMap<bigint, string>, ReadonlyMap<string, bigint>, ReadonlyMap<string, boolean>]} AcrCluster__RegistryNames */

/** Hold the expected registry and its optional acknowledged name snapshot until commit. */
/** @typedef {[bigint, AcrCluster__RegistryPid, boolean, AcrCluster__NameSnapshot]} AcrCluster__PendingPeer */

/** Create an attempt that has not yet received an ACK, even if its eventual snapshot is empty. */
// local
/** @param {bigint} nid @param {AcrCluster__RegistryPid} reg @returns {AcrCluster__PendingPeer} */
function acr_cluster__pendingPeer(nid, reg) {
  return [nid, reg, null, null];
}

/**
 * Non-inlinable hook stub rewritten by src/xa_acr_pass.aln to (call.rt (sym rt_acr_demonitor) ref).
 * Calls (self) so stock -O2 leaf inlining never eliminates the direct call site.
 */
// local
/** @param {bigint} ref @caps !actors @returns {boolean} */
function acr_cluster____acr_rt_demonitor(ref) {
  const _s = self();
  if (al_truthy(pidp(_s))) {
    return al_bool((ref >= 0n));
  } else {
    return null;
  }
}

/** Cancel an active remote monitor by reference so subsequent :DOWN notifications are dropped. */
/** @param {bigint} ref @caps !actors @returns {boolean} */
function acr_cluster__demonitor(ref) {
  return acr_cluster____acr_rt_demonitor(ref);
}

/** Convert a name->pid registry map into a serializable list of (list name pid) entries. */
// local
/** @param {readonly string[]} ks @param {ReadonlyMap<string, AcrCluster__ServicePid>} names @param {AcrCluster__NameSnapshot} acc @returns {AcrCluster__NameSnapshot} */
function acr_cluster__namesToAlistLoop(ks, names, acc) {
  if ((ks === null)) {
    return acc;
  } else {
    const k = head(ks);
    if (names.has(k)) {
      return acr_cluster__namesToAlistLoop(tail(ks), names, cons(cons(k, cons(names.get(k), null)), acc));
    } else {
      return acr_cluster__namesToAlistLoop(tail(ks), names, acc);
    }
  }
}

/** Serialize all active registry name bindings for initial peer synchronization. */
// local
/** @param {ReadonlyMap<string, AcrCluster__ServicePid>} names @returns {AcrCluster__NameSnapshot} */
function acr_cluster__namesToAlist(names) {
  return acr_cluster__namesToAlistLoop(mapKeys(names), names, null);
}

/** Preserve the existing heterogeneous wire lists at the gradual mailbox boundary. */
// local
/** @template M, N @param {Pid<M>} p @param {N} msg @caps (!actors !dyn) @returns {boolean} */
function acr_cluster__sendWire(p, msg) {
  const wire = ((0n === 1n) ? sym("wire") : msg);
  send(p, wire);
  return true;
}

/** Keep a failed asynchronous reply or gossip send from taking down the registry. */
// local
/** @template M, N @param {Pid<M>} p @param {N} msg @caps (!actors !try !dyn) @returns {boolean} */
function acr_cluster__regSend(p, msg) {
  const res = xaTry(
    (() => {
      return acr_cluster__sendWire(p, msg);
    })
  );
  return al_eq(al_at(res, 0n), sym("ok"));
}

/** Broadcast a wire message to every connected peer registry actor in peers. */
// local
/** @template M @param {readonly bigint[]} ks @param {ReadonlyMap<bigint, AcrCluster__RegistryPid>} peers @param {M} msg @caps (!actors !try !dyn) @returns {boolean} */
function acr_cluster__broadcastPeersLoop(ks, peers, msg) {
  if ((ks === null)) {
    return true;
  } else {
    const nid = head(ks);
    if (peers.has(nid)) {
      acr_cluster__regSend(peers.get(nid), msg);
    }
    return acr_cluster__broadcastPeersLoop(tail(ks), peers, msg);
  }
}

/** Best-effort broadcast to all peer registry actors without failing on a racing disconnect. */
// local
/** @template M @param {ReadonlyMap<bigint, AcrCluster__RegistryPid>} peers @param {M} msg @caps (!actors !try !dyn) @returns {boolean} */
function acr_cluster__broadcastPeers(peers, msg) {
  return acr_cluster__broadcastPeersLoop(mapKeys(peers), peers, msg);
}

/** Demonitor every remote monitor ref stored in a string->ref map. */
// local
/** @param {readonly string[]} ks @param {ReadonlyMap<string, bigint>} m @caps !actors @returns {boolean} */
function acr_cluster__demonitorStrRefs(ks, m) {
  if ((ks === null)) {
    return true;
  } else {
    const k = head(ks);
    if (m.has(k)) {
      acr_cluster__demonitor(m.get(k));
    }
    return acr_cluster__demonitorStrRefs(tail(ks), m);
  }
}

/** Demonitor every remote monitor ref stored in an i64->ref map. */
// local
/** @param {readonly bigint[]} ks @param {ReadonlyMap<bigint, bigint>} m @caps !actors @returns {boolean} */
function acr_cluster__demonitorI64Refs(ks, m) {
  if ((ks === null)) {
    return true;
  } else {
    const k = head(ks);
    if (m.has(k)) {
      acr_cluster__demonitor(m.get(k));
    }
    return acr_cluster__demonitorI64Refs(tail(ks), m);
  }
}

/** Pre-listen PIDs use node 0 as a local alias, but exit notices use the current node ID. */
// local
/** @param {AcrCluster__ServicePid} p @param {bigint} nid @returns {string} */
function acr_cluster__localWatchKey(p, nid) {
  const key = formatSexp(p);
  if (al_truthy(stringEqAt(key, 0n, "#<pid:0."))) {
    return ("#<pid:" + al_str(nid) + al_sub(key, 7n, al_len(key)));
  } else {
    return key;
  }
}

/** Collect bindings for the exited local actor, including its pre-listen aliases. */
// local
/** @param {readonly string[]} ks @param {ReadonlyMap<string, AcrCluster__ServicePid>} names @param {bigint} nid @param {string} targetKey @param {readonly string[]} acc @returns {readonly string[]} */
function acr_cluster__findNamesForPid(ks, names, nid, targetKey, acc) {
  if ((ks === null)) {
    return acc;
  } else {
    const k = head(ks);
    if (al_equal(acr_cluster__localWatchKey(names.get(k), nid), targetKey)) {
      return acr_cluster__findNamesForPid(tail(ks), names, nid, targetKey, cons(k, acc));
    } else {
      return acr_cluster__findNamesForPid(tail(ks), names, nid, targetKey, acc);
    }
  }
}

/** Remove a binding and retire both sides of its remote-monitor index together. */
// local
/** @param {string} name @param {AcrCluster__RegistryNames} state @caps !actors @returns {AcrCluster__RegistryNames} */
function acr_cluster__regUnbindName(name, state) {
  const names = mapDel(al_at(state, 0n), name);
  const rmonNames = al_at(state, 1n);
  const nameRmons = al_at(state, 2n);
  const ref = al_map_get_or(nameRmons, name, 0n);
  if ((ref === 0n)) {
    return [names, rmonNames, nameRmons, al_at(state, 3n)];
  } else {
    acr_cluster__demonitor(ref);
    return [names, mapDel(rmonNames, ref), mapDel(nameRmons, name), al_at(state, 3n)];
  }
}

/** Retire all bindings for an exited local actor, including any monitor index entries. */
// local
/** @param {readonly string[]} ks @param {AcrCluster__RegistryNames} state @param {ReadonlyMap<bigint, AcrCluster__RegistryPid>} peers @caps (!actors !try !dyn) @returns {AcrCluster__RegistryNames} */
function acr_cluster__evictNamesLoop(ks, state, peers) {
  if ((ks === null)) {
    return state;
  } else {
    const k = head(ks);
    acr_cluster__broadcastPeers(peers, [sym("peer-unreg"), k, (al_at(state, 0n)).get(k)]);
    return acr_cluster__evictNamesLoop(tail(ks), acr_cluster__regUnbindName(k, state), peers);
  }
}

/** Rearm remote monitors across reconnects, but reuse local watchers until their actors exit. */
// local
/** @param {string} name @param {AcrCluster__ServicePid} target @param {bigint} nid @param {AcrCluster__RegistryNames} state @caps (!actors !dyn) @returns {AcrCluster__RegistryNames} */
function acr_cluster__regBindName(name, target, nid, state) {
  const rmonNames = al_at(state, 1n);
  const nameRmons = al_at(state, 2n);
  const localWatchers = al_at(state, 3n);
  const oldRef = al_map_get_or(nameRmons, name, 0n);
  const _dm = ((oldRef > 0n) ? acr_cluster__demonitor(oldRef) : null);
  const rmonNames1 = ((oldRef > 0n) ? mapDel(rmonNames, oldRef) : rmonNames);
  const nameRmons1 = ((oldRef > 0n) ? mapDel(nameRmons, name) : nameRmons);
  const names1 = mapPut(al_at(state, 0n), name, target);
  const key = acr_cluster__localWatchKey(target, nid);
  if (localWatchers.has(key)) {
    return [names1, rmonNames1, nameRmons1, localWatchers];
  } else {
    const mref = monitor(target);
    if (numberp(mref)) {
      const r = al_wrap((mref + 0n));
      return [names1, mapPut(rmonNames1, r, name), mapPut(nameRmons1, name, r), localWatchers];
    } else {
      return [names1, rmonNames1, nameRmons1, mapPut(localWatchers, key, true)];
    }
  }
}

/** Merge the peer's snapshot through the same monitor bookkeeping as a local bind. */
// local
/** @param {AcrCluster__NameSnapshot} entries @param {bigint} nid @param {AcrCluster__RegistryNames} state @caps (!actors !dyn) @returns {AcrCluster__RegistryNames} */
function acr_cluster__regMergeAlist(entries, nid, state) {
  if ((!pairp(entries))) {
    return state;
  } else {
    const ent = head(entries);
    if ((pairp(ent) &&
      stringp(head(ent)) &&
      pairp(tail(ent)) &&
      al_truthy(pidp(head(tail(ent)))) &&
      (tail(tail(ent)) === null))) {
      return acr_cluster__regMergeAlist(tail(entries), nid, acr_cluster__regBindName(head(ent), head(tail(ent)), nid, state));
    } else {
      return acr_cluster__regMergeAlist(tail(entries), nid, state);
    }
  }
}

/**
 * Add or replace a peer registry actor entry, installing a remote monitor on peer-reg-pid.
 * Returns (vec peers2 peer-rmons2 node-rmons2).
 */
// local
/** @param {bigint} peerNid @param {AcrCluster__RegistryPid} peerReg @param {ReadonlyMap<bigint, AcrCluster__RegistryPid>} peers @param {ReadonlyMap<bigint, bigint>} peerRmons @param {ReadonlyMap<bigint, bigint>} nodeRmons @caps (!actors !dyn) @returns {[ReadonlyMap<bigint, AcrCluster__RegistryPid>, ReadonlyMap<bigint, bigint>, ReadonlyMap<bigint, bigint>]} */
function acr_cluster__regTrackPeer(peerNid, peerReg, peers, peerRmons, nodeRmons) {
  const hadOld = al_bool(nodeRmons.has(peerNid));
  const oldRef = (al_truthy(hadOld) ? nodeRmons.get(peerNid) : 0n);
  const _dm = (al_truthy(hadOld) ? acr_cluster__demonitor(oldRef) : null);
  const peerRmons1 = (al_truthy(hadOld) ? mapDel(peerRmons, oldRef) : peerRmons);
  const nodeRmons1 = (al_truthy(hadOld) ? mapDel(nodeRmons, peerNid) : nodeRmons);
  const peers1 = mapPut(peers, peerNid, peerReg);
  const mref = monitor(peerReg);
  if (numberp(mref)) {
    const r = al_wrap((mref + 0n));
    return [peers1, mapPut(peerRmons1, r, peerNid), mapPut(nodeRmons1, peerNid, r)];
  } else {
    return [peers1, peerRmons1, nodeRmons1];
  }
}

/** Bound dynamic wire integers before passing them to fixnum operations. */
// local
/** @template A @param {A} field @param {bigint} minVal @param {bigint} maxVal @caps !dyn @returns {boolean} */
function acr_cluster__wireIdOk(field, minVal, maxVal) {
  const n = ((0n === 1n) ? sym("wire") : field);
  return (numberp(n) && (al_bool((n >= minVal)) && al_bool((n <= maxVal))));
}

/** Alien exposes no PID node accessor; the canonical #<pid:N.A> prefix gives the exact node. */
// local
/** @template M @param {Pid<M>} p @param {bigint} nid @returns {boolean} */
function acr_cluster__pidOnNode(p, nid) {
  return stringEqAt(formatSexp(p), 0n, ("#<pid:" + al_str(nid) + "."));
}

/** Main registry actor event loop handling local commands, peer gossip, and :DOWN eviction. */
// local
/** @param {bigint} myNid @param {bigint} myPort @param {AcrCluster__RegistryNames} state @param {ReadonlyMap<bigint, AcrCluster__RegistryPid>} peers @param {ReadonlyMap<bigint, bigint>} peerRmons @param {ReadonlyMap<bigint, bigint>} nodeRmons @param {ReadonlyMap<string, AcrCluster__PendingPeer>} pending @caps (!net !actors !try !dyn) @returns {string} */
function acr_cluster__regLoop(myNid, myPort, state, peers, peerRmons, nodeRmons, pending) {
  const names = al_at(state, 0n);
  const __xar_m = recv();
  if ((isPair(__xar_m) && (head(__xar_m) === sym("cmd-register")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (isPair(tail(tail(tail(__xar_m)))) && true && (tail(tail(tail(tail(__xar_m)))) === null)))))) {
    const replyTo = head(tail(__xar_m));
    const nm = head(tail(tail(__xar_m)));
    const tp = head(tail(tail(tail(__xar_m))));
    if ((al_truthy(pidp(replyTo)) && stringp(nm) && al_truthy(pidp(tp)))) {
      const upd = acr_cluster__regBindName(nm, tp, myNid, state);
      acr_cluster__broadcastPeers(peers, [sym("peer-reg"), nm, tp]);
      acr_cluster__regSend(replyTo, [sym("reg-ok"), nm, true]);
      return acr_cluster__regLoop(myNid, myPort, upd, peers, peerRmons, nodeRmons, pending);
    }
  }
  if ((isPair(__xar_m) && (head(__xar_m) === sym("cmd-whereis")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
    const replyTo = head(tail(__xar_m));
    const nm = head(tail(tail(__xar_m)));
    if ((al_truthy(pidp(replyTo)) && stringp(nm))) {
      const res = al_map_get_or(names, nm, null);
      acr_cluster__regSend(replyTo, [sym("whereis-reply"), nm, res]);
      return acr_cluster__regLoop(myNid, myPort, state, peers, peerRmons, nodeRmons, pending);
    }
  }
  if ((isPair(__xar_m) && (head(__xar_m) === sym("cmd-unregister")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
    const replyTo = head(tail(__xar_m));
    const nm = head(tail(tail(__xar_m)));
    if ((al_truthy(pidp(replyTo)) && stringp(nm))) {
      const oldPid = al_map_get_or(names, nm, null);
      const upd = acr_cluster__regUnbindName(nm, state);
      if (al_truthy(pidp(oldPid))) {
        acr_cluster__broadcastPeers(peers, [sym("peer-unreg"), nm, oldPid]);
      }
      acr_cluster__regSend(replyTo, [sym("unreg-ok"), nm, pidp(oldPid)]);
      return acr_cluster__regLoop(myNid, myPort, upd, peers, peerRmons, nodeRmons, pending);
    }
  }
  if ((isPair(__xar_m) && (head(__xar_m) === sym("cmd-nodes")) && (isPair(tail(__xar_m)) && true && (tail(tail(__xar_m)) === null)))) {
    const replyTo = head(tail(__xar_m));
    if (al_truthy(pidp(replyTo))) {
      acr_cluster__regSend(replyTo, [sym("nodes-reply"), cons(myNid, mapKeys(peers))]);
      return acr_cluster__regLoop(myNid, myPort, state, peers, peerRmons, nodeRmons, pending);
    }
  }
  if ((isPair(__xar_m) && (head(__xar_m) === sym("cmd-add-peer")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (isPair(tail(tail(tail(__xar_m)))) && true && (isPair(tail(tail(tail(tail(__xar_m))))) && true && (tail(tail(tail(tail(tail(__xar_m))))) === null))))))) {
    const waiter = head(tail(__xar_m));
    const peerNid = head(tail(tail(__xar_m)));
    const peerHost = head(tail(tail(tail(__xar_m))));
    const peerReg = head(tail(tail(tail(tail(__xar_m)))));
    if ((al_truthy(pidp(waiter)) && al_truthy(acr_cluster__pidOnNode(waiter, myNid)))) {
      if ((al_truthy(acr_cluster__wireIdOk(peerNid, 1n, 4294967294n)) &&
        (!(al_equal(peerNid, myNid))) &&
        stringp(peerHost) &&
        al_truthy(pidp(peerReg)) &&
        (!(al_equal(peerReg, self()))) &&
        al_truthy(acr_cluster__pidOnNode(peerReg, peerNid)) &&
        al_truthy(acr_cluster__regSend(peerReg, [sym("peer-hello"), myNid, peerHost, myPort, self(), acr_cluster__namesToAlist(names), waiter])))) {
        return acr_cluster__regLoop(myNid, myPort, state, peers, peerRmons, nodeRmons, mapPut(pending, formatSexp(waiter), acr_cluster__pendingPeer(peerNid, peerReg)));
      } else {
        acr_cluster__regSend(waiter, [sym("peer-connected"), null]);
        return acr_cluster__regLoop(myNid, myPort, state, peers, peerRmons, nodeRmons, pending);
      }
    }
  }
  if ((isPair(__xar_m) && (head(__xar_m) === sym("cmd-cancel-peer")) && (isPair(tail(__xar_m)) && true && (tail(tail(__xar_m)) === null)))) {
    const waiter = head(tail(__xar_m));
    if ((al_truthy(pidp(waiter)) && al_truthy(acr_cluster__pidOnNode(waiter, myNid)))) {
      return acr_cluster__regLoop(myNid, myPort, state, peers, peerRmons, nodeRmons, mapDel(pending, formatSexp(waiter)));
    }
  }
  if ((isPair(__xar_m) && (head(__xar_m) === sym("cmd-confirm-peer")) && (isPair(tail(__xar_m)) && true && (tail(tail(__xar_m)) === null)))) {
    const waiter = head(tail(__xar_m));
    if ((al_truthy(pidp(waiter)) && al_truthy(acr_cluster__pidOnNode(waiter, myNid)))) {
      const key = formatSexp(waiter);
      const attempt = al_map_get_or(pending, key, null);
      if ((vecp(attempt) && al_truthy(al_at(attempt, 2n)))) {
        const pupd = acr_cluster__regTrackPeer(al_at(attempt, 0n), al_at(attempt, 1n), peers, peerRmons, nodeRmons);
        const mupd = acr_cluster__regMergeAlist(al_at(attempt, 3n), myNid, state);
        return acr_cluster__regLoop(myNid, myPort, mupd, al_at(pupd, 0n), al_at(pupd, 1n), al_at(pupd, 2n), mapDel(pending, key));
      } else {
        return acr_cluster__regLoop(myNid, myPort, state, peers, peerRmons, nodeRmons, pending);
      }
    }
  }
  if ((isPair(__xar_m) && (head(__xar_m) === sym("peer-hello")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (isPair(tail(tail(tail(__xar_m)))) && true && (isPair(tail(tail(tail(tail(__xar_m))))) && true && (isPair(tail(tail(tail(tail(tail(__xar_m)))))) && true && (isPair(tail(tail(tail(tail(tail(tail(__xar_m))))))) && true && (tail(tail(tail(tail(tail(tail(tail(__xar_m))))))) === null))))))))) {
    const fromNid = head(tail(__xar_m));
    const fromHost = head(tail(tail(__xar_m)));
    const fromPort = head(tail(tail(tail(__xar_m))));
    const fromReg = head(tail(tail(tail(tail(__xar_m)))));
    const fromAlist = head(tail(tail(tail(tail(tail(__xar_m))))));
    const waiter = head(tail(tail(tail(tail(tail(tail(__xar_m)))))));
    if ((al_truthy(acr_cluster__wireIdOk(fromNid, 1n, 4294967294n)) &&
      (!(al_equal(fromNid, myNid))) &&
      stringp(fromHost) &&
      al_truthy(acr_cluster__wireIdOk(fromPort, 0n, 65535n)) &&
      al_truthy(pidp(fromReg)) &&
      al_truthy(acr_cluster__pidOnNode(fromReg, fromNid)) &&
      (pairp(fromAlist) || (fromAlist === null)) &&
      al_truthy(pidp(waiter)) &&
      al_truthy(acr_cluster__pidOnNode(waiter, fromNid)))) {
      if (((!peers.has(fromNid)) && (fromPort > 0n))) {
        xaTry(
          (() => {
            return nodeConnect(fromNid, fromHost, fromPort);
          })
        );
      }
      if (al_truthy(acr_cluster__regSend(fromReg, [sym("peer-hello-ack"), myNid, self(), acr_cluster__namesToAlist(names), waiter]))) {
        const pupd = acr_cluster__regTrackPeer(fromNid, fromReg, peers, peerRmons, nodeRmons);
        const mupd = acr_cluster__regMergeAlist(fromAlist, myNid, state);
        return acr_cluster__regLoop(myNid, myPort, mupd, al_at(pupd, 0n), al_at(pupd, 1n), al_at(pupd, 2n), pending);
      } else {
        return acr_cluster__regLoop(myNid, myPort, state, peers, peerRmons, nodeRmons, pending);
      }
    }
  }
  if ((isPair(__xar_m) && (head(__xar_m) === sym("peer-hello-ack")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (isPair(tail(tail(tail(__xar_m)))) && true && (isPair(tail(tail(tail(tail(__xar_m))))) && true && (tail(tail(tail(tail(tail(__xar_m))))) === null))))))) {
    const fromNid = head(tail(__xar_m));
    const fromReg = head(tail(tail(__xar_m)));
    const fromAlist = head(tail(tail(tail(__xar_m))));
    const waiter = head(tail(tail(tail(tail(__xar_m)))));
    if ((al_truthy(acr_cluster__wireIdOk(fromNid, 1n, 4294967294n)) &&
      al_truthy(pidp(fromReg)) &&
      (pairp(fromAlist) || (fromAlist === null)) &&
      al_truthy(pidp(waiter)))) {
      const key = formatSexp(waiter);
      const attempt = al_map_get_or(pending, key, null);
      if ((vecp(attempt) &&
        (!(al_truthy(al_at(attempt, 2n)))) &&
        al_equal(fromNid, al_at(attempt, 0n)) &&
        al_equal(fromReg, al_at(attempt, 1n)) &&
        al_truthy(acr_cluster__regSend(waiter, [sym("peer-connected"), true])))) {
        return acr_cluster__regLoop(myNid, myPort, state, peers, peerRmons, nodeRmons, mapPut(pending, key, [fromNid, fromReg, true, fromAlist]));
      } else {
        return acr_cluster__regLoop(myNid, myPort, state, peers, peerRmons, nodeRmons, pending);
      }
    }
  }
  if ((isPair(__xar_m) && (head(__xar_m) === sym("peer-reg")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
    const nm = head(tail(__xar_m));
    const tp = head(tail(tail(__xar_m)));
    if ((stringp(nm) && al_truthy(pidp(tp)))) {
      return acr_cluster__regLoop(myNid, myPort, acr_cluster__regBindName(nm, tp, myNid, state), peers, peerRmons, nodeRmons, pending);
    }
  }
  if ((isPair(__xar_m) && (head(__xar_m) === sym("peer-unreg")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
    const nm = head(tail(__xar_m));
    const tp = head(tail(tail(__xar_m)));
    if ((stringp(nm) && al_truthy(pidp(tp)))) {
      return acr_cluster__regLoop(myNid, myPort, (al_equal(al_map_get_or(names, nm, null), tp) ? acr_cluster__regUnbindName(nm, state) : state), peers, peerRmons, nodeRmons, pending);
    }
  }
  if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
    const deadPid = head(tail(__xar_m));
    const _reason = head(tail(tail(__xar_m)));
    if (al_truthy(pidp(deadPid))) {
      const key = acr_cluster__localWatchKey(deadPid, myNid);
      const victims = acr_cluster__findNamesForPid(mapKeys(names), names, myNid, key, null);
      const retired = [names, al_at(state, 1n), al_at(state, 2n), mapDel(al_at(state, 3n), key)];
      const upd = acr_cluster__evictNamesLoop(victims, retired, peers);
      return acr_cluster__regLoop(myNid, myPort, upd, peers, peerRmons, nodeRmons, pending);
    }
  }
  if ((isPair(__xar_m) && (head(__xar_m) === sym(":down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (isPair(tail(tail(tail(__xar_m)))) && true && (tail(tail(tail(tail(__xar_m)))) === null)))))) {
    const ref = head(tail(__xar_m));
    const deadPid = head(tail(tail(__xar_m)));
    const _reason = head(tail(tail(tail(__xar_m))));
    if ((numberp(ref) && al_truthy(pidp(deadPid)))) {
      const rmonNames = al_at(state, 1n);
      const nameRmons = al_at(state, 2n);
      const nm = al_map_get_or(rmonNames, ref, "");
      const evictNm = (
        al_bool(rmonNames.has(ref)) &&
        (
          al_equal(al_map_get_or(nameRmons, nm, null), ref) &&
          al_equal(al_map_get_or(names, nm, null), deadPid)
        )
      );
      const rmonNames1 = (al_truthy(evictNm) ? mapDel(rmonNames, ref) : rmonNames);
      const names1 = (al_truthy(evictNm) ? mapDel(names, nm) : names);
      const nameRmons1 = (al_truthy(evictNm) ? mapDel(nameRmons, nm) : nameRmons);
      const pnid = al_map_get_or(peerRmons, ref, -1n);
      const evictPeer = (
        al_bool((pnid >= 0n)) &&
        (
          al_equal(al_map_get_or(nodeRmons, pnid, null), ref) &&
          al_equal(al_map_get_or(peers, pnid, null), deadPid)
        )
      );
      const peerRmons1 = (al_truthy(evictPeer) ? mapDel(peerRmons, ref) : peerRmons);
      const peers1 = (al_truthy(evictPeer) ? mapDel(peers, pnid) : peers);
      const nodeRmons1 = (al_truthy(evictPeer) ? mapDel(nodeRmons, pnid) : nodeRmons);
      return acr_cluster__regLoop(myNid, myPort, [names1, rmonNames1, nameRmons1, al_at(state, 3n)], peers1, peerRmons1, nodeRmons1, pending);
    }
  }
  if ((isPair(__xar_m) && (head(__xar_m) === sym("cmd-stop")) && (isPair(tail(__xar_m)) && true && (tail(tail(__xar_m)) === null)))) {
    const replyTo = head(tail(__xar_m));
    if (al_truthy(pidp(replyTo))) {
      acr_cluster__demonitorStrRefs(mapKeys(al_at(state, 2n)), al_at(state, 2n));
      acr_cluster__demonitorI64Refs(mapKeys(nodeRmons), nodeRmons);
      acr_cluster__regSend(replyTo, [sym("stopped"), true]);
      return sym("stopped");
    }
  }
  return acr_cluster__regLoop(myNid, myPort, state, peers, peerRmons, nodeRmons, pending);
}

/** Start a local ACR distributed node listener on (node-id, port) and spawn its registry actor. */
/** @param {bigint} nodeId @param {bigint} port @caps (!net !actors !try !dyn) @returns {AcrCluster__ClusterNode} */
function acr_cluster__clusterStart(nodeId, port) {
  nodeListen(nodeId, port);
  const names = new Map();
  const rmonNames = new Map();
  const nameRmons = new Map();
  const localWatchers = new Map();
  const parent = self();
  const rpid = spawn(
    (() => {
      send(parent, [sym("reg-ready"), self()]);
      return acr_cluster__regLoop(nodeId, port, [names, rmonNames, nameRmons, localWatchers], new Map(), new Map(), new Map(), new Map());
    }),
    null
  );
  const __xar_msg = recvTimeout(5000n); // recv-match
  if (__xar_msg === null) {
    throw new Error("cluster-start: registry startup timeout");
  } else {
    const __xar_m = __xar_msg[1];
    if ((isPair(__xar_m) && (head(__xar_m) === sym("reg-ready")) && (isPair(tail(__xar_m)) && true && (tail(tail(__xar_m)) === null)))) {
      const p = head(tail(__xar_m));
      return acr_cluster__makeClusternode(nodeId, port, p);
    }
    return null;
  }
}

/** Return the registry coordinator actor pid of a running ClusterNode. */
/** @param {AcrCluster__ClusterNode} cluster @returns {AcrCluster__RegistryPid} */
function acr_cluster__clusterRegPid(cluster) {
  return acr_cluster__clusternodeRegPid(cluster);
}

/** A private wire waiter bounds ACK delivery and isolates responses from later attempts. */
// local
/** @template M @param {Pid<M>} caller @caps (!actors !dyn) @returns {boolean} */
function acr_cluster__awaitPeer(caller) {
  const ok = (() => {
    const __xar_msg = recvTimeout(5000n); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((isPair(__xar_m) && (head(__xar_m) === sym("peer-connected")) && (isPair(tail(__xar_m)) && true && (tail(tail(__xar_m)) === null)))) {
        const success = head(tail(__xar_m));
        return al_bool((!(success === null)));
      }
      return null;
    }
  })();
  return acr_cluster__sendWire(caller, [sym("connect-result"), self(), ok]);
}

/** Connect a remote registry, publishing it only after its matching handshake ack. */
/** @param {AcrCluster__ClusterNode} cluster @param {bigint} peerNodeId @param {string} host @param {bigint} peerPort @param {AcrCluster__RegistryPid} peerRegPid @caps (!net !actors !dyn) @returns {boolean} */
function acr_cluster__clusterConnect(cluster, peerNodeId, host, peerPort, peerRegPid) {
  const reg = acr_cluster__clusternodeRegPid(cluster);
  if (((peerNodeId < 1n) ||
    (peerNodeId > 4294967294n) ||
    (peerNodeId === acr_cluster__clusternodeNodeId(cluster)) ||
    al_equal(peerRegPid, reg) ||
    (!(al_truthy(acr_cluster__pidOnNode(peerRegPid, peerNodeId)))))) {
    return null;
  } else {
    const _dial = nodeConnect(peerNodeId, host, peerPort);
    const caller = self();
    const waiter = spawn(
      (() => {
        return acr_cluster__awaitPeer(caller);
      }),
      null
    );
    const _request = acr_cluster__sendWire(reg, [sym("cmd-add-peer"), waiter, peerNodeId, host, peerRegPid]);
    const ok = (() => {
      const __xar_msg = recvTimeout(6000n); // recv-match
      if (__xar_msg === null) {
        return null;
      } else {
        const __xar_m = __xar_msg[1];
        if ((isPair(__xar_m) && (head(__xar_m) === sym("connect-result")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
          const attempt = head(tail(__xar_m));
          const success = head(tail(tail(__xar_m)));
          if (al_equal(attempt, waiter)) {
            return al_bool((!(success === null)));
          }
        }
        return null;
      }
    })();
    acr_cluster__sendWire(reg, [(al_truthy(ok) ? sym("cmd-confirm-peer") : sym("cmd-cancel-peer")), waiter]);
    return ok;
  }
}

/** Register target-pid under global cluster name, replicating to peers and monitoring target-pid for exit. */
/** @template M @param {AcrCluster__ClusterNode} cluster @param {string} name @param {Pid<M>} targetPid @caps (!actors !dyn) @returns {boolean} */
function acr_cluster__clusterRegister(cluster, name, targetPid) {
  acr_cluster__sendWire(acr_cluster__clusternodeRegPid(cluster), [sym("cmd-register"), self(), name, targetPid]);
  const __xar_msg = recvTimeout(5000n); // recv-match
  if (__xar_msg === null) {
    return null;
  } else {
    const __xar_m = __xar_msg[1];
    if ((isPair(__xar_m) && (head(__xar_m) === sym("reg-ok")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
      const nm = head(tail(__xar_m));
      const ok = head(tail(tail(__xar_m)));
      if (al_equal(nm, name)) {
        return al_bool((!(ok === null)));
      }
    }
    return null;
  }
}

/** Look up the live pid (local or remote) registered under name across the cluster, or return nil. */
/** @template M @param {AcrCluster__ClusterNode} cluster @param {string} name @caps (!actors !dyn) @returns {(Pid<M> | null)} */
function acr_cluster__clusterWhereis(cluster, name) {
  acr_cluster__sendWire(acr_cluster__clusternodeRegPid(cluster), [sym("cmd-whereis"), self(), name]);
  const __xar_msg = recvTimeout(5000n); // recv-match
  if (__xar_msg === null) {
    return null;
  } else {
    const __xar_m = __xar_msg[1];
    if ((isPair(__xar_m) && (head(__xar_m) === sym("whereis-reply")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
      const nm = head(tail(__xar_m));
      const res = head(tail(tail(__xar_m)));
      if (al_equal(nm, name)) {
        if (al_truthy(pidp(res))) {
          return res;
        } else {
          return null;
        }
      }
    }
    return null;
  }
}

/** Remove name from the cluster registry and propagate unregistration to connected peers. */
/** @param {AcrCluster__ClusterNode} cluster @param {string} name @caps (!actors !dyn) @returns {boolean} */
function acr_cluster__clusterUnregister(cluster, name) {
  acr_cluster__sendWire(acr_cluster__clusternodeRegPid(cluster), [sym("cmd-unregister"), self(), name]);
  const __xar_msg = recvTimeout(5000n); // recv-match
  if (__xar_msg === null) {
    return null;
  } else {
    const __xar_m = __xar_msg[1];
    if ((isPair(__xar_m) && (head(__xar_m) === sym("unreg-ok")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
      const nm = head(tail(__xar_m));
      const ok = head(tail(tail(__xar_m)));
      if (al_equal(nm, name)) {
        return al_bool((!(ok === null)));
      }
    }
    return null;
  }
}

/** Return the list of currently connected live cluster node IDs (including this node). */
/** @param {AcrCluster__ClusterNode} cluster @caps (!actors !dyn) @returns {readonly bigint[]} */
function acr_cluster__clusterNodes(cluster) {
  acr_cluster__sendWire(acr_cluster__clusternodeRegPid(cluster), [sym("cmd-nodes"), self()]);
  const __xar_msg = recvTimeout(5000n); // recv-match
  if (__xar_msg === null) {
    return [acr_cluster__clusternodeNodeId(cluster)];
  } else {
    const __xar_m = __xar_msg[1];
    if ((isPair(__xar_m) && (head(__xar_m) === sym("nodes-reply")) && (isPair(tail(__xar_m)) && true && (tail(tail(__xar_m)) === null)))) {
      const ns = head(tail(__xar_m));
      return ns;
    }
    return null;
  }
}

/** Cleanly stop the local cluster registry actor and cancel its active remote monitors. */
/** @param {AcrCluster__ClusterNode} cluster @caps (!actors !dyn) @returns {boolean} */
function acr_cluster__clusterStop(cluster) {
  acr_cluster__sendWire(acr_cluster__clusternodeRegPid(cluster), [sym("cmd-stop"), self()]);
  const __xar_msg = recvTimeout(5000n); // recv-match
  if (__xar_msg === null) {
    return null;
  } else {
    const __xar_m = __xar_msg[1];
    if ((isPair(__xar_m) && (head(__xar_m) === sym("stopped")) && (isPair(tail(__xar_m)) && true && (tail(tail(__xar_m)) === null)))) {
      const ok = head(tail(__xar_m));
      return al_bool((!(ok === null)));
    }
    return null;
  }
}

/** Reverse the low four bytes for big-endian frame lengths using one word read or write. */
// local
/** @param {bigint} n @returns {bigint} */
function acr_cluster__tlsSwapU32(n) {
  return (al_wrap(((n & 255n) << 24n)) | (al_wrap(((n & 65280n) << 8n)) | (((n >> 8n) & 65280n) | (n >> 24n))));
}

/** Share one monotonic budget across the header and all payload fragments. */
// local
/** @param {bigint} timeoutMs @caps !io @returns {bigint} */
function acr_cluster__tlsFrameDeadline(timeoutMs) {
  if ((timeoutMs <= 0n)) {
    return timeoutMs;
  } else {
    return al_wrap((sysTimeNs() + al_wrap((((timeoutMs > 86400000n) ? 86400000n : timeoutMs) * 1000000n))));
  }
}

/** Round positive remaining time up for TLS reads, preserving poll and unlimited modes. */
// local
/** @param {bigint} deadline @caps !io @returns {bigint} */
function acr_cluster__tlsFrameMsLeft(deadline) {
  if ((deadline <= 0n)) {
    return deadline;
  } else {
    const left = al_wrap((deadline - sysTimeNs()));
    if ((left <= 0n)) {
      return 0n;
    } else {
      return al_wrap((al_wrap(al_div(al_wrap((left - 1n)), 1000000n)) + 1n));
    }
  }
}

/** Read one application record without restarting the frame's timeout budget. */
// local
/** @template R @param {tls.Tlsconnection} conn @param {bigint} deadline @caps !io @ensures al_truthy(pair(tls.tlsconnection, r)) @returns {P} */
function acr_cluster__tlsReadBefore(conn, deadline) {
  const ms = acr_cluster__tlsFrameMsLeft(deadline);
  if (((deadline > 0n) && (ms === 0n))) {
    return null;
  } else {
    return tls.acrTlsRead(conn, ms);
  }
}

/** Keep the last decrypted record only if it contains unread bytes. */
// local
/** @param {string} buf @param {bigint} off @param {bigint} n @returns {AcrCluster__TlsCursor} */
function acr_cluster__tlsCursor(buf, off, n) {
  if ((off === n)) {
    return cons("", 0n);
  } else {
    return cons(buf, off);
  }
}

/**
 * Gather decrypted records in reverse order, then join once. Bound consecutive empty records,
 * which do not advance the frame.
 */
// local
/** @param {tls.Tlsconnection} conn @param {bigint} want @param {bigint} deadline @param {readonly string[]} parts @param {bigint} emptyLeft @caps !io @returns {(AcrCluster__TlsReadChunk | null)} */
function acr_cluster__tlsReadChunks(conn, want, deadline, parts, emptyLeft) {
  const rd = acr_cluster__tlsReadBefore(conn, deadline);
  if ((rd === null)) {
    return null;
  } else if (al_eq(tail(rd), sym("eof"))) {
    return null;
  } else {
    const chunk = tail(rd);
    const n = al_len(chunk);
    const next = head(rd);
    if ((n === 0n)) {
      if ((emptyLeft === 0n)) {
        return null;
      } else {
        return acr_cluster__tlsReadChunks(next, want, deadline, parts, al_wrap((emptyLeft - 1n)));
      }
    } else if ((n < want)) {
      return acr_cluster__tlsReadChunks(next, al_wrap((want - n)), deadline, cons(chunk, parts), 16n);
    } else {
      const piece = ((want === n) ? chunk : al_sub(chunk, 0n, want));
      const payload = ((parts === null) ? piece : bytesConcat(reverse(cons(piece, parts))));
      return cons(next, cons(payload, acr_cluster__tlsCursor(chunk, want, n)));
    }
  }
}

/** Validate the decoded length before accumulating any payload. Consume buffered data in place. */
// local
/** @param {tls.Tlsconnection} conn @param {bigint} deadline @param {bigint} want @param {string} buf @param {bigint} off @caps !io @returns {(AcrCluster__TlsReadChunk | null)} */
function acr_cluster__tlsFramePayload(conn, deadline, want, buf, off) {
  const n = al_len(buf);
  const end = al_wrap((off + want));
  if ((want > 4194304n)) {
    return null;
  } else if ((end <= n)) {
    return cons(conn, cons(((want === 0n) ? "" : al_sub(buf, off, end)), acr_cluster__tlsCursor(buf, end, n)));
  } else {
    return acr_cluster__tlsReadChunks(conn, al_wrap((end - n)), deadline, ((off === n) ? null : [al_sub(buf, off, n)]), 16n);
  }
}

/** Read the length at the cursor, assembling a separate header only if split across records. */
// local
/** @param {tls.Tlsconnection} conn @param {bigint} deadline @param {string} buf @param {bigint} off @param {bigint} emptyLeft @caps !io @returns {(AcrCluster__TlsReadChunk | null)} */
function acr_cluster__tlsFrameInBuffer(conn, deadline, buf, off, emptyLeft) {
  const n = al_len(buf);
  const have = al_wrap((n - off));
  if ((have >= 4n)) {
    return acr_cluster__tlsFramePayload(conn, deadline, acr_cluster__tlsSwapU32(bytesU32At(buf, off)), buf, al_wrap((off + 4n)));
  } else if ((have > 0n)) {
    const header = acr_cluster__tlsReadChunks(conn, al_wrap((4n - have)), deadline, [al_sub(buf, off, n)], 16n);
    if ((header === null)) {
      return null;
    } else {
      const data = tail(header);
      const cursor = tail(data);
      return acr_cluster__tlsFramePayload(head(header), deadline, acr_cluster__tlsSwapU32(bytesU32At(head(data), 0n)), head(cursor), tail(cursor));
    }
  } else if ((emptyLeft === 0n)) {
    return null;
  } else {
    const rd = acr_cluster__tlsReadBefore(conn, deadline);
    if (((rd === null) || al_eq(tail(rd), sym("eof")))) {
      return null;
    } else {
      return acr_cluster__tlsFrameInBuffer(head(rd), deadline, tail(rd), 0n, al_wrap((emptyLeft - 1n)));
    }
  }
}

/** Bound the entire frame read; nil is terminal and the caller must release the socket. */
// local
/** @param {tls.Tlsconnection} conn @param {bigint} timeoutMs @param {AcrCluster__TlsCursor} cursor @caps !io @returns {(AcrCluster__TlsReadChunk | null)} */
function acr_cluster__tlsReadFrame(conn, timeoutMs, cursor) {
  return acr_cluster__tlsFrameInBuffer(conn, acr_cluster__tlsFrameDeadline(timeoutMs), head(cursor), tail(cursor), 16n);
}

/**
 * Write one length-prefixed frame ([u32-be len][payload], max 4 MiB) over TLS 1.3.
 * Packs header and payload into minimum TLS records so each frame avoids extra record crypto/syscalls.
 * Returning nil is always terminal and closes the underlying socket (including >4 MiB errors).
 */
// local
/** @param {tls.Tlsconnection} conn @param {string} payload @caps !io @returns {(tls.Tlsconnection | null)} */
function acr_cluster__tlsWriteFrame(conn, payload) {
  const plen = al_len(payload);
  if (((plen < 0n) || (plen > 4194304n))) {
    tls.acrTlsClose(conn);
    return null;
  } else {
    return tls.acrTlsWrite(conn, (bytesU32(acr_cluster__tlsSwapU32(plen)) + payload));
  }
}

/**
 * Serve persistent length-prefixed encrypted RPC frames on one accepted TLS 1.3 connection.
 * Closes the accepted socket on EOF, read/frame errors, handler exceptions, and >4 MiB replies.
 */
// local
/** @param {tls.Tlsconnection} conn @param {((a0: string) => string)} handler @param {AcrCluster__TlsCursor} cursor @caps (!io !try !dyn) @returns {boolean} */
function acr_cluster__tlsConnLoop(conn, handler, cursor) {
  const fr = acr_cluster__tlsReadFrame(conn, 30000n, cursor);
  if ((fr === null)) {
    return tls.acrTlsClose(conn);
  } else {
    const conn1 = head(fr);
    const req = head(tail(fr));
    const rest = tail(tail(fr));
    const hr = xaTry(
      (() => {
        return handler(req);
      })
    );
    if ((!(vecp(hr) && al_eq(al_at(hr, 0n), sym("ok")) && stringp(al_at(hr, 1n))))) {
      tls.acrTlsClose(conn1);
      return null;
    } else {
      const resp = al_at(hr, 1n);
      const conn2 = acr_cluster__tlsWriteFrame(conn1, resp);
      if ((conn2 === null)) {
        return null;
      } else {
        return acr_cluster__tlsConnLoop(conn2, handler, rest);
      }
    }
  }
}

/** Bound on one accepted tunnel's TLS 1.3 server handshake, run in its own actor. */
// local
/** @returns {bigint} */
function acr_cluster__tlsHandshakeMs() {
  return 10000n;
}

/** End-to-end handshake deadline checked on each acceptor sweep, including stalled handshake writes. */
// local
/** @returns {bigint} */
function acr_cluster__tlsHandshakeDeadlineNs() {
  return 15000000000n;
}

/**
 * Maximum concurrent in-flight TLS handshakes per listener; further accepts are closed at once so a
 * burst of stalled peers cannot exhaust the shared socket table or actor budget.
 */
// local
/** @returns {bigint} */
function acr_cluster__tlsMaxHandshakes() {
  return 64n;
}

/** Accept poll interval so handshake completions, deadlines, and 'stop are serviced while idle. */
// local
/** @returns {bigint} */
function acr_cluster__tlsAcceptPollMs() {
  return 1000n;
}

/** One field of an accept-actor list message: a tag, a socket handle, a worker pid, or a 'down reason. */
/** @typedef {(string | bigint | Pid<string>)} AcrCluster__TlsAccField */

/** Accept-actor mailbox protocol: 'stop, a completed handshake's fd, or a runtime (down pid reason) notice. */
/** @typedef {(string | bigint | readonly AcrCluster__TlsAccField[])} AcrCluster__TlsAccMsg */

/** Track in-flight handshakes by fd and start time; index all worker connections in both directions. */
class AcrCluster__TlsAccState {
  constructor(stop, hs, conns, fds, nextSweep) {
    this.stop = stop;
    this.hs = hs;
    this.conns = conns;
    this.fds = fds;
    this.nextSweep = nextSweep;
    Object.freeze(this);
  }
}

/**
 * Complete one accepted socket's TLS 1.3 handshake off the accept loop, report completion to the
 * accept actor, then serve its frames (a failed handshake or an unreportable completion closes the fd).
 */
// local
/** @param {bigint} fd @param {string} certDer @param {string} privSeed @param {((a0: string) => string)} handler @param {Pid<AcrCluster__TlsAccMsg>} acceptor @caps (!io !fs-ro !actors !try !dyn) @returns {boolean} */
function acr_cluster__tlsHandshakeConn(fd, certDer, privSeed, handler, acceptor) {
  xaTry(
    (() => {
      const conn = tls.acrTlsAcceptFd(fd, certDer, privSeed, acr_cluster__tlsHandshakeMs());
      if ((conn === null)) {
        return null;
      } else {
        send(acceptor, fd);
        return acr_cluster__tlsConnLoop(conn, handler, cons("", 0n));
      }
    })
  );
  return net.acrTcpClose(fd);
}

/** Forget a worker after its socket was closed, including any occupied handshake slot. */
// local
/** @param {AcrCluster__TlsAccState} st @param {bigint} fd @returns {AcrCluster__TlsAccState} */
function acr_cluster__tlsAccRemove(st, fd) {
  const conns = acr_cluster__tlsaccstateConns(st);
  return acr_cluster__makeTlsaccstate(
    acr_cluster__tlsaccstateStop(st),
    mapDel(acr_cluster__tlsaccstateHs(st), fd),
    mapDel(conns, fd),
    mapDel(acr_cluster__tlsaccstateFds(st), conns.get(fd)),
    acr_cluster__tlsaccstateNextSweep(st)
  );
}

/** Apply a stop, handshake completion, or worker exit; close the fd even on an abnormal exit. */
// local
/** @param {AcrCluster__TlsAccState} st @param {AcrCluster__TlsAccMsg} msg @caps !io @returns {AcrCluster__TlsAccState} */
function acr_cluster__tlsAccApply(st, msg) {
  const __xar_m = msg;
  if ((__xar_m === sym("stop"))) {
    return acr_cluster__tlsaccstateWithStop(st, true);
  }
  if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
    const p = head(tail(__xar_m));
    const fds = acr_cluster__tlsaccstateFds(st);
    if ((al_truthy(pidp(p)) && fds.has(p))) {
      const fd = fds.get(p);
      net.acrTcpClose(fd);
      return acr_cluster__tlsAccRemove(st, fd);
    } else {
      return st;
    }
  }
  if (numberp(msg)) {
    return acr_cluster__tlsaccstateWithHs(st, mapDel(acr_cluster__tlsaccstateHs(st), msg));
  } else {
    return st;
  }
}

/** Process messages until the mailbox empties or a stop arrives, including during accept backoff. */
// local
/** @param {AcrCluster__TlsAccState} st @param {bigint} waitMs @caps (!io !actors) @returns {AcrCluster__TlsAccState} */
function acr_cluster__tlsAccDrain(st, waitMs) {
  if (al_truthy(acr_cluster__tlsaccstateStop(st))) {
    return st;
  } else {
    const m = recvTimeout(waitMs);
    if (pairp(m)) {
      return acr_cluster__tlsAccDrain(acr_cluster__tlsAccApply(st, tail(m)), 0n);
    } else {
      return st;
    }
  }
}

/** Cancel a worker and close its generation-checked socket to wake any pending I/O. */
// local
/** @param {Pid<string>} p @param {bigint} fd @caps (!io !actors) @returns {boolean} */
function acr_cluster__tlsCloseWorker(p, fd) {
  sup.exitActor(p, sym("kill"));
  return net.acrTcpClose(fd);
}

/** Drop closed sockets even if a down notice was lost; cancel handshakes past the cutoff. */
// local
/** @param {AcrCluster__TlsAccState} st @param {readonly bigint[]} ks @param {bigint} cutoffNs @caps (!io !actors) @returns {AcrCluster__TlsAccState} */
function acr_cluster__tlsReapConns(st, ks, cutoffNs) {
  if ((ks === null)) {
    return st;
  } else {
    const fd = head(ks);
    const hs = acr_cluster__tlsaccstateHs(st);
    const st1 = ((net.acrTcpReadOpt(fd, 0n, 0n) === null) ? acr_cluster__tlsAccRemove(st, fd) : ((hs.has(fd) && (hs.get(fd) <= cutoffNs)) ? (() => {
      acr_cluster__tlsCloseWorker(acr_cluster__tlsaccstateConns(st).get(fd), fd);
      return acr_cluster__tlsAccRemove(st, fd);
    })() : st));
    return acr_cluster__tlsReapConns(st1, tail(ks), cutoffNs);
  }
}

/** Sweep at most once per poll interval, even while accepts are continuously ready. */
// local
/** @param {AcrCluster__TlsAccState} st @caps (!io !actors) @returns {AcrCluster__TlsAccState} */
function acr_cluster__tlsReapExpired(st) {
  const now = sysTimeNs();
  if ((now < acr_cluster__tlsaccstateNextSweep(st))) {
    return st;
  } else {
    return acr_cluster__tlsReapConns(acr_cluster__tlsaccstateWithNextSweep(
      st,
      al_wrap((now + al_wrap((acr_cluster__tlsAcceptPollMs() * 1000000n))))
    ), mapKeys(acr_cluster__tlsaccstateConns(st)), al_wrap((now - acr_cluster__tlsHandshakeDeadlineNs())));
  }
}

/** Release all accepted sockets before the accept actor exits and notifies its stopper. */
// local
/** @param {ReadonlyMap<bigint, Pid<string>>} conns @param {readonly bigint[]} ks @caps (!io !actors) @returns {boolean} */
function acr_cluster__tlsAccShutdown(conns, ks) {
  if ((ks === null)) {
    return true;
  } else {
    const fd = head(ks);
    acr_cluster__tlsCloseWorker(conns.get(fd), fd);
    return acr_cluster__tlsAccShutdown(conns, tail(ks));
  }
}

/**
 * Admit one accepted socket: close it when at the handshake cap or when spawning or monitoring its
 * worker fails, otherwise start a gated, monitored handshake actor and record it.
 */
// local
/** @param {AcrCluster__TlsAccState} st @param {bigint} fd @param {string} certDer @param {string} privSeed @param {((a0: string) => string)} handler @caps (!io !fs-ro !actors !try !dyn) @returns {AcrCluster__TlsAccState} */
function acr_cluster__tlsAdmit(st, fd, certDer, privSeed, handler) {
  if ((al_len(acr_cluster__tlsaccstateHs(st)) >= acr_cluster__tlsMaxHandshakes())) {
    net.acrTcpClose(fd);
    return st;
  } else {
    const me = self();
    const sr = xaTry(
      (() => {
        return spawn(
          (() => {
            recv();
            return acr_cluster__tlsHandshakeConn(fd, certDer, privSeed, handler, me);
          }),
          null
        );
      })
    );
    if ((!(vecp(sr) && al_eq(al_at(sr, 0n), sym("ok"))))) {
      net.acrTcpClose(fd);
      return st;
    } else {
      const w = al_at(sr, 1n);
      const mr = xaTry(
        (() => {
          monitor(w);
          send(w, sym("go"));
          return true;
        })
      );
      if ((!(vecp(mr) && al_eq(al_at(mr, 0n), sym("ok"))))) {
        sup.exitActor(w, sym("kill"));
        net.acrTcpClose(fd);
        return st;
      } else {
        return acr_cluster__makeTlsaccstate(
          null,
          mapPut(acr_cluster__tlsaccstateHs(st), fd, sysTimeNs()),
          mapPut(acr_cluster__tlsaccstateConns(st), fd, w),
          mapPut(acr_cluster__tlsaccstateFds(st), w, fd),
          acr_cluster__tlsaccstateNextSweep(st)
        );
      }
    }
  }
}

/** Stop accepting first, then signal cancellation and close all admitted connections. */
// local
/** @param {bigint} lfd @param {AcrCluster__TlsAccState} st @caps (!io !actors) @returns {boolean} */
function acr_cluster__tlsStopAcceptor(lfd, st) {
  net.acrTcpClose(lfd);
  const conns = acr_cluster__tlsaccstateConns(st);
  return acr_cluster__tlsAccShutdown(conns, mapKeys(conns));
}

/**
 * Accept TCP peer connections in a green actor loop and admit one handshake + handler actor per tunnel
 * (at most tls-max-handshakes handshaking at once). Continues after handshake failures and exits on
 * 'stop or a closed lfd after killing every connection; transient accept failures (EMFILE) back off
 * after 8 fast errors, and a 'stop arriving during that backoff is never lost.
 */
// local
/** @param {bigint} lfd @param {string} certDer @param {string} privSeed @param {((a0: string) => string)} handler @param {bigint} fastErrs @param {AcrCluster__TlsAccState} st0 @caps (!io !fs-ro !actors !try !dyn) @returns {boolean} */
function acr_cluster__tlsAcceptLoop(lfd, certDer, privSeed, handler, fastErrs, st0) {
  const st = acr_cluster__tlsAccDrain(st0, 0n);
  if (al_truthy(acr_cluster__tlsaccstateStop(st))) {
    return acr_cluster__tlsStopAcceptor(lfd, st);
  } else {
    const live = acr_cluster__tlsReapExpired(st);
    const t0 = sysTimeNs();
    const fd = net.acrTcpAcceptOpt(lfd, acr_cluster__tlsAcceptPollMs());
    const st2 = acr_cluster__tlsAccDrain(live, 0n);
    const elapsed = al_wrap((sysTimeNs() - t0));
    if (al_truthy(acr_cluster__tlsaccstateStop(st2))) {
      if ((!(fd === null))) {
        net.acrTcpClose(fd);
      }
      return acr_cluster__tlsStopAcceptor(lfd, st2);
    } else if ((net.acrTcpReadOpt(lfd, 0n, 0n) === null)) {
      if ((!(fd === null))) {
        net.acrTcpClose(fd);
      }
      return acr_cluster__tlsStopAcceptor(lfd, st2);
    } else if ((!(fd === null))) {
      return acr_cluster__tlsAcceptLoop(lfd, certDer, privSeed, handler, 0n, acr_cluster__tlsAdmit(st2, fd, certDer, privSeed, handler));
    } else if (((elapsed < 5000000n) && (fastErrs >= 8n))) {
      return acr_cluster__tlsAcceptLoop(lfd, certDer, privSeed, handler, 0n, acr_cluster__tlsAccDrain(st2, 20n));
    } else {
      return acr_cluster__tlsAcceptLoop(lfd, certDer, privSeed, handler, ((elapsed < 5000000n) ? al_wrap((fastErrs + 1n)) : 0n), st2);
    }
  }
}

/**
 * Start a TLS 1.3 encrypted inter-node RPC listener (port=0 picks an ephemeral port).
 * Validates certificate, 32-byte Ed25519 private seed, and listener bind synchronously before spawning.
 */
/** @param {bigint} port @param {string} certDer @param {string} privSeed @param {((a0: string) => string)} handler @caps (!io !fs-ro !actors !try !dyn) @returns {AcrCluster__ClusterTlsListener} */
function acr_cluster__clusterTlsListen(port, certDer, privSeed, handler) {
  const pub = tls.acrTlsCertPubkey(certDer);
  if (((al_len(certDer) > 262131n) || (pub === null) || (!(al_len(pub) === 32n)))) {
    throw new Error("cluster-tls-listen: invalid Ed25519 certificate");
  } else if ((!(al_len(privSeed) === 32n))) {
    throw new Error("cluster-tls-listen: invalid Ed25519 private seed");
  } else {
    const lr = net.acrTcpListenOpt(port);
    if ((lr === null)) {
      throw new Error(("cluster-tls-listen: failed to listen on port " + al_str(port)));
    } else {
      const lfd = head(lr);
      const actualPort = tail(lr);
      const sr = xaTry(
        (() => {
          return spawn(
            (() => {
              return acr_cluster__tlsAcceptLoop(lfd, certDer, privSeed, handler, 0n, acr_cluster__makeTlsaccstate(null, new Map(), new Map(), new Map(), 0n));
            }),
            null
          );
        })
      );
      if (al_eq(al_at(sr, 0n), sym("ok"))) {
        return acr_cluster__makeClustertlslistener(lfd, actualPort, certDer, pub, al_at(sr, 1n));
      } else {
        net.acrTcpClose(lfd);
        throw new Error("cluster-tls-listen: could not spawn acceptor");
      }
    }
  }
}

/** Return the bound TCP port of a running ClusterTlsListener. */
/** @param {AcrCluster__ClusterTlsListener} listener @returns {bigint} */
function acr_cluster__clusterTlsPort(listener) {
  return acr_cluster__clustertlslistenerPort(listener);
}

/** Stop the acceptor and close its sockets. Return nil if its exit is not confirmed within 5 s. */
/** @param {AcrCluster__ClusterTlsListener} listener @caps (!io !actors !try) @returns {boolean} */
function acr_cluster__clusterTlsStop(listener) {
  const spid = acr_cluster__clustertlslistenerSrvPid(listener);
  monitor(spid);
  xaTry(
    (() => {
      return send(spid, sym("stop"));
    })
  );
  net.acrTcpClose(acr_cluster__clustertlslistenerLfd(listener));
  const __xar_msg = recvTimeout(5000n); // recv-match
  if (__xar_msg === null) {
    return null;
  } else {
    const __xar_m = __xar_msg[1];
    if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
      const p = head(tail(__xar_m));
      const why = head(tail(tail(__xar_m)));
      if (al_equal(p, spid)) {
        return al_bool((!(al_eq(why, sym("error")))));
      }
    }
    return null;
  }
}

/**
 * Open a TLS 1.3 encrypted inter-node tunnel pinned to the peer's 32-byte Ed25519 public key.
 * Rejects any non-32-byte pin or mismatched server certificate key.
 */
/** @param {string} host @param {bigint} port @param {string} expectedPub @param {bigint} timeoutMs @caps (!io !fs-ro) @returns {(tls.Tlsconnection | null)} */
function acr_cluster__clusterTlsConnectPinned(host, port, expectedPub, timeoutMs) {
  if ((!(al_len(expectedPub) === 32n))) {
    return null;
  } else {
    return tls.acrTlsConnectPinned(host, port, expectedPub, timeoutMs);
  }
}

/**
 * Send an encrypted length-prefixed payload over a TLS 1.3 tunnel and await its encrypted reply.
 * Rejects unexpected trailing bytes after the reply frame; nil is terminal and closes the socket cleanly.
 */
/** @param {tls.Tlsconnection} conn @param {string} payload @param {bigint} timeoutMs @caps !io @ensures al_truthy(pair(tls.tlsconnection, str)) @returns {P} */
function acr_cluster__clusterTlsSend(conn, payload, timeoutMs) {
  const conn1 = acr_cluster__tlsWriteFrame(conn, payload);
  if ((conn1 === null)) {
    return null;
  } else {
    const fr = acr_cluster__tlsReadFrame(conn1, timeoutMs, cons("", 0n));
    if ((fr === null)) {
      tls.acrTlsClose(conn1);
      return null;
    } else {
      const data = tail(fr);
      const cursor = tail(data);
      if (al_equal(head(cursor), "")) {
        return cons(head(fr), head(data));
      } else {
        tls.acrTlsClose(head(fr));
        return null;
      }
    }
  }
}

/** Send TLS 1.3 close_notify and close the encrypted inter-node tunnel socket. */
/** @param {tls.Tlsconnection} conn @caps !io @returns {boolean} */
function acr_cluster__clusterTlsClose(conn) {
  return tls.acrTlsClose(conn);
}

