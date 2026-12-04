// [Alien pure view (js) | 36 fns, 2 structs | 29 effectful]
// effects: spawn=3
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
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
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

// module acr_cluster

// export: clusternode, clustertlslistener, demonitor, cluster-start, cluster-reg-pid, cluster-connect, cluster-register, cluster-whereis, cluster-unregister, cluster-nodes, cluster-stop, cluster-tls-listen, cluster-tls-port, cluster-tls-stop, cluster-tls-connect-pinned, cluster-tls-send, cluster-tls-close

// import acr_net as net

// import acr_tls as tls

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

/** Frame read result pairing the updated TLS connection with payload and buffered tail bytes. */
/** @typedef {[tls.Tlsconnection, [string, string]]} AcrCluster__TlsReadChunk */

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
/** @param {readonly string[]} ks @param {ReadonlyMap<string, Pid>} names @param {readonly [string, readonly Pid[]][]} acc @returns {readonly [string, readonly Pid[]][]} */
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
/** @param {ReadonlyMap<string, Pid>} names @returns {readonly [string, readonly Pid[]][]} */
function acr_cluster__namesToAlist(names) {
  return acr_cluster__namesToAlistLoop(mapKeys(names), names, null);
}

/** Broadcast a wire message to every connected peer registry actor in peers. */
// local
/** @template M @param {readonly bigint[]} ks @param {ReadonlyMap<bigint, Pid>} peers @param {M} msg @caps (!actors !try) @returns {boolean} */
function acr_cluster__broadcastPeersLoop(ks, peers, msg) {
  if ((ks === null)) {
    return true;
  } else {
    const nid = head(ks);
    if (peers.has(nid)) {
      const pp = peers.get(nid);
      xaTry(
        (() => {
          return send(pp, msg);
        })
      );
    }
    return acr_cluster__broadcastPeersLoop(tail(ks), peers, msg);
  }
}

/** Best-effort broadcast to all peer registry actors without failing on a racing disconnect. */
// local
/** @template M @param {ReadonlyMap<bigint, Pid>} peers @param {M} msg @caps (!actors !try) @returns {boolean} */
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

/** Collect all registered names currently bound to target-pid. */
// local
/** @param {readonly string[]} ks @param {ReadonlyMap<string, Pid>} names @param {Pid} target @param {readonly string[]} acc @returns {readonly string[]} */
function acr_cluster__findNamesForPid(ks, names, target, acc) {
  if ((ks === null)) {
    return acc;
  } else {
    const k = head(ks);
    if ((names.has(k) && al_equal(names.get(k), target))) {
      return acr_cluster__findNamesForPid(tail(ks), names, target, cons(k, acc));
    } else {
      return acr_cluster__findNamesForPid(tail(ks), names, target, acc);
    }
  }
}

/** Remove a list of names from names and broadcast peer-unreg notices for dead-pid. */
// local
/** @param {readonly string[]} ks @param {ReadonlyMap<string, Pid>} names @param {ReadonlyMap<bigint, Pid>} peers @param {Pid} deadPid @caps (!actors !try) @returns {ReadonlyMap<string, Pid>} */
function acr_cluster__evictNamesLoop(ks, names, peers, deadPid) {
  if ((ks === null)) {
    return names;
  } else {
    const k = head(ks);
    acr_cluster__broadcastPeers(peers, [sym("peer-unreg"), k, deadPid]);
    return acr_cluster__evictNamesLoop(tail(ks), mapDel(names, k), peers, deadPid);
  }
}

/**
 * Install a monitor on target-pid (local or remote) and update name/monitor tracking maps.
 * Returns (vec names2 rmon-names2 name-rmons2).
 */
// local
/** @param {string} name @param {Pid} target @param {ReadonlyMap<string, Pid>} names @param {ReadonlyMap<bigint, string>} rmonNames @param {ReadonlyMap<string, bigint>} nameRmons @caps (!actors !dyn) @returns {[ReadonlyMap<string, Pid>, ReadonlyMap<bigint, string>, ReadonlyMap<string, bigint>]} */
function acr_cluster__regBindName(name, target, names, rmonNames, nameRmons) {
  const hadOld = al_bool(nameRmons.has(name));
  const oldRef = (al_truthy(hadOld) ? nameRmons.get(name) : 0n);
  const _dm = (al_truthy(hadOld) ? acr_cluster__demonitor(oldRef) : null);
  const rmonNames1 = (al_truthy(hadOld) ? mapDel(rmonNames, oldRef) : rmonNames);
  const nameRmons1 = (al_truthy(hadOld) ? mapDel(nameRmons, name) : nameRmons);
  const mref = monitor(target);
  const names2 = mapPut(names, name, target);
  if (numberp(mref)) {
    const r = al_wrap((mref + 0n));
    return [names2, mapPut(rmonNames1, r, name), mapPut(nameRmons1, name, r)];
  } else {
    return [names2, rmonNames1, nameRmons1];
  }
}

/** Merge a synced (list (list name pid) ...) alist from a peer into local registry state. */
// local
/** @param {readonly [string, readonly Pid[]][]} entries @param {ReadonlyMap<string, Pid>} names @param {ReadonlyMap<bigint, string>} rmonNames @param {ReadonlyMap<string, bigint>} nameRmons @caps (!actors !dyn) @returns {[ReadonlyMap<string, Pid>, ReadonlyMap<bigint, string>, ReadonlyMap<string, bigint>]} */
function acr_cluster__regMergeAlist(entries, names, rmonNames, nameRmons) {
  if ((entries === null)) {
    return [names, rmonNames, nameRmons];
  } else {
    const ent = head(entries);
    if ((pairp(ent) && stringp(head(ent)) && pairp(tail(ent)) && al_truthy(pidp(head(tail(ent)))))) {
      const nm = head(ent);
      const tp = head(tail(ent));
      const upd = acr_cluster__regBindName(nm, tp, names, rmonNames, nameRmons);
      return acr_cluster__regMergeAlist(tail(entries), al_at(upd, 0n), al_at(upd, 1n), al_at(upd, 2n));
    } else {
      return acr_cluster__regMergeAlist(tail(entries), names, rmonNames, nameRmons);
    }
  }
}

/**
 * Add or replace a peer registry actor entry, installing a remote monitor on peer-reg-pid.
 * Returns (vec peers2 peer-rmons2 node-rmons2).
 */
// local
/** @param {bigint} peerNid @param {Pid} peerReg @param {ReadonlyMap<bigint, Pid>} peers @param {ReadonlyMap<bigint, bigint>} peerRmons @param {ReadonlyMap<bigint, bigint>} nodeRmons @caps (!actors !dyn) @returns {[ReadonlyMap<bigint, Pid>, ReadonlyMap<bigint, bigint>, ReadonlyMap<bigint, bigint>]} */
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

/** Main registry actor event loop handling local commands, peer gossip, and :DOWN eviction. */
// local
/** @param {bigint} myNid @param {bigint} myPort @param {ReadonlyMap<string, Pid>} names @param {ReadonlyMap<bigint, Pid>} peers @param {ReadonlyMap<bigint, string>} rmonNames @param {ReadonlyMap<string, bigint>} nameRmons @param {ReadonlyMap<bigint, bigint>} peerRmons @param {ReadonlyMap<bigint, bigint>} nodeRmons @caps (!net !actors !try !dyn) @returns {string} */
function acr_cluster__regLoop(myNid, myPort, names, peers, rmonNames, nameRmons, peerRmons, nodeRmons) {
  const msg = recv();
  if ((!pairp(msg))) {
    return acr_cluster__regLoop(myNid, myPort, names, peers, rmonNames, nameRmons, peerRmons, nodeRmons);
  } else {
    const tag = head(msg);
    if (al_eq(tag, sym("cmd-register"))) {
      const replyTo = nth(1n, msg);
      const nm = nth(2n, msg);
      const tp = nth(3n, msg);
      const upd = acr_cluster__regBindName(nm, tp, names, rmonNames, nameRmons);
      const names2 = al_at(upd, 0n);
      const rmonNames2 = al_at(upd, 1n);
      const nameRmons2 = al_at(upd, 2n);
      acr_cluster__broadcastPeers(peers, [sym("peer-reg"), nm, tp]);
      send(replyTo, [sym("reg-ok"), true]);
      return acr_cluster__regLoop(myNid, myPort, names2, peers, rmonNames2, nameRmons2, peerRmons, nodeRmons);
    } else if (al_eq(tag, sym("cmd-whereis"))) {
      const replyTo = nth(1n, msg);
      const nm = nth(2n, msg);
      const res = (names.has(nm) ? names.get(nm) : null);
      send(replyTo, [sym("whereis-reply"), res]);
      return acr_cluster__regLoop(myNid, myPort, names, peers, rmonNames, nameRmons, peerRmons, nodeRmons);
    } else if (al_eq(tag, sym("cmd-unregister"))) {
      const replyTo = nth(1n, msg);
      const nm = nth(2n, msg);
      const had = al_bool(names.has(nm));
      const oldPid = (al_truthy(had) ? names.get(nm) : self());
      const hadR = al_bool(nameRmons.has(nm));
      const oldRef = (al_truthy(hadR) ? nameRmons.get(nm) : 0n);
      const _dm = (al_truthy(hadR) ? acr_cluster__demonitor(oldRef) : null);
      const names2 = (al_truthy(had) ? mapDel(names, nm) : names);
      const rmonNames2 = (al_truthy(hadR) ? mapDel(rmonNames, oldRef) : rmonNames);
      const nameRmons2 = (al_truthy(hadR) ? mapDel(nameRmons, nm) : nameRmons);
      if (al_truthy(had)) {
        acr_cluster__broadcastPeers(peers, [sym("peer-unreg"), nm, oldPid]);
      }
      send(replyTo, [sym("unreg-ok"), had]);
      return acr_cluster__regLoop(myNid, myPort, names2, peers, rmonNames2, nameRmons2, peerRmons, nodeRmons);
    } else if (al_eq(tag, sym("cmd-nodes"))) {
      const replyTo = nth(1n, msg);
      send(replyTo, [sym("nodes-reply"), cons(myNid, mapKeys(peers))]);
      return acr_cluster__regLoop(myNid, myPort, names, peers, rmonNames, nameRmons, peerRmons, nodeRmons);
    } else if (al_eq(tag, sym("cmd-add-peer"))) {
      const replyTo = nth(1n, msg);
      const peerNid = nth(2n, msg);
      const peerHost = nth(3n, msg);
      const peerReg = nth(4n, msg);
      const pupd = acr_cluster__regTrackPeer(peerNid, peerReg, peers, peerRmons, nodeRmons);
      const peers2 = al_at(pupd, 0n);
      const peerRmons2 = al_at(pupd, 1n);
      const nodeRmons2 = al_at(pupd, 2n);
      xaTry(
        (() => {
          return send(
            peerReg,
            [sym("peer-hello"), myNid, peerHost, myPort, self(), acr_cluster__namesToAlist(names), replyTo]
          );
        })
      );
      return acr_cluster__regLoop(myNid, myPort, names, peers2, rmonNames, nameRmons, peerRmons2, nodeRmons2);
    } else if (al_eq(tag, sym("peer-hello"))) {
      const fromNid = nth(1n, msg);
      const fromHost = nth(2n, msg);
      const fromPort = nth(3n, msg);
      const fromReg = nth(4n, msg);
      const fromAlist = nth(5n, msg);
      const waiter = nth(6n, msg);
      const _conn = (
        ((!peers.has(fromNid)) && stringp(fromHost) && numberp(fromPort) && (fromPort > 0n))
          ? xaTry(
            (() => {
              return nodeConnect(fromNid, fromHost, fromPort);
            })
          )
          : null
      );
      const pupd = acr_cluster__regTrackPeer(fromNid, fromReg, peers, peerRmons, nodeRmons);
      const peers2 = al_at(pupd, 0n);
      const peerRmons2 = al_at(pupd, 1n);
      const nodeRmons2 = al_at(pupd, 2n);
      const mupd = acr_cluster__regMergeAlist(fromAlist, names, rmonNames, nameRmons);
      const names2 = al_at(mupd, 0n);
      const rmonNames2 = al_at(mupd, 1n);
      const nameRmons2 = al_at(mupd, 2n);
      xaTry(
        (() => {
          return send(fromReg, [sym("peer-hello-ack"), myNid, self(), acr_cluster__namesToAlist(names), waiter]);
        })
      );
      return acr_cluster__regLoop(myNid, myPort, names2, peers2, rmonNames2, nameRmons2, peerRmons2, nodeRmons2);
    } else if (al_eq(tag, sym("peer-hello-ack"))) {
      const fromAlist = nth(3n, msg);
      const waiter = nth(4n, msg);
      const mupd = acr_cluster__regMergeAlist(fromAlist, names, rmonNames, nameRmons);
      const names2 = al_at(mupd, 0n);
      const rmonNames2 = al_at(mupd, 1n);
      const nameRmons2 = al_at(mupd, 2n);
      if (al_truthy(pidp(waiter))) {
        send(waiter, [sym("peer-connected"), true]);
      }
      return acr_cluster__regLoop(myNid, myPort, names2, peers, rmonNames2, nameRmons2, peerRmons, nodeRmons);
    } else if (al_eq(tag, sym("peer-reg"))) {
      const nm = nth(1n, msg);
      const tp = nth(2n, msg);
      const upd = acr_cluster__regBindName(nm, tp, names, rmonNames, nameRmons);
      return acr_cluster__regLoop(myNid, myPort, al_at(upd, 0n), peers, al_at(upd, 1n), al_at(upd, 2n), peerRmons, nodeRmons);
    } else if (al_eq(tag, sym("peer-unreg"))) {
      const nm = nth(1n, msg);
      const tp = nth(2n, msg);
      const matches = (al_bool(names.has(nm)) && al_equal(names.get(nm), tp));
      const hadR = (al_truthy(matches) ? al_bool(nameRmons.has(nm)) : null);
      const oldRef = (al_truthy(hadR) ? nameRmons.get(nm) : 0n);
      const _dm = (al_truthy(hadR) ? acr_cluster__demonitor(oldRef) : null);
      const names2 = (al_truthy(matches) ? mapDel(names, nm) : names);
      const rmonNames2 = (al_truthy(hadR) ? mapDel(rmonNames, oldRef) : rmonNames);
      const nameRmons2 = (al_truthy(hadR) ? mapDel(nameRmons, nm) : nameRmons);
      return acr_cluster__regLoop(myNid, myPort, names2, peers, rmonNames2, nameRmons2, peerRmons, nodeRmons);
    } else if (al_eq(tag, sym("down"))) {
      const deadPid = nth(1n, msg);
      const victims = (
        al_truthy(pidp(deadPid))
          ? acr_cluster__findNamesForPid(mapKeys(names), names, deadPid, null)
          : null
      );
      const names2 = ((victims === null) ? names : acr_cluster__evictNamesLoop(victims, names, peers, deadPid));
      return acr_cluster__regLoop(myNid, myPort, names2, peers, rmonNames, nameRmons, peerRmons, nodeRmons);
    } else if (al_eq(tag, sym(":down"))) {
      const ref = nth(1n, msg);
      const deadPid = nth(2n, msg);
      const isName = (numberp(ref) && al_bool(rmonNames.has(ref)));
      const nm = (al_truthy(isName) ? rmonNames.get(ref) : "");
      const rmonNames1 = (al_truthy(isName) ? mapDel(rmonNames, ref) : rmonNames);
      const evictNm = (al_truthy(isName) ? (al_bool(names.has(nm)) && al_equal(names.get(nm), deadPid)) : null);
      const names1 = (al_truthy(evictNm) ? mapDel(names, nm) : names);
      const nameRmons1 = (al_truthy(evictNm) ? mapDel(nameRmons, nm) : nameRmons);
      const isPeer = (numberp(ref) && al_bool(peerRmons.has(ref)));
      const pnid = (al_truthy(isPeer) ? peerRmons.get(ref) : -1n);
      const peerRmons1 = (al_truthy(isPeer) ? mapDel(peerRmons, ref) : peerRmons);
      const peers1 = (
        (al_truthy(isPeer) && peers.has(pnid) && al_equal(peers.get(pnid), deadPid))
          ? mapDel(peers, pnid)
          : peers
      );
      const nodeRmons1 = (
        (al_truthy(isPeer) && nodeRmons.has(pnid) && (nodeRmons.get(pnid) === ref))
          ? mapDel(nodeRmons, pnid)
          : nodeRmons
      );
      return acr_cluster__regLoop(myNid, myPort, names1, peers1, rmonNames1, nameRmons1, peerRmons1, nodeRmons1);
    } else if (al_eq(tag, sym("cmd-stop"))) {
      const replyTo = nth(1n, msg);
      acr_cluster__demonitorStrRefs(mapKeys(nameRmons), nameRmons);
      acr_cluster__demonitorI64Refs(mapKeys(nodeRmons), nodeRmons);
      send(replyTo, [sym("stopped"), true]);
      return sym("stopped");
    } else {
      return acr_cluster__regLoop(myNid, myPort, names, peers, rmonNames, nameRmons, peerRmons, nodeRmons);
    }
  }
}

/** Start a local ACR distributed node listener on (node-id, port) and spawn its registry actor. */
/** @param {bigint} nodeId @param {bigint} port @caps (!net !actors !try !dyn) @returns {AcrCluster__ClusterNode} */
function acr_cluster__clusterStart(nodeId, port) {
  nodeListen(nodeId, port);
  const parent = self();
  const rpid = spawn(
    (() => {
      send(parent, [sym("reg-ready"), self()]);
      return acr_cluster__regLoop(nodeId, port, new Map(), new Map(), new Map(), new Map(), new Map(), new Map());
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
/** @param {AcrCluster__ClusterNode} cluster @returns {Pid} */
function acr_cluster__clusterRegPid(cluster) {
  return acr_cluster__clusternodeRegPid(cluster);
}

/** Connect this cluster node to a remote peer node, install bidirectional remote monitors, and sync names. */
/** @param {AcrCluster__ClusterNode} cluster @param {bigint} peerNodeId @param {string} host @param {bigint} peerPort @param {Pid} peerRegPid @caps (!net !actors !dyn) @returns {boolean} */
function acr_cluster__clusterConnect(cluster, peerNodeId, host, peerPort, peerRegPid) {
  nodeConnect(peerNodeId, host, peerPort);
  send(
    acr_cluster__clusternodeRegPid(cluster),
    [sym("cmd-add-peer"), self(), peerNodeId, host, peerRegPid]
  );
  const __xar_msg = recvTimeout(5000n); // recv-match
  if (__xar_msg === null) {
    return null;
  } else {
    const __xar_m = __xar_msg[1];
    if ((isPair(__xar_m) && (head(__xar_m) === sym("peer-connected")) && (isPair(tail(__xar_m)) && true && (tail(tail(__xar_m)) === null)))) {
      const ok = head(tail(__xar_m));
      return al_bool((!(ok === null)));
    }
    return null;
  }
}

/** Register target-pid under global cluster name, replicating to peers and monitoring target-pid for exit. */
/** @param {AcrCluster__ClusterNode} cluster @param {string} name @param {Pid} targetPid @caps (!actors !dyn) @returns {boolean} */
function acr_cluster__clusterRegister(cluster, name, targetPid) {
  send(acr_cluster__clusternodeRegPid(cluster), [sym("cmd-register"), self(), name, targetPid]);
  const __xar_msg = recvTimeout(5000n); // recv-match
  if (__xar_msg === null) {
    return null;
  } else {
    const __xar_m = __xar_msg[1];
    if ((isPair(__xar_m) && (head(__xar_m) === sym("reg-ok")) && (isPair(tail(__xar_m)) && true && (tail(tail(__xar_m)) === null)))) {
      const ok = head(tail(__xar_m));
      return al_bool((!(ok === null)));
    }
    return null;
  }
}

/** Look up the live pid (local or remote) registered under name across the cluster, or return nil. */
/** @param {AcrCluster__ClusterNode} cluster @param {string} name @caps (!actors !dyn) @returns {(Pid | null)} */
function acr_cluster__clusterWhereis(cluster, name) {
  send(acr_cluster__clusternodeRegPid(cluster), [sym("cmd-whereis"), self(), name]);
  const __xar_msg = recvTimeout(5000n); // recv-match
  if (__xar_msg === null) {
    return null;
  } else {
    const __xar_m = __xar_msg[1];
    if ((isPair(__xar_m) && (head(__xar_m) === sym("whereis-reply")) && (isPair(tail(__xar_m)) && true && (tail(tail(__xar_m)) === null)))) {
      const res = head(tail(__xar_m));
      if (al_truthy(pidp(res))) {
        return res;
      } else {
        return null;
      }
    }
    return null;
  }
}

/** Remove name from the cluster registry and propagate unregistration to connected peers. */
/** @param {AcrCluster__ClusterNode} cluster @param {string} name @caps (!actors !dyn) @returns {boolean} */
function acr_cluster__clusterUnregister(cluster, name) {
  send(acr_cluster__clusternodeRegPid(cluster), [sym("cmd-unregister"), self(), name]);
  const __xar_msg = recvTimeout(5000n); // recv-match
  if (__xar_msg === null) {
    return null;
  } else {
    const __xar_m = __xar_msg[1];
    if ((isPair(__xar_m) && (head(__xar_m) === sym("unreg-ok")) && (isPair(tail(__xar_m)) && true && (tail(tail(__xar_m)) === null)))) {
      const ok = head(tail(__xar_m));
      return al_bool((!(ok === null)));
    }
    return null;
  }
}

/** Return the list of currently connected live cluster node IDs (including this node). */
/** @param {AcrCluster__ClusterNode} cluster @caps (!actors !dyn) @returns {readonly bigint[]} */
function acr_cluster__clusterNodes(cluster) {
  send(acr_cluster__clusternodeRegPid(cluster), [sym("cmd-nodes"), self()]);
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
  send(acr_cluster__clusternodeRegPid(cluster), [sym("cmd-stop"), self()]);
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

/** Encode an unsigned 32-bit frame length in big-endian byte order. */
// local
/** @param {bigint} n @returns {string} */
function acr_cluster__tlsEncodeU32Be(n) {
  return (bytesByte(((n >> 24n) & 255n)) + bytesByte(((n >> 16n) & 255n)) + bytesByte(((n >> 8n) & 255n)) + bytesByte((n & 255n)));
}

/** Decode a 4-byte big-endian unsigned integer from the front of s. */
// local
/** @param {string} s @returns {bigint} */
function acr_cluster__tlsDecodeU32Be(s) {
  return (al_wrap((al_at(s, 0n) << 24n)) | (al_wrap((al_at(s, 1n) << 16n)) | (al_wrap((al_at(s, 2n) << 8n)) | al_at(s, 3n))));
}

/**
 * Gather decrypted records in reverse order, then join once. Keep only the final record's suffix
 * as the next frame's buffer. Bound consecutive empty records, which do not advance the frame.
 */
// local
/** @param {tls.Tlsconnection} conn @param {bigint} want @param {bigint} timeoutMs @param {readonly string[]} parts @param {bigint} emptyLeft @caps !io @returns {(AcrCluster__TlsReadChunk | null)} */
function acr_cluster__tlsReadChunks(conn, want, timeoutMs, parts, emptyLeft) {
  const rd = tls.acrTlsRead(conn, timeoutMs);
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
        return acr_cluster__tlsReadChunks(next, want, timeoutMs, parts, al_wrap((emptyLeft - 1n)));
      }
    } else if ((n < want)) {
      return acr_cluster__tlsReadChunks(next, al_wrap((want - n)), timeoutMs, cons(chunk, parts), 16n);
    } else {
      const piece = ((want === n) ? chunk : al_sub(chunk, 0n, want));
      const rest = ((want === n) ? "" : al_sub(chunk, want, n));
      const payload = ((parts === null) ? piece : bytesConcat(reverse(cons(piece, parts))));
      return cons(next, cons(payload, rest));
    }
  }
}

/** Consume an already-buffered frame without joining or copying bytes beyond its end. */
// local
/** @param {tls.Tlsconnection} conn @param {bigint} want @param {bigint} timeoutMs @param {string} acc @caps !io @returns {(AcrCluster__TlsReadChunk | null)} */
function acr_cluster__tlsReadExact(conn, want, timeoutMs, acc) {
  const n = al_len(acc);
  if ((want === n)) {
    return cons(conn, cons(acc, ""));
  } else if ((want === 0n)) {
    return cons(conn, cons("", acc));
  } else if ((want < n)) {
    return cons(conn, cons(al_sub(acc, 0n, want), al_sub(acc, want, n)));
  } else {
    return acr_cluster__tlsReadChunks(conn, al_wrap((want - n)), timeoutMs, ((n === 0n) ? null : [acc]), 16n);
  }
}

/**
 * Read one length-prefixed frame ([u32-be len][payload], max 4 MiB) over TLS 1.3.
 * Caller retains ownership of conn on nil and must close it.
 */
// local
/** @param {tls.Tlsconnection} conn @param {bigint} timeoutMs @param {string} buf @caps !io @returns {(AcrCluster__TlsReadChunk | null)} */
function acr_cluster__tlsReadFrame(conn, timeoutMs, buf) {
  const hdr = acr_cluster__tlsReadExact(conn, 4n, timeoutMs, buf);
  if ((hdr === null)) {
    return null;
  } else {
    const conn1 = head(hdr);
    const hlenStr = head(tail(hdr));
    const rest1 = tail(tail(hdr));
    const plen = acr_cluster__tlsDecodeU32Be(hlenStr);
    if (((plen < 0n) || (plen > 4194304n))) {
      return null;
    } else {
      return acr_cluster__tlsReadExact(conn1, plen, timeoutMs, rest1);
    }
  }
}

/**
 * Write one length-prefixed frame ([u32-be len][payload], max 4 MiB) over TLS 1.3.
 * Returning nil is always terminal and closes the underlying socket (including >4 MiB errors).
 */
// local
/** @param {tls.Tlsconnection} conn @param {string} payload @caps !io @returns {(tls.Tlsconnection | null)} */
function acr_cluster__tlsWriteFrame(conn, payload) {
  const plen = al_len(payload);
  if ((plen > 4194304n)) {
    tls.acrTlsClose(conn);
    return null;
  } else {
    return tls.acrTlsWrite(conn, (acr_cluster__tlsEncodeU32Be(plen) + payload));
  }
}

/**
 * Serve persistent length-prefixed encrypted RPC frames on one accepted TLS 1.3 connection.
 * Closes the accepted socket on EOF, read/frame errors, handler exceptions, and >4 MiB replies.
 */
// local
/** @param {tls.Tlsconnection} conn @param {((a0: string) => string)} handler @param {string} buf @caps (!io !try !dyn) @returns {boolean} */
function acr_cluster__tlsConnLoop(conn, handler, buf) {
  const fr = acr_cluster__tlsReadFrame(conn, 30000n, buf);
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

/**
 * Accept TLS 1.3 peer connections in a green actor loop and spawn a handler actor per tunnel.
 * Continues accepting after client handshake failures (e.g. bad pin) and exits cleanly on 'stop or closed lfd.
 */
// local
/** @param {bigint} lfd @param {string} certDer @param {string} privSeed @param {((a0: string) => string)} handler @param {bigint} fastErrs @caps (!io !fs-ro !actors !try !dyn) @returns {boolean} */
function acr_cluster__tlsAcceptLoop(lfd, certDer, privSeed, handler, fastErrs) {
  const stopMsg = recvTimeout(0n);
  if ((pairp(stopMsg) && al_eq(tail(stopMsg), sym("stop")))) {
    return true;
  } else {
    const t0 = sysTimeNs();
    const conn = tls.acrTlsAccept(lfd, certDer, privSeed, 60000n);
    if ((!(conn === null))) {
      spawn(
        (() => {
          return acr_cluster__tlsConnLoop(conn, handler, "");
        }),
        null
      );
      return acr_cluster__tlsAcceptLoop(lfd, certDer, privSeed, handler, 0n);
    } else {
      const stop2 = recvTimeout(0n);
      const elapsed = al_wrap((sysTimeNs() - t0));
      if ((pairp(stop2) && al_eq(tail(stop2), sym("stop")))) {
        return true;
      } else if (((elapsed < 5000000n) && (fastErrs >= 8n))) {
        return null;
      } else {
        return acr_cluster__tlsAcceptLoop(lfd, certDer, privSeed, handler, ((elapsed < 5000000n) ? al_wrap((fastErrs + 1n)) : 0n));
      }
    }
  }
}

/**
 * Start a TLS 1.3 encrypted inter-node RPC listener (port=0 picks an ephemeral port).
 * handler maps each decrypted request payload string to its response payload string.
 */
/** @param {bigint} port @param {string} certDer @param {string} privSeed @param {((a0: string) => string)} handler @caps (!io !fs-ro !actors !try !dyn) @returns {AcrCluster__ClusterTlsListener} */
function acr_cluster__clusterTlsListen(port, certDer, privSeed, handler) {
  const pub = tls.acrTlsCertPubkey(certDer);
  if (((pub === null) || (!(al_len(pub) === 32n)))) {
    throw new Error("cluster-tls-listen: invalid Ed25519 certificate");
  } else {
    const lr = net.acrTcpListen(port);
    const lfd = head(lr);
    const actualPort = tail(lr);
    const parent = self();
    const spid = spawn(
      (() => {
        send(parent, [sym("tls-ready"), actualPort]);
        return acr_cluster__tlsAcceptLoop(lfd, certDer, privSeed, handler, 0n);
      }),
      null
    );
    const __xar_msg = recvTimeout(5000n); // recv-match
    if (__xar_msg === null) {
      net.acrTcpClose(lfd);
      throw new Error("cluster-tls-listen: startup timeout");
    } else {
      const __xar_m = __xar_msg[1];
      if ((isPair(__xar_m) && (head(__xar_m) === sym("tls-ready")) && (isPair(tail(__xar_m)) && true && (tail(tail(__xar_m)) === null)))) {
        const p = head(tail(__xar_m));
        return acr_cluster__makeClustertlslistener(lfd, p, certDer, pub, spid);
      }
      return null;
    }
  }
}

/** Return the bound TCP port of a running ClusterTlsListener. */
/** @param {AcrCluster__ClusterTlsListener} listener @returns {bigint} */
function acr_cluster__clusterTlsPort(listener) {
  return acr_cluster__clustertlslistenerPort(listener);
}

/** Stop a running ClusterTlsListener by signaling its accept actor and closing its listening socket. */
/** @param {AcrCluster__ClusterTlsListener} listener @caps (!io !actors) @returns {boolean} */
function acr_cluster__clusterTlsStop(listener) {
  send(acr_cluster__clustertlslistenerSrvPid(listener), sym("stop"));
  return net.acrTcpClose(acr_cluster__clustertlslistenerLfd(listener));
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
 * Returns (cons updated-conn reply-str); nil is terminal and closes the socket cleanly on all errors/timeouts.
 */
/** @param {tls.Tlsconnection} conn @param {string} payload @param {bigint} timeoutMs @caps !io @ensures al_truthy(pair(tls.tlsconnection, str)) @returns {P} */
function acr_cluster__clusterTlsSend(conn, payload, timeoutMs) {
  const conn1 = acr_cluster__tlsWriteFrame(conn, payload);
  if ((conn1 === null)) {
    return null;
  } else {
    const fr = acr_cluster__tlsReadFrame(conn1, timeoutMs, "");
    if ((fr === null)) {
      tls.acrTlsClose(conn1);
      return null;
    } else {
      return cons(head(fr), head(tail(fr)));
    }
  }
}

/** Send TLS 1.3 close_notify and close the encrypted inter-node tunnel socket. */
/** @param {tls.Tlsconnection} conn @caps !io @returns {boolean} */
function acr_cluster__clusterTlsClose(conn) {
  return tls.acrTlsClose(conn);
}

