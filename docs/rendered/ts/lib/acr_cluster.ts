// [Alien pure view (ts) | 62 fns, 3 structs | 47 effectful]
// effects: spawn=4
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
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
function al_map_get_or(m: any, k: any, d: any): any { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
}
function al_div(a: any, b: any): any { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

import * as net from "./acr_net";

import * as tls from "./acr_tls";

import * as sup from "./acr_supervisor";

export namespace acr_cluster {
  // export: clusternode, clustertlslistener, registrypid, demonitor, cluster-start, cluster-reg-pid, cluster-connect, cluster-register, cluster-whereis, cluster-unregister, cluster-nodes, cluster-stop, cluster-tls-listen, cluster-tls-port, cluster-tls-stop, cluster-tls-connect-pinned, cluster-tls-send, cluster-tls-close

  /** Opaque handles in registry snapshots are monitored, not sent service messages. */
  export type ServicePid = Pid<string>;

  /** Wire snapshots carry rows of the form (name target-pid). */
  export type NameSnapshot = readonly [string, readonly ServicePid[]][];

  /**
   * Registry lists are a fixed-arity protocol between trusted cookie-sharing nodes.
   * Embedded handles are erased on the wire and recovered at the receiving boundary.
   */
  export type RegistryPid = Pid<readonly (string | bigint | ServicePid | NameSnapshot)[]>;

  /** Handle to a running local ACR cluster registry node. */
  export interface ClusterNode {
    readonly nodeId: bigint;
    readonly port: bigint;
    readonly regPid: RegistryPid;
  }

  /** Handle to a running TLS 1.3 encrypted inter-node RPC listener. */
  export interface ClusterTlsListener {
    readonly lfd: bigint;
    readonly port: bigint;
    readonly certDer: string;
    readonly pubKey: string;
    readonly srvPid: Pid<string>;
  }

  /** Keep a cursor into the last decrypted record so pipelined frames do not copy its suffix. */
  export type TlsCursor = [string, bigint];

  /** Frame read result pairing updated TLS state and payload with the next record cursor. */
  export type TlsReadChunk = [tls.Tlsconnection, [string, TlsCursor]];

  /** Keep bindings, the remote-monitor indexes, and the set of local watchers together. */
  export type RegistryNames = [ReadonlyMap<string, ServicePid>, ReadonlyMap<bigint, string>, ReadonlyMap<string, bigint>, ReadonlyMap<string, boolean>];

  /** Hold the expected registry and its optional acknowledged name snapshot until commit. */
  export type PendingPeer = [bigint, RegistryPid, boolean, NameSnapshot];

  /** Create an attempt that has not yet received an ACK, even if its eventual snapshot is empty. */
  // local
  function pendingPeer(nid: bigint, reg: RegistryPid): PendingPeer {
    return [nid, reg, null, null];
  }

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
  function namesToAlistLoop(ks: readonly string[], names: ReadonlyMap<string, ServicePid>, acc: NameSnapshot): NameSnapshot {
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
  function namesToAlist(names: ReadonlyMap<string, ServicePid>): NameSnapshot {
    return namesToAlistLoop(mapKeys(names), names, null);
  }

  /** Preserve the existing heterogeneous wire lists at the gradual mailbox boundary. */
  // local
  /** @caps (!actors !dyn) */
  function sendWire<M, N>(p: Pid<M>, msg: N): boolean {
    const wire = ((0n === 1n) ? sym("wire") : msg);
    send(p, wire);
    return true;
  }

  /** Keep a failed asynchronous reply or gossip send from taking down the registry. */
  // local
  /** @caps (!actors !try !dyn) */
  function regSend<M, N>(p: Pid<M>, msg: N): boolean {
    const res = xaTry(
      (() => {
        return sendWire(p, msg);
      })
    );
    return al_eq(al_at(res, 0n), sym("ok"));
  }

  /** Broadcast a wire message to every connected peer registry actor in peers. */
  // local
  /** @caps (!actors !try !dyn) */
  function broadcastPeersLoop<M>(ks: readonly bigint[], peers: ReadonlyMap<bigint, RegistryPid>, msg: M): boolean {
    if ((ks === null)) {
      return true;
    } else {
      const nid = head(ks);
      if (peers.has(nid)) {
        regSend(peers.get(nid), msg);
      }
      return broadcastPeersLoop(tail(ks), peers, msg);
    }
  }

  /** Best-effort broadcast to all peer registry actors without failing on a racing disconnect. */
  // local
  /** @caps (!actors !try !dyn) */
  function broadcastPeers<M>(peers: ReadonlyMap<bigint, RegistryPid>, msg: M): boolean {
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

  /** Pre-listen PIDs use node 0 as a local alias, but exit notices use the current node ID. */
  // local
  function localWatchKey(p: ServicePid, nid: bigint): string {
    const key = formatSexp(p);
    if (al_truthy(stringEqAt(key, 0n, "#<pid:0."))) {
      return ("#<pid:" + al_str(nid) + al_sub(key, 7n, al_len(key)));
    } else {
      return key;
    }
  }

  /** Collect bindings for the exited local actor, including its pre-listen aliases. */
  // local
  function findNamesForPid(ks: readonly string[], names: ReadonlyMap<string, ServicePid>, nid: bigint, targetKey: string, acc: readonly string[]): readonly string[] {
    if ((ks === null)) {
      return acc;
    } else {
      const k = head(ks);
      if (al_equal(localWatchKey(names.get(k), nid), targetKey)) {
        return findNamesForPid(tail(ks), names, nid, targetKey, cons(k, acc));
      } else {
        return findNamesForPid(tail(ks), names, nid, targetKey, acc);
      }
    }
  }

  /** Remove a binding and retire both sides of its remote-monitor index together. */
  // local
  /** @caps !actors */
  function regUnbindName(name: string, state: RegistryNames): RegistryNames {
    const names = mapDel(al_at(state, 0n), name);
    const rmonNames = al_at(state, 1n);
    const nameRmons = al_at(state, 2n);
    const ref = al_map_get_or(nameRmons, name, 0n);
    if ((ref === 0n)) {
      return [names, rmonNames, nameRmons, al_at(state, 3n)];
    } else {
      demonitor(ref);
      return [names, mapDel(rmonNames, ref), mapDel(nameRmons, name), al_at(state, 3n)];
    }
  }

  /** Retire all bindings for an exited local actor, including any monitor index entries. */
  // local
  /** @caps (!actors !try !dyn) */
  function evictNamesLoop(ks: readonly string[], state: RegistryNames, peers: ReadonlyMap<bigint, RegistryPid>): RegistryNames {
    if ((ks === null)) {
      return state;
    } else {
      const k = head(ks);
      broadcastPeers(peers, [sym("peer-unreg"), k, (al_at(state, 0n)).get(k)]);
      return evictNamesLoop(tail(ks), regUnbindName(k, state), peers);
    }
  }

  /** Rearm remote monitors across reconnects, but reuse local watchers until their actors exit. */
  // local
  /** @caps (!actors !dyn) */
  function regBindName(name: string, target: ServicePid, nid: bigint, state: RegistryNames): RegistryNames {
    const rmonNames = al_at(state, 1n);
    const nameRmons = al_at(state, 2n);
    const localWatchers = al_at(state, 3n);
    const oldRef = al_map_get_or(nameRmons, name, 0n);
    const _dm = ((oldRef > 0n) ? demonitor(oldRef) : null);
    const rmonNames1 = ((oldRef > 0n) ? mapDel(rmonNames, oldRef) : rmonNames);
    const nameRmons1 = ((oldRef > 0n) ? mapDel(nameRmons, name) : nameRmons);
    const names1 = mapPut(al_at(state, 0n), name, target);
    const key = localWatchKey(target, nid);
    if (localWatchers.has(key)) {
      return [names1, rmonNames1, nameRmons1, localWatchers];
    } else {
      const mref = monitor(target);
      if (numberp(mref)) {
        const r: bigint = al_wrap((mref + 0n));
        return [names1, mapPut(rmonNames1, r, name), mapPut(nameRmons1, name, r), localWatchers];
      } else {
        return [names1, rmonNames1, nameRmons1, mapPut(localWatchers, key, true)];
      }
    }
  }

  /** Merge the peer's snapshot through the same monitor bookkeeping as a local bind. */
  // local
  /** @caps (!actors !dyn) */
  function regMergeAlist(entries: NameSnapshot, nid: bigint, state: RegistryNames): RegistryNames {
    if ((!pairp(entries))) {
      return state;
    } else {
      const ent = head(entries);
      if ((pairp(ent) &&
        stringp(head(ent)) &&
        pairp(tail(ent)) &&
        al_truthy(pidp(head(tail(ent)))) &&
        (tail(tail(ent)) === null))) {
        return regMergeAlist(tail(entries), nid, regBindName(head(ent), head(tail(ent)), nid, state));
      } else {
        return regMergeAlist(tail(entries), nid, state);
      }
    }
  }

  /**
   * Add or replace a peer registry actor entry, installing a remote monitor on peer-reg-pid.
   * Returns (vec peers2 peer-rmons2 node-rmons2).
   */
  // local
  /** @caps (!actors !dyn) */
  function regTrackPeer(peerNid: bigint, peerReg: RegistryPid, peers: ReadonlyMap<bigint, RegistryPid>, peerRmons: ReadonlyMap<bigint, bigint>, nodeRmons: ReadonlyMap<bigint, bigint>): [ReadonlyMap<bigint, RegistryPid>, ReadonlyMap<bigint, bigint>, ReadonlyMap<bigint, bigint>] {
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

  /** Bound dynamic wire integers before passing them to fixnum operations. */
  // local
  /** @caps !dyn */
  function wireIdOk<A>(field: A, minVal: bigint, maxVal: bigint): boolean {
    const n = ((0n === 1n) ? sym("wire") : field);
    return (numberp(n) && (al_bool((n >= minVal)) && al_bool((n <= maxVal))));
  }

  /** Alien exposes no PID node accessor; the canonical #<pid:N.A> prefix gives the exact node. */
  // local
  function pidOnNode<M>(p: Pid<M>, nid: bigint): boolean {
    return stringEqAt(formatSexp(p), 0n, ("#<pid:" + al_str(nid) + "."));
  }

  /** Main registry actor event loop handling local commands, peer gossip, and :DOWN eviction. */
  // local
  /** @caps (!net !actors !try !dyn) */
  function regLoop(myNid: bigint, myPort: bigint, state: RegistryNames, peers: ReadonlyMap<bigint, RegistryPid>, peerRmons: ReadonlyMap<bigint, bigint>, nodeRmons: ReadonlyMap<bigint, bigint>, pending: ReadonlyMap<string, PendingPeer>): string {
    const names = al_at(state, 0n);
    const __xar_m = recv();
    if ((isPair(__xar_m) && (head(__xar_m) === sym("cmd-register")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (isPair(tail(tail(tail(__xar_m)))) && true && (tail(tail(tail(tail(__xar_m)))) === null)))))) {
      const replyTo = head(tail(__xar_m));
      const nm = head(tail(tail(__xar_m)));
      const tp = head(tail(tail(tail(__xar_m))));
      if ((al_truthy(pidp(replyTo)) && stringp(nm) && al_truthy(pidp(tp)))) {
        const upd = regBindName(nm, tp, myNid, state);
        broadcastPeers(peers, [sym("peer-reg"), nm, tp]);
        regSend(replyTo, [sym("reg-ok"), nm, true]);
        return regLoop(myNid, myPort, upd, peers, peerRmons, nodeRmons, pending);
      }
    }
    if ((isPair(__xar_m) && (head(__xar_m) === sym("cmd-whereis")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
      const replyTo = head(tail(__xar_m));
      const nm = head(tail(tail(__xar_m)));
      if ((al_truthy(pidp(replyTo)) && stringp(nm))) {
        const res = al_map_get_or(names, nm, null);
        regSend(replyTo, [sym("whereis-reply"), nm, res]);
        return regLoop(myNid, myPort, state, peers, peerRmons, nodeRmons, pending);
      }
    }
    if ((isPair(__xar_m) && (head(__xar_m) === sym("cmd-unregister")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
      const replyTo = head(tail(__xar_m));
      const nm = head(tail(tail(__xar_m)));
      if ((al_truthy(pidp(replyTo)) && stringp(nm))) {
        const oldPid = al_map_get_or(names, nm, null);
        const upd = regUnbindName(nm, state);
        if (al_truthy(pidp(oldPid))) {
          broadcastPeers(peers, [sym("peer-unreg"), nm, oldPid]);
        }
        regSend(replyTo, [sym("unreg-ok"), nm, pidp(oldPid)]);
        return regLoop(myNid, myPort, upd, peers, peerRmons, nodeRmons, pending);
      }
    }
    if ((isPair(__xar_m) && (head(__xar_m) === sym("cmd-nodes")) && (isPair(tail(__xar_m)) && true && (tail(tail(__xar_m)) === null)))) {
      const replyTo = head(tail(__xar_m));
      if (al_truthy(pidp(replyTo))) {
        regSend(replyTo, [sym("nodes-reply"), cons(myNid, mapKeys(peers))]);
        return regLoop(myNid, myPort, state, peers, peerRmons, nodeRmons, pending);
      }
    }
    if ((isPair(__xar_m) && (head(__xar_m) === sym("cmd-add-peer")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (isPair(tail(tail(tail(__xar_m)))) && true && (isPair(tail(tail(tail(tail(__xar_m))))) && true && (tail(tail(tail(tail(tail(__xar_m))))) === null))))))) {
      const waiter = head(tail(__xar_m));
      const peerNid = head(tail(tail(__xar_m)));
      const peerHost = head(tail(tail(tail(__xar_m))));
      const peerReg = head(tail(tail(tail(tail(__xar_m)))));
      if ((al_truthy(pidp(waiter)) && al_truthy(pidOnNode(waiter, myNid)))) {
        if ((al_truthy(wireIdOk(peerNid, 1n, 4294967294n)) &&
          (!(al_equal(peerNid, myNid))) &&
          stringp(peerHost) &&
          al_truthy(pidp(peerReg)) &&
          (!(al_equal(peerReg, self()))) &&
          al_truthy(pidOnNode(peerReg, peerNid)) &&
          al_truthy(regSend(peerReg, [sym("peer-hello"), myNid, peerHost, myPort, self(), namesToAlist(names), waiter])))) {
          return regLoop(myNid, myPort, state, peers, peerRmons, nodeRmons, mapPut(pending, formatSexp(waiter), pendingPeer(peerNid, peerReg)));
        } else {
          regSend(waiter, [sym("peer-connected"), null]);
          return regLoop(myNid, myPort, state, peers, peerRmons, nodeRmons, pending);
        }
      }
    }
    if ((isPair(__xar_m) && (head(__xar_m) === sym("cmd-cancel-peer")) && (isPair(tail(__xar_m)) && true && (tail(tail(__xar_m)) === null)))) {
      const waiter = head(tail(__xar_m));
      if ((al_truthy(pidp(waiter)) && al_truthy(pidOnNode(waiter, myNid)))) {
        return regLoop(myNid, myPort, state, peers, peerRmons, nodeRmons, mapDel(pending, formatSexp(waiter)));
      }
    }
    if ((isPair(__xar_m) && (head(__xar_m) === sym("cmd-confirm-peer")) && (isPair(tail(__xar_m)) && true && (tail(tail(__xar_m)) === null)))) {
      const waiter = head(tail(__xar_m));
      if ((al_truthy(pidp(waiter)) && al_truthy(pidOnNode(waiter, myNid)))) {
        const key = formatSexp(waiter);
        const attempt = al_map_get_or(pending, key, null);
        if ((vecp(attempt) && al_truthy(al_at(attempt, 2n)))) {
          const pupd = regTrackPeer(al_at(attempt, 0n), al_at(attempt, 1n), peers, peerRmons, nodeRmons);
          const mupd = regMergeAlist(al_at(attempt, 3n), myNid, state);
          return regLoop(myNid, myPort, mupd, al_at(pupd, 0n), al_at(pupd, 1n), al_at(pupd, 2n), mapDel(pending, key));
        } else {
          return regLoop(myNid, myPort, state, peers, peerRmons, nodeRmons, pending);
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
      if ((al_truthy(wireIdOk(fromNid, 1n, 4294967294n)) &&
        (!(al_equal(fromNid, myNid))) &&
        stringp(fromHost) &&
        al_truthy(wireIdOk(fromPort, 0n, 65535n)) &&
        al_truthy(pidp(fromReg)) &&
        al_truthy(pidOnNode(fromReg, fromNid)) &&
        (pairp(fromAlist) || (fromAlist === null)) &&
        al_truthy(pidp(waiter)) &&
        al_truthy(pidOnNode(waiter, fromNid)))) {
        if (((!peers.has(fromNid)) && (fromPort > 0n))) {
          xaTry(
            (() => {
              return nodeConnect(fromNid, fromHost, fromPort);
            })
          );
        }
        if (al_truthy(regSend(fromReg, [sym("peer-hello-ack"), myNid, self(), namesToAlist(names), waiter]))) {
          const pupd = regTrackPeer(fromNid, fromReg, peers, peerRmons, nodeRmons);
          const mupd = regMergeAlist(fromAlist, myNid, state);
          return regLoop(myNid, myPort, mupd, al_at(pupd, 0n), al_at(pupd, 1n), al_at(pupd, 2n), pending);
        } else {
          return regLoop(myNid, myPort, state, peers, peerRmons, nodeRmons, pending);
        }
      }
    }
    if ((isPair(__xar_m) && (head(__xar_m) === sym("peer-hello-ack")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (isPair(tail(tail(tail(__xar_m)))) && true && (isPair(tail(tail(tail(tail(__xar_m))))) && true && (tail(tail(tail(tail(tail(__xar_m))))) === null))))))) {
      const fromNid = head(tail(__xar_m));
      const fromReg = head(tail(tail(__xar_m)));
      const fromAlist = head(tail(tail(tail(__xar_m))));
      const waiter = head(tail(tail(tail(tail(__xar_m)))));
      if ((al_truthy(wireIdOk(fromNid, 1n, 4294967294n)) &&
        al_truthy(pidp(fromReg)) &&
        (pairp(fromAlist) || (fromAlist === null)) &&
        al_truthy(pidp(waiter)))) {
        const key = formatSexp(waiter);
        const attempt = al_map_get_or(pending, key, null);
        if ((vecp(attempt) &&
          (!(al_truthy(al_at(attempt, 2n)))) &&
          al_equal(fromNid, al_at(attempt, 0n)) &&
          al_equal(fromReg, al_at(attempt, 1n)) &&
          al_truthy(regSend(waiter, [sym("peer-connected"), true])))) {
          return regLoop(myNid, myPort, state, peers, peerRmons, nodeRmons, mapPut(pending, key, [fromNid, fromReg, true, fromAlist]));
        } else {
          return regLoop(myNid, myPort, state, peers, peerRmons, nodeRmons, pending);
        }
      }
    }
    if ((isPair(__xar_m) && (head(__xar_m) === sym("peer-reg")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
      const nm = head(tail(__xar_m));
      const tp = head(tail(tail(__xar_m)));
      if ((stringp(nm) && al_truthy(pidp(tp)))) {
        return regLoop(myNid, myPort, regBindName(nm, tp, myNid, state), peers, peerRmons, nodeRmons, pending);
      }
    }
    if ((isPair(__xar_m) && (head(__xar_m) === sym("peer-unreg")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
      const nm = head(tail(__xar_m));
      const tp = head(tail(tail(__xar_m)));
      if ((stringp(nm) && al_truthy(pidp(tp)))) {
        return regLoop(myNid, myPort, (al_equal(al_map_get_or(names, nm, null), tp) ? regUnbindName(nm, state) : state), peers, peerRmons, nodeRmons, pending);
      }
    }
    if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
      const deadPid = head(tail(__xar_m));
      const _reason = head(tail(tail(__xar_m)));
      if (al_truthy(pidp(deadPid))) {
        const key = localWatchKey(deadPid, myNid);
        const victims = findNamesForPid(mapKeys(names), names, myNid, key, null);
        const retired = [names, al_at(state, 1n), al_at(state, 2n), mapDel(al_at(state, 3n), key)];
        const upd = evictNamesLoop(victims, retired, peers);
        return regLoop(myNid, myPort, upd, peers, peerRmons, nodeRmons, pending);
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
        return regLoop(myNid, myPort, [names1, rmonNames1, nameRmons1, al_at(state, 3n)], peers1, peerRmons1, nodeRmons1, pending);
      }
    }
    if ((isPair(__xar_m) && (head(__xar_m) === sym("cmd-stop")) && (isPair(tail(__xar_m)) && true && (tail(tail(__xar_m)) === null)))) {
      const replyTo = head(tail(__xar_m));
      if (al_truthy(pidp(replyTo))) {
        demonitorStrRefs(mapKeys(al_at(state, 2n)), al_at(state, 2n));
        demonitorI64Refs(mapKeys(nodeRmons), nodeRmons);
        regSend(replyTo, [sym("stopped"), true]);
        return sym("stopped");
      }
    }
    return regLoop(myNid, myPort, state, peers, peerRmons, nodeRmons, pending);
  }

  /** Start a local ACR distributed node listener on (node-id, port) and spawn its registry actor. */
  /** @caps (!net !actors !try !dyn) */
  export function clusterStart(nodeId: bigint, port: bigint): ClusterNode {
    nodeListen(nodeId, port);
    const names: ReadonlyMap<string, ServicePid> = new Map();
    const rmonNames: ReadonlyMap<bigint, string> = new Map();
    const nameRmons: ReadonlyMap<string, bigint> = new Map();
    const localWatchers: ReadonlyMap<string, boolean> = new Map();
    const parent = self();
    const rpid = spawn(
      (() => {
        send(parent, [sym("reg-ready"), self()]);
        return regLoop(nodeId, port, [names, rmonNames, nameRmons, localWatchers], new Map(), new Map(), new Map(), new Map());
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
  export function clusterRegPid(cluster: ClusterNode): RegistryPid {
    return clusternodeRegPid(cluster);
  }

  /** A private wire waiter bounds ACK delivery and isolates responses from later attempts. */
  // local
  /** @caps (!actors !dyn) */
  function awaitPeer<M>(caller: Pid<M>): boolean {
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
    return sendWire(caller, [sym("connect-result"), self(), ok]);
  }

  /** Connect a remote registry, publishing it only after its matching handshake ack. */
  /** @caps (!net !actors !dyn) */
  export function clusterConnect(cluster: ClusterNode, peerNodeId: bigint, host: string, peerPort: bigint, peerRegPid: RegistryPid): boolean {
    const reg = clusternodeRegPid(cluster);
    if (((peerNodeId < 1n) ||
      (peerNodeId > 4294967294n) ||
      (peerNodeId === clusternodeNodeId(cluster)) ||
      al_equal(peerRegPid, reg) ||
      (!(al_truthy(pidOnNode(peerRegPid, peerNodeId)))))) {
      return null;
    } else {
      const _dial = nodeConnect(peerNodeId, host, peerPort);
      const caller = self();
      const waiter = spawn(
        (() => {
          return awaitPeer(caller);
        }),
        null
      );
      const _request = sendWire(reg, [sym("cmd-add-peer"), waiter, peerNodeId, host, peerRegPid]);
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
      sendWire(reg, [(al_truthy(ok) ? sym("cmd-confirm-peer") : sym("cmd-cancel-peer")), waiter]);
      return ok;
    }
  }

  /** Register target-pid under global cluster name, replicating to peers and monitoring target-pid for exit. */
  /** @caps (!actors !dyn) */
  export function clusterRegister<M>(cluster: ClusterNode, name: string, targetPid: Pid<M>): boolean {
    sendWire(clusternodeRegPid(cluster), [sym("cmd-register"), self(), name, targetPid]);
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
  /** @caps (!actors !dyn) */
  export function clusterWhereis<M>(cluster: ClusterNode, name: string): Pid<M> | null {
    sendWire(clusternodeRegPid(cluster), [sym("cmd-whereis"), self(), name]);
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
  /** @caps (!actors !dyn) */
  export function clusterUnregister(cluster: ClusterNode, name: string): boolean {
    sendWire(clusternodeRegPid(cluster), [sym("cmd-unregister"), self(), name]);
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
  /** @caps (!actors !dyn) */
  export function clusterNodes(cluster: ClusterNode): readonly bigint[] {
    sendWire(clusternodeRegPid(cluster), [sym("cmd-nodes"), self()]);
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
    sendWire(clusternodeRegPid(cluster), [sym("cmd-stop"), self()]);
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
  function tlsSwapU32(n: bigint): bigint {
    return (al_wrap(((n & 255n) << 24n)) | (al_wrap(((n & 65280n) << 8n)) | (((n >> 8n) & 65280n) | (n >> 24n))));
  }

  /** Share one monotonic budget across the header and all payload fragments. */
  // local
  /** @caps !io */
  function tlsFrameDeadline(timeoutMs: bigint): bigint {
    if ((timeoutMs <= 0n)) {
      return timeoutMs;
    } else {
      return al_wrap((sysTimeNs() + al_wrap((((timeoutMs > 86400000n) ? 86400000n : timeoutMs) * 1000000n))));
    }
  }

  /** Round positive remaining time up for TLS reads, preserving poll and unlimited modes. */
  // local
  /** @caps !io */
  function tlsFrameMsLeft(deadline: bigint): bigint {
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
  /** @caps !io @ensures al_truthy(pair(tls.tlsconnection, r)) */
  function tlsReadBefore<R>(conn: tls.Tlsconnection, deadline: bigint): P {
    const ms = tlsFrameMsLeft(deadline);
    if (((deadline > 0n) && (ms === 0n))) {
      return null;
    } else {
      return tls.acrTlsRead(conn, ms);
    }
  }

  /** Keep the last decrypted record only if it contains unread bytes. */
  // local
  function tlsCursor(buf: string, off: bigint, n: bigint): TlsCursor {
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
  /** @caps !io */
  function tlsReadChunks(conn: tls.Tlsconnection, want: bigint, deadline: bigint, parts: readonly string[], emptyLeft: bigint): TlsReadChunk | null {
    const rd = tlsReadBefore(conn, deadline);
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
          return tlsReadChunks(next, want, deadline, parts, al_wrap((emptyLeft - 1n)));
        }
      } else if ((n < want)) {
        return tlsReadChunks(next, al_wrap((want - n)), deadline, cons(chunk, parts), 16n);
      } else {
        const piece = ((want === n) ? chunk : al_sub(chunk, 0n, want));
        const payload = ((parts === null) ? piece : bytesConcat(reverse(cons(piece, parts))));
        return cons(next, cons(payload, tlsCursor(chunk, want, n)));
      }
    }
  }

  /** Validate the decoded length before accumulating any payload. Consume buffered data in place. */
  // local
  /** @caps !io */
  function tlsFramePayload(conn: tls.Tlsconnection, deadline: bigint, want: bigint, buf: string, off: bigint): TlsReadChunk | null {
    const n = al_len(buf);
    const end = al_wrap((off + want));
    if ((want > 4194304n)) {
      return null;
    } else if ((end <= n)) {
      return cons(conn, cons(((want === 0n) ? "" : al_sub(buf, off, end)), tlsCursor(buf, end, n)));
    } else {
      return tlsReadChunks(conn, al_wrap((end - n)), deadline, ((off === n) ? null : [al_sub(buf, off, n)]), 16n);
    }
  }

  /** Read the length at the cursor, assembling a separate header only if split across records. */
  // local
  /** @caps !io */
  function tlsFrameInBuffer(conn: tls.Tlsconnection, deadline: bigint, buf: string, off: bigint, emptyLeft: bigint): TlsReadChunk | null {
    const n = al_len(buf);
    const have = al_wrap((n - off));
    if ((have >= 4n)) {
      return tlsFramePayload(conn, deadline, tlsSwapU32(bytesU32At(buf, off)), buf, al_wrap((off + 4n)));
    } else if ((have > 0n)) {
      const header = tlsReadChunks(conn, al_wrap((4n - have)), deadline, [al_sub(buf, off, n)], 16n);
      if ((header === null)) {
        return null;
      } else {
        const data = tail(header);
        const cursor = tail(data);
        return tlsFramePayload(head(header), deadline, tlsSwapU32(bytesU32At(head(data), 0n)), head(cursor), tail(cursor));
      }
    } else if ((emptyLeft === 0n)) {
      return null;
    } else {
      const rd = tlsReadBefore(conn, deadline);
      if (((rd === null) || al_eq(tail(rd), sym("eof")))) {
        return null;
      } else {
        return tlsFrameInBuffer(head(rd), deadline, tail(rd), 0n, al_wrap((emptyLeft - 1n)));
      }
    }
  }

  /** Bound the entire frame read; nil is terminal and the caller must release the socket. */
  // local
  /** @caps !io */
  function tlsReadFrame(conn: tls.Tlsconnection, timeoutMs: bigint, cursor: TlsCursor): TlsReadChunk | null {
    return tlsFrameInBuffer(conn, tlsFrameDeadline(timeoutMs), head(cursor), tail(cursor), 16n);
  }

  /**
   * Write one length-prefixed frame ([u32-be len][payload], max 4 MiB) over TLS 1.3.
   * Packs header and payload into minimum TLS records so each frame avoids extra record crypto/syscalls.
   * Returning nil is always terminal and closes the underlying socket (including >4 MiB errors).
   */
  // local
  /** @caps !io */
  function tlsWriteFrame(conn: tls.Tlsconnection, payload: string): tls.Tlsconnection | null {
    const plen = al_len(payload);
    if (((plen < 0n) || (plen > 4194304n))) {
      tls.acrTlsClose(conn);
      return null;
    } else {
      return tls.acrTlsWrite(conn, (bytesU32(tlsSwapU32(plen)) + payload));
    }
  }

  /**
   * Serve persistent length-prefixed encrypted RPC frames on one accepted TLS 1.3 connection.
   * Closes the accepted socket on EOF, read/frame errors, handler exceptions, and >4 MiB replies.
   */
  // local
  /** @caps (!io !try !dyn) */
  function tlsConnLoop(conn: tls.Tlsconnection, handler: ((a0: string) => string), cursor: TlsCursor): boolean {
    const fr = tlsReadFrame(conn, 30000n, cursor);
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

  /** Bound on one accepted tunnel's TLS 1.3 server handshake, run in its own actor. */
  // local
  function tlsHandshakeMs(): bigint {
    return 10000n;
  }

  /** End-to-end handshake deadline checked on each acceptor sweep, including stalled handshake writes. */
  // local
  function tlsHandshakeDeadlineNs(): bigint {
    return 15000000000n;
  }

  /**
   * Maximum concurrent in-flight TLS handshakes per listener; further accepts are closed at once so a
   * burst of stalled peers cannot exhaust the shared socket table or actor budget.
   */
  // local
  function tlsMaxHandshakes(): bigint {
    return 64n;
  }

  /** Accept poll interval so handshake completions, deadlines, and 'stop are serviced while idle. */
  // local
  function tlsAcceptPollMs(): bigint {
    return 1000n;
  }

  /** One field of an accept-actor list message: a tag, a socket handle, a worker pid, or a 'down reason. */
  export type TlsAccField = string | bigint | Pid<string>;

  /** Accept-actor mailbox protocol: 'stop, a completed handshake's fd, or a runtime (down pid reason) notice. */
  export type TlsAccMsg = string | bigint | readonly TlsAccField[];

  /** Track in-flight handshakes by fd and start time; index all worker connections in both directions. */
  export interface TlsAccState {
    readonly stop: boolean;
    readonly hs: ReadonlyMap<bigint, bigint>;
    readonly conns: ReadonlyMap<bigint, Pid<string>>;
    readonly fds: ReadonlyMap<Pid<string>, bigint>;
    readonly nextSweep: bigint;
  }

  /**
   * Complete one accepted socket's TLS 1.3 handshake off the accept loop, report completion to the
   * accept actor, then serve its frames (a failed handshake or an unreportable completion closes the fd).
   */
  // local
  /** @caps (!io !fs-ro !actors !try !dyn) */
  function tlsHandshakeConn(fd: bigint, certDer: string, privSeed: string, handler: ((a0: string) => string), acceptor: Pid<TlsAccMsg>): boolean {
    xaTry(
      (() => {
        const conn = tls.acrTlsAcceptFd(fd, certDer, privSeed, tlsHandshakeMs());
        if ((conn === null)) {
          return null;
        } else {
          send(acceptor, fd);
          return tlsConnLoop(conn, handler, cons("", 0n));
        }
      })
    );
    return net.acrTcpClose(fd);
  }

  /** Forget a worker after its socket was closed, including any occupied handshake slot. */
  // local
  function tlsAccRemove(st: TlsAccState, fd: bigint): TlsAccState {
    const conns = tlsaccstateConns(st);
    return makeTlsaccstate(
      tlsaccstateStop(st),
      mapDel(tlsaccstateHs(st), fd),
      mapDel(conns, fd),
      mapDel(tlsaccstateFds(st), conns.get(fd)),
      tlsaccstateNextSweep(st)
    );
  }

  /** Apply a stop, handshake completion, or worker exit; close the fd even on an abnormal exit. */
  // local
  /** @caps !io */
  function tlsAccApply(st: TlsAccState, msg: TlsAccMsg): TlsAccState {
    const __xar_m = msg;
    if ((__xar_m === sym("stop"))) {
      return tlsaccstateWithStop(st, true);
    }
    if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
      const p = head(tail(__xar_m));
      const fds = tlsaccstateFds(st);
      if ((al_truthy(pidp(p)) && fds.has(p))) {
        const fd = fds.get(p);
        net.acrTcpClose(fd);
        return tlsAccRemove(st, fd);
      } else {
        return st;
      }
    }
    if (numberp(msg)) {
      return tlsaccstateWithHs(st, mapDel(tlsaccstateHs(st), msg));
    } else {
      return st;
    }
  }

  /** Process messages until the mailbox empties or a stop arrives, including during accept backoff. */
  // local
  /** @caps (!io !actors) */
  function tlsAccDrain(st: TlsAccState, waitMs: bigint): TlsAccState {
    if (al_truthy(tlsaccstateStop(st))) {
      return st;
    } else {
      const m = recvTimeout(waitMs);
      if (pairp(m)) {
        return tlsAccDrain(tlsAccApply(st, tail(m)), 0n);
      } else {
        return st;
      }
    }
  }

  /** Cancel a worker and close its generation-checked socket to wake any pending I/O. */
  // local
  /** @caps (!io !actors) */
  function tlsCloseWorker(p: Pid<string>, fd: bigint): boolean {
    sup.exitActor(p, sym("kill"));
    return net.acrTcpClose(fd);
  }

  /** Drop closed sockets even if a down notice was lost; cancel handshakes past the cutoff. */
  // local
  /** @caps (!io !actors) */
  function tlsReapConns(st: TlsAccState, ks: readonly bigint[], cutoffNs: bigint): TlsAccState {
    if ((ks === null)) {
      return st;
    } else {
      const fd = head(ks);
      const hs = tlsaccstateHs(st);
      const st1 = ((net.acrTcpReadOpt(fd, 0n, 0n) === null) ? tlsAccRemove(st, fd) : ((hs.has(fd) && (hs.get(fd) <= cutoffNs)) ? (() => {
        tlsCloseWorker(tlsaccstateConns(st).get(fd), fd);
        return tlsAccRemove(st, fd);
      })() : st));
      return tlsReapConns(st1, tail(ks), cutoffNs);
    }
  }

  /** Sweep at most once per poll interval, even while accepts are continuously ready. */
  // local
  /** @caps (!io !actors) */
  function tlsReapExpired(st: TlsAccState): TlsAccState {
    const now = sysTimeNs();
    if ((now < tlsaccstateNextSweep(st))) {
      return st;
    } else {
      return tlsReapConns(tlsaccstateWithNextSweep(st, al_wrap((now + al_wrap((tlsAcceptPollMs() * 1000000n))))), mapKeys(tlsaccstateConns(st)), al_wrap((now - tlsHandshakeDeadlineNs())));
    }
  }

  /** Release all accepted sockets before the accept actor exits and notifies its stopper. */
  // local
  /** @caps (!io !actors) */
  function tlsAccShutdown(conns: ReadonlyMap<bigint, Pid<string>>, ks: readonly bigint[]): boolean {
    if ((ks === null)) {
      return true;
    } else {
      const fd = head(ks);
      tlsCloseWorker(conns.get(fd), fd);
      return tlsAccShutdown(conns, tail(ks));
    }
  }

  /**
   * Admit one accepted socket: close it when at the handshake cap or when spawning or monitoring its
   * worker fails, otherwise start a gated, monitored handshake actor and record it.
   */
  // local
  /** @caps (!io !fs-ro !actors !try !dyn) */
  function tlsAdmit(st: TlsAccState, fd: bigint, certDer: string, privSeed: string, handler: ((a0: string) => string)): TlsAccState {
    if ((al_len(tlsaccstateHs(st)) >= tlsMaxHandshakes())) {
      net.acrTcpClose(fd);
      return st;
    } else {
      const me: Pid<TlsAccMsg> = self();
      const sr = xaTry(
        (() => {
          return spawn(
            (() => {
              recv();
              return tlsHandshakeConn(fd, certDer, privSeed, handler, me);
            }),
            null
          );
        })
      );
      if ((!(vecp(sr) && al_eq(al_at(sr, 0n), sym("ok"))))) {
        net.acrTcpClose(fd);
        return st;
      } else {
        const w: Pid<string> = al_at(sr, 1n);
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
          return makeTlsaccstate(
            null,
            mapPut(tlsaccstateHs(st), fd, sysTimeNs()),
            mapPut(tlsaccstateConns(st), fd, w),
            mapPut(tlsaccstateFds(st), w, fd),
            tlsaccstateNextSweep(st)
          );
        }
      }
    }
  }

  /** Stop accepting first, then signal cancellation and close all admitted connections. */
  // local
  /** @caps (!io !actors) */
  function tlsStopAcceptor(lfd: bigint, st: TlsAccState): boolean {
    net.acrTcpClose(lfd);
    const conns = tlsaccstateConns(st);
    return tlsAccShutdown(conns, mapKeys(conns));
  }

  /**
   * Accept TCP peer connections in a green actor loop and admit one handshake + handler actor per tunnel
   * (at most tls-max-handshakes handshaking at once). Continues after handshake failures and exits on
   * 'stop or a closed lfd after killing every connection; transient accept failures (EMFILE) back off
   * after 8 fast errors, and a 'stop arriving during that backoff is never lost.
   */
  // local
  /** @caps (!io !fs-ro !actors !try !dyn) */
  function tlsAcceptLoop(lfd: bigint, certDer: string, privSeed: string, handler: ((a0: string) => string), fastErrs: bigint, st0: TlsAccState): boolean {
    const st = tlsAccDrain(st0, 0n);
    if (al_truthy(tlsaccstateStop(st))) {
      return tlsStopAcceptor(lfd, st);
    } else {
      const live = tlsReapExpired(st);
      const t0 = sysTimeNs();
      const fd = net.acrTcpAcceptOpt(lfd, tlsAcceptPollMs());
      const st2 = tlsAccDrain(live, 0n);
      const elapsed = al_wrap((sysTimeNs() - t0));
      if (al_truthy(tlsaccstateStop(st2))) {
        if ((!(fd === null))) {
          net.acrTcpClose(fd);
        }
        return tlsStopAcceptor(lfd, st2);
      } else if ((net.acrTcpReadOpt(lfd, 0n, 0n) === null)) {
        if ((!(fd === null))) {
          net.acrTcpClose(fd);
        }
        return tlsStopAcceptor(lfd, st2);
      } else if ((!(fd === null))) {
        return tlsAcceptLoop(lfd, certDer, privSeed, handler, 0n, tlsAdmit(st2, fd, certDer, privSeed, handler));
      } else if (((elapsed < 5000000n) && (fastErrs >= 8n))) {
        return tlsAcceptLoop(lfd, certDer, privSeed, handler, 0n, tlsAccDrain(st2, 20n));
      } else {
        return tlsAcceptLoop(lfd, certDer, privSeed, handler, ((elapsed < 5000000n) ? al_wrap((fastErrs + 1n)) : 0n), st2);
      }
    }
  }

  /**
   * Start a TLS 1.3 encrypted inter-node RPC listener (port=0 picks an ephemeral port).
   * Validates certificate, 32-byte Ed25519 private seed, and listener bind synchronously before spawning.
   */
  /** @caps (!io !fs-ro !actors !try !dyn) */
  export function clusterTlsListen(port: bigint, certDer: string, privSeed: string, handler: ((a0: string) => string)): ClusterTlsListener {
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
                return tlsAcceptLoop(lfd, certDer, privSeed, handler, 0n, makeTlsaccstate(null, new Map(), new Map(), new Map(), 0n));
              }),
              null
            );
          })
        );
        if (al_eq(al_at(sr, 0n), sym("ok"))) {
          return makeClustertlslistener(lfd, actualPort, certDer, pub, al_at(sr, 1n));
        } else {
          net.acrTcpClose(lfd);
          throw new Error("cluster-tls-listen: could not spawn acceptor");
        }
      }
    }
  }

  /** Return the bound TCP port of a running ClusterTlsListener. */
  export function clusterTlsPort(listener: ClusterTlsListener): bigint {
    return clustertlslistenerPort(listener);
  }

  /** Stop the acceptor and close its sockets. Return nil if its exit is not confirmed within 5 s. */
  /** @caps (!io !actors !try) */
  export function clusterTlsStop(listener: ClusterTlsListener): boolean {
    const spid = clustertlslistenerSrvPid(listener);
    monitor(spid);
    xaTry(
      (() => {
        return send(spid, sym("stop"));
      })
    );
    net.acrTcpClose(clustertlslistenerLfd(listener));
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
   * Rejects unexpected trailing bytes after the reply frame; nil is terminal and closes the socket cleanly.
   */
  /** @caps !io @ensures al_truthy(pair(tls.tlsconnection, str)) */
  export function clusterTlsSend(conn: tls.Tlsconnection, payload: string, timeoutMs: bigint): P {
    const conn1 = tlsWriteFrame(conn, payload);
    if ((conn1 === null)) {
      return null;
    } else {
      const fr = tlsReadFrame(conn1, timeoutMs, cons("", 0n));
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
  /** @caps !io */
  export function clusterTlsClose(conn: tls.Tlsconnection): boolean {
    return tls.acrTlsClose(conn);
  }

}

