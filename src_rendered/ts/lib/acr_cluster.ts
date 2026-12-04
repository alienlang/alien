// [Alien pure view (ts) | 37 fns, 3 structs | 29 effectful]
// effects: spawn=3
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a: any, b: any): any { // equal: structural; returns true or null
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
function al_bytes(s: any): any { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out: number[] = [];
  for (const ch of s) {
    const c = ch.codePointAt(0)!;
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_idx(i: any): number { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_at(v: any, i: any): any { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_len(v: any): any { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

import * as net from "./acr_net";

import * as tls from "./acr_tls";

export namespace acr_cluster {
  // export: clusternode, clustertlslistener, clusterregmsg, demonitor, cluster-start, cluster-reg-pid, cluster-connect, cluster-register, cluster-whereis, cluster-unregister, cluster-nodes, cluster-stop, cluster-tls-listen, cluster-tls-port, cluster-tls-stop, cluster-tls-connect-pinned, cluster-tls-send, cluster-tls-close

  /** Opaque actor handle stored in the cluster registry (the registry only monitors and returns it). */
  export type RegTargetPid = Pid<string>;

  /** Serializable name->pid entry used during peer synchronization. */
  export type RegAlistEntry = [string, readonly RegTargetPid[]];

  /** Reply messages sent back to local cluster-* callers. */
  export type RegCallerReply = [string, readonly (boolean | RegTargetPid | null | readonly bigint[])[]];

  /** Messages accepted by a cluster registry coordinator actor (local commands and peer gossip). */
  export type ClusterRegMsg = { tag: "RegCmdRegister"; replyTo: Pid<RegCallerReply>; name: string; targetPid: RegTargetPid } | { tag: "RegCmdWhereis"; replyTo: Pid<RegCallerReply>; name: string } | { tag: "RegCmdUnregister"; replyTo: Pid<RegCallerReply>; name: string } | { tag: "RegCmdNodes"; replyTo: Pid<RegCallerReply> } | { tag: "RegCmdAddPeer"; replyTo: Pid<RegCallerReply>; peerNid: bigint; peerHost: string; peerRegPid: Pid<ClusterRegMsg> } | { tag: "RegCmdStop"; replyTo: Pid<RegCallerReply> } | { tag: "RegPeerHello"; fromNid: bigint; fromHost: string; fromPort: bigint; fromReg: Pid<ClusterRegMsg>; fromAlist: readonly RegAlistEntry[]; waiter: Pid<RegCallerReply> } | { tag: "RegPeerHelloAck"; fromNid: bigint; fromReg: Pid<ClusterRegMsg>; fromAlist: readonly RegAlistEntry[]; waiter: Pid<RegCallerReply> } | { tag: "RegPeerReg"; name: string; targetPid: RegTargetPid } | { tag: "RegPeerUnreg"; name: string; targetPid: RegTargetPid };
  export function RegCmdRegister(replyTo: Pid<RegCallerReply>, name: string, targetPid: RegTargetPid): ClusterRegMsg { return { tag: "RegCmdRegister", replyTo, name, targetPid }; }
  export function RegCmdWhereis(replyTo: Pid<RegCallerReply>, name: string): ClusterRegMsg { return { tag: "RegCmdWhereis", replyTo, name }; }
  export function RegCmdUnregister(replyTo: Pid<RegCallerReply>, name: string): ClusterRegMsg { return { tag: "RegCmdUnregister", replyTo, name }; }
  export function RegCmdNodes(replyTo: Pid<RegCallerReply>): ClusterRegMsg { return { tag: "RegCmdNodes", replyTo }; }
  export function RegCmdAddPeer(replyTo: Pid<RegCallerReply>, peerNid: bigint, peerHost: string, peerRegPid: Pid<ClusterRegMsg>): ClusterRegMsg { return { tag: "RegCmdAddPeer", replyTo, peerNid, peerHost, peerRegPid }; }
  export function RegCmdStop(replyTo: Pid<RegCallerReply>): ClusterRegMsg { return { tag: "RegCmdStop", replyTo }; }
  export function RegPeerHello(fromNid: bigint, fromHost: string, fromPort: bigint, fromReg: Pid<ClusterRegMsg>, fromAlist: readonly RegAlistEntry[], waiter: Pid<RegCallerReply>): ClusterRegMsg { return { tag: "RegPeerHello", fromNid, fromHost, fromPort, fromReg, fromAlist, waiter }; }
  export function RegPeerHelloAck(fromNid: bigint, fromReg: Pid<ClusterRegMsg>, fromAlist: readonly RegAlistEntry[], waiter: Pid<RegCallerReply>): ClusterRegMsg { return { tag: "RegPeerHelloAck", fromNid, fromReg, fromAlist, waiter }; }
  export function RegPeerReg(name: string, targetPid: RegTargetPid): ClusterRegMsg { return { tag: "RegPeerReg", name, targetPid }; }
  export function RegPeerUnreg(name: string, targetPid: RegTargetPid): ClusterRegMsg { return { tag: "RegPeerUnreg", name, targetPid }; }

  /** Handle to a running local ACR cluster registry node. */
  export interface ClusterNode {
    readonly nodeId: bigint;
    readonly port: bigint;
    readonly regPid: Pid<ClusterRegMsg>;
  }

  /** Handle to a running TLS 1.3 encrypted inter-node RPC listener. */
  export interface ClusterTlsListener {
    readonly lfd: bigint;
    readonly port: bigint;
    readonly certDer: string;
    readonly pubKey: string;
    readonly srvPid: Pid<string>;
  }

  /** Frame read result pairing the updated TLS connection with payload and buffered tail bytes. */
  export type TlsReadChunk = [tls.Tlsconnection, [string, string]];

  /**
   * Non-inlinable hook stub rewritten by src/xa_acr_pass.aln to (call.rt (sym rt_acr_demonitor) ref).
   * Calls (self) so stock -O2 leaf inlining never eliminates the direct call site.
   */
  // local
  /** @caps !actors */
  function __acr_rt_demonitor(ref: bigint): boolean {
    const _s = self();
    if (al_truthy(pidp(_s))) {
      return al_bool((ref >= 0n));
    } else {
      return null;
    }
  }

  /** Cancel an active remote monitor by reference so subsequent :DOWN notifications are dropped. */
  /** @caps !actors */
  export function demonitor(ref: bigint): boolean {
    return __acr_rt_demonitor(ref);
  }

  /** Convert a name->pid registry map into a serializable list of (list name pid) entries. */
  // local
  function namesToAlistLoop(ks: readonly string[], names: ReadonlyMap<string, RegTargetPid>, acc: readonly RegAlistEntry[]): readonly RegAlistEntry[] {
    if ((ks === null)) {
      return acc;
    } else {
      const k = head(ks);
      if (names.has(k)) {
        return namesToAlistLoop(tail(ks), names, cons(cons(k, cons(names.get(k), null)), acc));
      } else {
        return namesToAlistLoop(tail(ks), names, acc);
      }
    }
  }

  /** Serialize all active registry name bindings for initial peer synchronization. */
  // local
  function namesToAlist(names: ReadonlyMap<string, RegTargetPid>): readonly RegAlistEntry[] {
    return namesToAlistLoop(mapKeys(names), names, null);
  }

  /** Broadcast a wire message to every connected peer registry actor in peers. */
  // local
  /** @caps (!actors !try) */
  function broadcastPeersLoop<M>(ks: readonly bigint[], peers: ReadonlyMap<bigint, Pid<M>>, msg: M): boolean {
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
      return broadcastPeersLoop(tail(ks), peers, msg);
    }
  }

  /** Best-effort broadcast to all peer registry actors without failing on a racing disconnect. */
  // local
  /** @caps (!actors !try) */
  function broadcastPeers<M>(peers: ReadonlyMap<bigint, Pid<M>>, msg: M): boolean {
    return broadcastPeersLoop(mapKeys(peers), peers, msg);
  }

  /** Demonitor every remote monitor ref stored in a string->ref map. */
  // local
  /** @caps !actors */
  function demonitorStrRefs(ks: readonly string[], m: ReadonlyMap<string, bigint>): boolean {
    if ((ks === null)) {
      return true;
    } else {
      const k = head(ks);
      if (m.has(k)) {
        demonitor(m.get(k));
      }
      return demonitorStrRefs(tail(ks), m);
    }
  }

  /** Demonitor every remote monitor ref stored in an i64->ref map. */
  // local
  /** @caps !actors */
  function demonitorI64Refs(ks: readonly bigint[], m: ReadonlyMap<bigint, bigint>): boolean {
    if ((ks === null)) {
      return true;
    } else {
      const k = head(ks);
      if (m.has(k)) {
        demonitor(m.get(k));
      }
      return demonitorI64Refs(tail(ks), m);
    }
  }

  /** Collect all registered names currently bound to target-pid. */
  // local
  function findNamesForPid(ks: readonly string[], names: ReadonlyMap<string, RegTargetPid>, target: RegTargetPid, acc: readonly string[]): readonly string[] {
    if ((ks === null)) {
      return acc;
    } else {
      const k = head(ks);
      if ((names.has(k) && al_equal(names.get(k), target))) {
        return findNamesForPid(tail(ks), names, target, cons(k, acc));
      } else {
        return findNamesForPid(tail(ks), names, target, acc);
      }
    }
  }

  /** Remove a list of names from names and broadcast peer-unreg notices for dead-pid. */
  // local
  /** @caps (!actors !try) */
  function evictNamesLoop(ks: readonly string[], names: ReadonlyMap<string, RegTargetPid>, peers: ReadonlyMap<bigint, Pid<ClusterRegMsg>>, deadPid: RegTargetPid): ReadonlyMap<string, RegTargetPid> {
    if ((ks === null)) {
      return names;
    } else {
      const k = head(ks);
      broadcastPeers(peers, RegPeerUnreg(k, deadPid));
      return evictNamesLoop(tail(ks), mapDel(names, k), peers, deadPid);
    }
  }

  /**
   * Install a monitor on target-pid (local or remote) and update name/monitor tracking maps.
   * Returns (vec names2 rmon-names2 name-rmons2).
   */
  // local
  /** @caps (!actors !dyn) */
  function regBindName(name: string, target: RegTargetPid, names: ReadonlyMap<string, RegTargetPid>, rmonNames: ReadonlyMap<bigint, string>, nameRmons: ReadonlyMap<string, bigint>): [ReadonlyMap<string, RegTargetPid>, ReadonlyMap<bigint, string>, ReadonlyMap<string, bigint>] {
    const hadOld = al_bool(nameRmons.has(name));
    const oldRef = (al_truthy(hadOld) ? nameRmons.get(name) : 0n);
    const _dm = (al_truthy(hadOld) ? demonitor(oldRef) : null);
    const rmonNames1 = (al_truthy(hadOld) ? mapDel(rmonNames, oldRef) : rmonNames);
    const nameRmons1 = (al_truthy(hadOld) ? mapDel(nameRmons, name) : nameRmons);
    const mref = monitor(target);
    const names2 = mapPut(names, name, target);
    if (numberp(mref)) {
      const r: bigint = al_wrap((mref + 0n));
      return [names2, mapPut(rmonNames1, r, name), mapPut(nameRmons1, name, r)];
    } else {
      return [names2, rmonNames1, nameRmons1];
    }
  }

  /** Merge a synced (list (list name pid) ...) alist from a peer into local registry state. */
  // local
  /** @caps (!actors !dyn) */
  function regMergeAlist(entries: readonly RegAlistEntry[], names: ReadonlyMap<string, RegTargetPid>, rmonNames: ReadonlyMap<bigint, string>, nameRmons: ReadonlyMap<string, bigint>): [ReadonlyMap<string, RegTargetPid>, ReadonlyMap<bigint, string>, ReadonlyMap<string, bigint>] {
    if ((entries === null)) {
      return [names, rmonNames, nameRmons];
    } else {
      const ent = head(entries);
      if ((pairp(ent) && stringp(head(ent)) && pairp(tail(ent)) && al_truthy(pidp(head(tail(ent)))))) {
        const nm = head(ent);
        const tp = head(tail(ent));
        const upd = regBindName(nm, tp, names, rmonNames, nameRmons);
        return regMergeAlist(tail(entries), al_at(upd, 0n), al_at(upd, 1n), al_at(upd, 2n));
      } else {
        return regMergeAlist(tail(entries), names, rmonNames, nameRmons);
      }
    }
  }

  /**
   * Add or replace a peer registry actor entry, installing a remote monitor on peer-reg-pid.
   * Returns (vec peers2 peer-rmons2 node-rmons2).
   */
  // local
  /** @caps (!actors !dyn) */
  function regTrackPeer(peerNid: bigint, peerReg: Pid<ClusterRegMsg>, peers: ReadonlyMap<bigint, Pid<ClusterRegMsg>>, peerRmons: ReadonlyMap<bigint, bigint>, nodeRmons: ReadonlyMap<bigint, bigint>): [ReadonlyMap<bigint, Pid<ClusterRegMsg>>, ReadonlyMap<bigint, bigint>, ReadonlyMap<bigint, bigint>] {
    const hadOld = al_bool(nodeRmons.has(peerNid));
    const oldRef = (al_truthy(hadOld) ? nodeRmons.get(peerNid) : 0n);
    const _dm = (al_truthy(hadOld) ? demonitor(oldRef) : null);
    const peerRmons1 = (al_truthy(hadOld) ? mapDel(peerRmons, oldRef) : peerRmons);
    const nodeRmons1 = (al_truthy(hadOld) ? mapDel(nodeRmons, peerNid) : nodeRmons);
    const peers1 = mapPut(peers, peerNid, peerReg);
    const mref = monitor(peerReg);
    if (numberp(mref)) {
      const r: bigint = al_wrap((mref + 0n));
      return [peers1, mapPut(peerRmons1, r, peerNid), mapPut(nodeRmons1, peerNid, r)];
    } else {
      return [peers1, peerRmons1, nodeRmons1];
    }
  }

  /**
   * Erase the message-type parameter of a pid for storage in the heterogeneous named registry.
   * The registry never sends user messages to registered pids; it only monitors and returns them.
   */
  // local
  function regErasePid<M>(p: Pid<M>): RegTargetPid {
    return nth(0n, [p, sym("pid")]);
  }

  /** Main registry actor event loop handling local commands, peer gossip, and :DOWN eviction. */
  // local
  /** @caps (!net !actors !try !dyn) */
  function regLoop(myNid: bigint, myPort: bigint, names: ReadonlyMap<string, RegTargetPid>, peers: ReadonlyMap<bigint, Pid<ClusterRegMsg>>, rmonNames: ReadonlyMap<bigint, string>, nameRmons: ReadonlyMap<string, bigint>, peerRmons: ReadonlyMap<bigint, bigint>, nodeRmons: ReadonlyMap<bigint, bigint>): string {
    const msg = recv();
    if (pairp(msg)) {
      const tag = head(msg);
      if (al_eq(tag, sym("down"))) {
        const deadPid = nth(1n, msg);
        const victims = (al_truthy(pidp(deadPid)) ? findNamesForPid(mapKeys(names), names, deadPid, null) : null);
        const names2 = ((victims === null) ? names : evictNamesLoop(victims, names, peers, deadPid));
        return regLoop(myNid, myPort, names2, peers, rmonNames, nameRmons, peerRmons, nodeRmons);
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
        return regLoop(myNid, myPort, names1, peers1, rmonNames1, nameRmons1, peerRmons1, nodeRmons1);
      } else {
        return regLoop(myNid, myPort, names, peers, rmonNames, nameRmons, peerRmons, nodeRmons);
      }
    } else if (al_truthy(clusterregmsgP(msg))) {
      const __xar_m = msg;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RegCmdRegister")) {
        const replyTo = __xar_m.replyTo;
        const nm = __xar_m.name;
        const tp = __xar_m.targetPid;
        const upd = regBindName(nm, tp, names, rmonNames, nameRmons);
        const names2 = al_at(upd, 0n);
        const rmonNames2 = al_at(upd, 1n);
        const nameRmons2 = al_at(upd, 2n);
        broadcastPeers(peers, RegPeerReg(nm, tp));
        send(replyTo, [sym("reg-ok"), true]);
        return regLoop(myNid, myPort, names2, peers, rmonNames2, nameRmons2, peerRmons, nodeRmons);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RegCmdWhereis")) {
        const replyTo = __xar_m.replyTo;
        const nm = __xar_m.name;
        const res = (names.has(nm) ? names.get(nm) : null);
        send(replyTo, [sym("whereis-reply"), res]);
        return regLoop(myNid, myPort, names, peers, rmonNames, nameRmons, peerRmons, nodeRmons);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RegCmdUnregister")) {
        const replyTo = __xar_m.replyTo;
        const nm = __xar_m.name;
        const had = al_bool(names.has(nm));
        const oldPid = (al_truthy(had) ? names.get(nm) : self());
        const hadR = al_bool(nameRmons.has(nm));
        const oldRef = (al_truthy(hadR) ? nameRmons.get(nm) : 0n);
        const _dm = (al_truthy(hadR) ? demonitor(oldRef) : null);
        const names2 = (al_truthy(had) ? mapDel(names, nm) : names);
        const rmonNames2 = (al_truthy(hadR) ? mapDel(rmonNames, oldRef) : rmonNames);
        const nameRmons2 = (al_truthy(hadR) ? mapDel(nameRmons, nm) : nameRmons);
        if (al_truthy(had)) {
          broadcastPeers(peers, RegPeerUnreg(nm, oldPid));
        }
        send(replyTo, [sym("unreg-ok"), had]);
        return regLoop(myNid, myPort, names2, peers, rmonNames2, nameRmons2, peerRmons, nodeRmons);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RegCmdNodes")) {
        const replyTo = __xar_m.replyTo;
        send(replyTo, [sym("nodes-reply"), cons(myNid, mapKeys(peers))]);
        return regLoop(myNid, myPort, names, peers, rmonNames, nameRmons, peerRmons, nodeRmons);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RegCmdAddPeer")) {
        const replyTo = __xar_m.replyTo;
        const peerNid = __xar_m.peerNid;
        const peerHost = __xar_m.peerHost;
        const peerReg = __xar_m.peerRegPid;
        const pupd = regTrackPeer(peerNid, peerReg, peers, peerRmons, nodeRmons);
        const peers2 = al_at(pupd, 0n);
        const peerRmons2 = al_at(pupd, 1n);
        const nodeRmons2 = al_at(pupd, 2n);
        xaTry(
          (() => {
            return send(peerReg, RegPeerHello(myNid, peerHost, myPort, self(), namesToAlist(names), replyTo));
          })
        );
        return regLoop(myNid, myPort, names, peers2, rmonNames, nameRmons, peerRmons2, nodeRmons2);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RegPeerHello")) {
        const fromNid = __xar_m.fromNid;
        const fromHost = __xar_m.fromHost;
        const fromPort = __xar_m.fromPort;
        const fromReg = __xar_m.fromReg;
        const fromAlist = __xar_m.fromAlist;
        const waiter = __xar_m.waiter;
        const _conn = (
          ((!peers.has(fromNid)) && stringp(fromHost) && numberp(fromPort) && (fromPort > 0n))
            ? xaTry(
              (() => {
                return nodeConnect(fromNid, fromHost, fromPort);
              })
            )
            : null
        );
        const pupd = regTrackPeer(fromNid, fromReg, peers, peerRmons, nodeRmons);
        const peers2 = al_at(pupd, 0n);
        const peerRmons2 = al_at(pupd, 1n);
        const nodeRmons2 = al_at(pupd, 2n);
        const mupd = regMergeAlist(fromAlist, names, rmonNames, nameRmons);
        const names2 = al_at(mupd, 0n);
        const rmonNames2 = al_at(mupd, 1n);
        const nameRmons2 = al_at(mupd, 2n);
        xaTry(
          (() => {
            return send(fromReg, RegPeerHelloAck(myNid, self(), namesToAlist(names), waiter));
          })
        );
        return regLoop(myNid, myPort, names2, peers2, rmonNames2, nameRmons2, peerRmons2, nodeRmons2);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RegPeerHelloAck")) {
        const _fromNid = __xar_m.fromNid;
        const _fromReg = __xar_m.fromReg;
        const fromAlist = __xar_m.fromAlist;
        const waiter = __xar_m.waiter;
        const mupd = regMergeAlist(fromAlist, names, rmonNames, nameRmons);
        const names2 = al_at(mupd, 0n);
        const rmonNames2 = al_at(mupd, 1n);
        const nameRmons2 = al_at(mupd, 2n);
        if (al_truthy(pidp(waiter))) {
          send(waiter, [sym("peer-connected"), true]);
        }
        return regLoop(myNid, myPort, names2, peers, rmonNames2, nameRmons2, peerRmons, nodeRmons);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RegPeerReg")) {
        const nm = __xar_m.name;
        const tp = __xar_m.targetPid;
        const upd = regBindName(nm, tp, names, rmonNames, nameRmons);
        return regLoop(myNid, myPort, al_at(upd, 0n), peers, al_at(upd, 1n), al_at(upd, 2n), peerRmons, nodeRmons);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RegPeerUnreg")) {
        const nm = __xar_m.name;
        const tp = __xar_m.targetPid;
        const matches = (al_bool(names.has(nm)) && al_equal(names.get(nm), tp));
        const hadR = (al_truthy(matches) ? al_bool(nameRmons.has(nm)) : null);
        const oldRef = (al_truthy(hadR) ? nameRmons.get(nm) : 0n);
        const _dm = (al_truthy(hadR) ? demonitor(oldRef) : null);
        const names2 = (al_truthy(matches) ? mapDel(names, nm) : names);
        const rmonNames2 = (al_truthy(hadR) ? mapDel(rmonNames, oldRef) : rmonNames);
        const nameRmons2 = (al_truthy(hadR) ? mapDel(nameRmons, nm) : nameRmons);
        return regLoop(myNid, myPort, names2, peers, rmonNames2, nameRmons2, peerRmons, nodeRmons);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "RegCmdStop")) {
        const replyTo = __xar_m.replyTo;
        demonitorStrRefs(mapKeys(nameRmons), nameRmons);
        demonitorI64Refs(mapKeys(nodeRmons), nodeRmons);
        send(replyTo, [sym("stopped"), true]);
        return sym("stopped");
      }
      return null;
    } else {
      return regLoop(myNid, myPort, names, peers, rmonNames, nameRmons, peerRmons, nodeRmons);
    }
  }

  /** Start a local ACR distributed node listener on (node-id, port) and spawn its registry actor. */
  /** @caps (!net !actors !try !dyn) */
  export function clusterStart(nodeId: bigint, port: bigint): ClusterNode {
    nodeListen(nodeId, port);
    const parent = self();
    const rpid = spawn(
      (() => {
        send(parent, [sym("reg-ready"), self()]);
        return regLoop(nodeId, port, new Map(), new Map(), new Map(), new Map(), new Map(), new Map());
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
        return makeClusternode(nodeId, port, p);
      }
      return null;
    }
  }

  /** Return the registry coordinator actor pid of a running ClusterNode. */
  export function clusterRegPid(cluster: ClusterNode): Pid<ClusterRegMsg> {
    return clusternodeRegPid(cluster);
  }

  /** Connect this cluster node to a remote peer node, install bidirectional remote monitors, and sync names. */
  /** @caps (!net !actors !dyn) */
  export function clusterConnect(cluster: ClusterNode, peerNodeId: bigint, host: string, peerPort: bigint, peerRegPid: Pid<ClusterRegMsg>): boolean {
    nodeConnect(peerNodeId, host, peerPort);
    send(clusternodeRegPid(cluster), RegCmdAddPeer(self(), peerNodeId, host, peerRegPid));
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
  /** @caps (!actors !dyn) */
  export function clusterRegister<M>(cluster: ClusterNode, name: string, targetPid: Pid<M>): boolean {
    send(clusternodeRegPid(cluster), RegCmdRegister(self(), name, regErasePid(targetPid)));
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
  /** @caps (!actors !dyn) */
  export function clusterWhereis<M>(cluster: ClusterNode, name: string): Pid<M> | null {
    send(clusternodeRegPid(cluster), RegCmdWhereis(self(), name));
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
  /** @caps (!actors !dyn) */
  export function clusterUnregister(cluster: ClusterNode, name: string): boolean {
    send(clusternodeRegPid(cluster), RegCmdUnregister(self(), name));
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
  /** @caps (!actors !dyn) */
  export function clusterNodes(cluster: ClusterNode): readonly bigint[] {
    send(clusternodeRegPid(cluster), RegCmdNodes(self()));
    const __xar_msg = recvTimeout(5000n); // recv-match
    if (__xar_msg === null) {
      return [clusternodeNodeId(cluster)];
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
  /** @caps (!actors !dyn) */
  export function clusterStop(cluster: ClusterNode): boolean {
    send(clusternodeRegPid(cluster), RegCmdStop(self()));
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
  function tlsEncodeU32Be(n: bigint): string {
    return (bytesByte(((n >> 24n) & 255n)) + bytesByte(((n >> 16n) & 255n)) + bytesByte(((n >> 8n) & 255n)) + bytesByte((n & 255n)));
  }

  /** Decode a 4-byte big-endian unsigned integer from the front of s. */
  // local
  function tlsDecodeU32Be(s: string): bigint {
    return (al_wrap((al_at(s, 0n) << 24n)) | (al_wrap((al_at(s, 1n) << 16n)) | (al_wrap((al_at(s, 2n) << 8n)) | al_at(s, 3n))));
  }

  /**
   * Gather decrypted records in reverse order, then join once. Keep only the final record's suffix
   * as the next frame's buffer. Bound consecutive empty records, which do not advance the frame.
   */
  // local
  /** @caps !io */
  function tlsReadChunks(conn: tls.Tlsconnection, want: bigint, timeoutMs: bigint, parts: readonly string[], emptyLeft: bigint): TlsReadChunk | null {
    const rd = tls.acrTlsRead(conn, timeoutMs);
    if ((rd === null)) {
      return null;
    } else if (al_eq(tail(rd), sym("eof"))) {
      return null;
    } else {
      const chunk: string = tail(rd);
      const n = al_len(chunk);
      const next = head(rd);
      if ((n === 0n)) {
        if ((emptyLeft === 0n)) {
          return null;
        } else {
          return tlsReadChunks(next, want, timeoutMs, parts, al_wrap((emptyLeft - 1n)));
        }
      } else if ((n < want)) {
        return tlsReadChunks(next, al_wrap((want - n)), timeoutMs, cons(chunk, parts), 16n);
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
  /** @caps !io */
  function tlsReadExact(conn: tls.Tlsconnection, want: bigint, timeoutMs: bigint, acc: string): TlsReadChunk | null {
    const n = al_len(acc);
    if ((want === n)) {
      return cons(conn, cons(acc, ""));
    } else if ((want === 0n)) {
      return cons(conn, cons("", acc));
    } else if ((want < n)) {
      return cons(conn, cons(al_sub(acc, 0n, want), al_sub(acc, want, n)));
    } else {
      return tlsReadChunks(conn, al_wrap((want - n)), timeoutMs, ((n === 0n) ? null : [acc]), 16n);
    }
  }

  /**
   * Read one length-prefixed frame ([u32-be len][payload], max 4 MiB) over TLS 1.3.
   * Caller retains ownership of conn on nil and must close it.
   */
  // local
  /** @caps !io */
  function tlsReadFrame(conn: tls.Tlsconnection, timeoutMs: bigint, buf: string): TlsReadChunk | null {
    const hdr = tlsReadExact(conn, 4n, timeoutMs, buf);
    if ((hdr === null)) {
      return null;
    } else {
      const conn1 = head(hdr);
      const hlenStr = head(tail(hdr));
      const rest1 = tail(tail(hdr));
      const plen = tlsDecodeU32Be(hlenStr);
      if (((plen < 0n) || (plen > 4194304n))) {
        return null;
      } else {
        return tlsReadExact(conn1, plen, timeoutMs, rest1);
      }
    }
  }

  /**
   * Write one length-prefixed frame ([u32-be len][payload], max 4 MiB) over TLS 1.3.
   * Returning nil is always terminal and closes the underlying socket (including >4 MiB errors).
   */
  // local
  /** @caps !io */
  function tlsWriteFrame(conn: tls.Tlsconnection, payload: string): tls.Tlsconnection | null {
    const plen = al_len(payload);
    if ((plen > 4194304n)) {
      tls.acrTlsClose(conn);
      return null;
    } else {
      return tls.acrTlsWrite(conn, (tlsEncodeU32Be(plen) + payload));
    }
  }

  /**
   * Serve persistent length-prefixed encrypted RPC frames on one accepted TLS 1.3 connection.
   * Closes the accepted socket on EOF, read/frame errors, handler exceptions, and >4 MiB replies.
   */
  // local
  /** @caps (!io !try !dyn) */
  function tlsConnLoop(conn: tls.Tlsconnection, handler: ((a0: string) => string), buf: string): boolean {
    const fr = tlsReadFrame(conn, 30000n, buf);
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
        const resp: string = al_at(hr, 1n);
        const conn2 = tlsWriteFrame(conn1, resp);
        if ((conn2 === null)) {
          return null;
        } else {
          return tlsConnLoop(conn2, handler, rest);
        }
      }
    }
  }

  /**
   * Accept TLS 1.3 peer connections in a green actor loop and spawn a handler actor per tunnel.
   * Continues accepting after client handshake failures (e.g. bad pin) and exits cleanly on 'stop or closed lfd.
   */
  // local
  /** @caps (!io !fs-ro !actors !try !dyn) */
  function tlsAcceptLoop(lfd: bigint, certDer: string, privSeed: string, handler: ((a0: string) => string), fastErrs: bigint): boolean {
    const stopMsg = recvTimeout(0n);
    if ((pairp(stopMsg) && al_eq(tail(stopMsg), sym("stop")))) {
      return true;
    } else {
      const t0 = sysTimeNs();
      const conn = tls.acrTlsAccept(lfd, certDer, privSeed, 60000n);
      if ((!(conn === null))) {
        spawn(
          (() => {
            return tlsConnLoop(conn, handler, "");
          }),
          null
        );
        return tlsAcceptLoop(lfd, certDer, privSeed, handler, 0n);
      } else {
        const stop2 = recvTimeout(0n);
        const elapsed = al_wrap((sysTimeNs() - t0));
        if ((pairp(stop2) && al_eq(tail(stop2), sym("stop")))) {
          return true;
        } else if (((elapsed < 5000000n) && (fastErrs >= 8n))) {
          return null;
        } else {
          return tlsAcceptLoop(lfd, certDer, privSeed, handler, ((elapsed < 5000000n) ? al_wrap((fastErrs + 1n)) : 0n));
        }
      }
    }
  }

  /**
   * Start a TLS 1.3 encrypted inter-node RPC listener (port=0 picks an ephemeral port).
   * handler maps each decrypted request payload string to its response payload string.
   */
  /** @caps (!io !fs-ro !actors !try !dyn) */
  export function clusterTlsListen(port: bigint, certDer: string, privSeed: string, handler: ((a0: string) => string)): ClusterTlsListener {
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
          return tlsAcceptLoop(lfd, certDer, privSeed, handler, 0n);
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
          return makeClustertlslistener(lfd, p, certDer, pub, spid);
        }
        return null;
      }
    }
  }

  /** Return the bound TCP port of a running ClusterTlsListener. */
  export function clusterTlsPort(listener: ClusterTlsListener): bigint {
    return clustertlslistenerPort(listener);
  }

  /** Stop a running ClusterTlsListener by signaling its accept actor and closing its listening socket. */
  /** @caps (!io !actors) */
  export function clusterTlsStop(listener: ClusterTlsListener): boolean {
    send(clustertlslistenerSrvPid(listener), sym("stop"));
    return net.acrTcpClose(clustertlslistenerLfd(listener));
  }

  /**
   * Open a TLS 1.3 encrypted inter-node tunnel pinned to the peer's 32-byte Ed25519 public key.
   * Rejects any non-32-byte pin or mismatched server certificate key.
   */
  /** @caps (!io !fs-ro) */
  export function clusterTlsConnectPinned(host: string, port: bigint, expectedPub: string, timeoutMs: bigint): tls.Tlsconnection | null {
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
  /** @caps !io @ensures al_truthy(pair(tls.tlsconnection, str)) */
  export function clusterTlsSend(conn: tls.Tlsconnection, payload: string, timeoutMs: bigint): P {
    const conn1 = tlsWriteFrame(conn, payload);
    if ((conn1 === null)) {
      return null;
    } else {
      const fr = tlsReadFrame(conn1, timeoutMs, "");
      if ((fr === null)) {
        tls.acrTlsClose(conn1);
        return null;
      } else {
        return cons(head(fr), head(tail(fr)));
      }
    }
  }

  /** Send TLS 1.3 close_notify and close the encrypted inter-node tunnel socket. */
  /** @caps !io */
  export function clusterTlsClose(conn: tls.Tlsconnection): boolean {
    return tls.acrTlsClose(conn);
  }

}

