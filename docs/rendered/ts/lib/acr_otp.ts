// [Alien pure view (ts) | 57 fns, 14 structs | 46 effectful]
// effects: spawn=7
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
function al_div(a: any, b: any): any { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

import * as sup from "./acr_supervisor";

export namespace acr_otp {
  // export: genmsg, genreply, gen-start, gen-call, gen-cast, gen-stop, dynsupcmd, dynsupreply, dyn-sup-start, dyn-sup-start-child, dyn-sup-terminate-child, dyn-sup-which-children, dyn-sup-stop, taskpoolcmd, taskpoolreply, tpworkercmd, tpdone, task-pool-start, task-pool-start-opts, task-pool-submit, task-pool-stop, pubsubcmd, pubsubreply, pubsubsubmsg, psevent, psctrl, pubsub-start, pubsub-subscribe, pubsub-unsubscribe, pubsub-publish, pubsub-stop, acr-otp-self-check

  /** Non-inlinable hook stub rewritten by acr-pass to (call.rt (sym rt_acr_demonitor) ref). */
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

  /** Cancel an active remote monitor by reference to avoid stale down messages. */
  // local
  /** @caps !actors */
  function otpDemonitor(ref: bigint): boolean {
    return __acr_rt_demonitor(ref);
  }

  /** Reply messages sent by a gen-server (or a call proxy) back to a synchronous caller. */
  export type GenReply<R> = { tag: "GenCallReply"; ref: bigint; val: R } | { tag: "GenCallFailed"; ref: bigint } | { tag: "GenStopped"; ref: bigint };
  export function GenCallReply<R>(ref: bigint, val: R): GenReply<R> { return { tag: "GenCallReply", ref, val }; }
  export function GenCallFailed<R>(ref: bigint): GenReply<R> { return { tag: "GenCallFailed", ref }; }
  export function GenStopped<R>(ref: bigint): GenReply<R> { return { tag: "GenStopped", ref }; }

  /** Command messages accepted by a gen-server actor. */
  export type GenMsg<Q, R, K> = { tag: "GenCall"; ref: bigint; replyTo: Pid<GenReply<R>>; req: Q } | { tag: "GenCast"; msg: K } | { tag: "GenStop"; ref: bigint; replyTo: Pid<GenReply<R>> };
  export function GenCall<Q, R, K>(ref: bigint, replyTo: Pid<GenReply<R>>, req: Q): GenMsg<Q, R, K> { return { tag: "GenCall", ref, replyTo, req }; }
  export function GenCast<Q, R, K>(msg: K): GenMsg<Q, R, K> { return { tag: "GenCast", msg }; }
  export function GenStop<Q, R, K>(ref: bigint, replyTo: Pid<GenReply<R>>): GenMsg<Q, R, K> { return { tag: "GenStop", ref, replyTo }; }

  /** Main gen-server recv-match TCO loop dispatching calls, casts, and stop requests. */
  // local
  /** @caps (!actors !ec !ek) */
  function genSrvLoop<S, Q, R, K>(state: S, handleCall: ((a0: S, a1: Q) => [S, R]), handleCast: ((a0: S, a1: K) => S)): string {
    const __xar_msg = recv(); // recv-match
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "GenCall")) {
      const ref = __xar_msg.ref;
      const from = __xar_msg.replyTo;
      const req = __xar_msg.req;
      const result = handleCall(state, req);
      const newState = head(result);
      const reply = tail(result);
      send(from, GenCallReply(ref, reply));
      return genSrvLoop(newState, handleCall, handleCast);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "GenCast")) {
      const msg = __xar_msg.msg;
      const newState = handleCast(state, msg);
      return genSrvLoop(newState, handleCall, handleCast);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "GenStop")) {
      const ref = __xar_msg.ref;
      const from = __xar_msg.replyTo;
      send(from, GenStopped(ref));
      return sym("stopped");
    }
    return genSrvLoop(state, handleCall, handleCast);
  }

  /** Spawn a typed gen-server actor with initial state and synchronous call / async cast handlers. */
  /** @caps (!actors !ec !ek) */
  export function genStart<S, Q, R, K>(initState: S, handleCall: ((a0: S, a1: Q) => [S, R]), handleCast: ((a0: S, a1: K) => S)): Pid<GenMsg<Q, R, K>> {
    return spawn(
      (() => {
        return genSrvLoop(initState, handleCall, handleCast);
      }),
      null
    );
  }

  /** Discard gen-server replies left over from earlier timed-out calls (calls are synchronous). */
  // local
  /** @caps !actors */
  function genFlushStale<R>(): boolean {
    const __xar_msg = recvTimeout(0n); // recv-match
    if (__xar_msg === null) {
      return true;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "GenCallReply")) {
        return genFlushStale();
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "GenCallFailed")) {
        return genFlushStale();
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "GenStopped")) {
        return genFlushStale();
      }
      return null;
    }
  }

  /** Wait in a call proxy for the reply, the server's exit (link or remote monitor), or the timeout. */
  // local
  /** @caps (!io !actors) */
  function genProxyWait<Q, R, K>(srv: Pid<GenMsg<Q, R, K>>, ref: bigint, mref: bigint, timeoutMs: bigint): [boolean, R] | null {
    if ((timeoutMs < 0n)) {
      const __xar_msg = recv(); // recv-match
      if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "GenCallReply")) {
        const r2 = __xar_msg.ref;
        const reply = __xar_msg.val;
        if ((r2 === ref)) {
          return cons(true, reply);
        }
      }
      if ((isPair(__xar_msg) && (head(__xar_msg) === sym("exit")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
        const p = head(tail(__xar_msg));
        if (al_equal(p, srv)) {
          return null;
        }
      }
      if ((isPair(__xar_msg) && (head(__xar_msg) === sym(":down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (isPair(tail(tail(tail(__xar_msg)))) && true && (tail(tail(tail(tail(__xar_msg)))) === null)))))) {
        const mr = head(tail(__xar_msg));
        if (((mref > 0n) && al_equal(mr, mref))) {
          return null;
        }
      }
      return null;
    } else {
      const __xar_msg = recvTimeout(timeoutMs); // recv-match
      if (__xar_msg === null) {
        return null;
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "GenCallReply")) {
          const r2 = __xar_m.ref;
          const reply = __xar_m.val;
          if ((r2 === ref)) {
            return cons(true, reply);
          }
        }
        if ((isPair(__xar_m) && (head(__xar_m) === sym("exit")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
          const p = head(tail(__xar_m));
          if (al_equal(p, srv)) {
            return null;
          }
        }
        if ((isPair(__xar_m) && (head(__xar_m) === sym(":down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (isPair(tail(tail(tail(__xar_m)))) && true && (tail(tail(tail(tail(__xar_m)))) === null)))))) {
          const mr = head(tail(__xar_m));
          if (((mref > 0n) && al_equal(mr, mref))) {
            return null;
          }
        }
        return null;
      }
    }
  }

  /**
   * One-shot call proxy: watches srv through a removable link (or a cancellable remote monitor),
   * forwards exactly one outcome to the caller, and exits so late replies are dropped with it.
   */
  // local
  /** @caps (!io !actors) */
  function genCallProxy<Q, R, K>(srv: Pid<GenMsg<Q, R, K>>, req: Q, ref: bigint, caller: Pid<GenReply<R>>, timeoutMs: bigint): string {
    sup.trapExit(true);
    sup.link(srv);
    const me: Pid<GenReply<R>> = self();
    const mref = (() => {
      const __xar_msg = recvTimeout(0n); // recv-match
      if (__xar_msg === null) {
        return 0n;
      } else {
        const __xar_m = __xar_msg[1];
        if ((isPair(__xar_m) && (head(__xar_m) === sym("exit")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
          const p = head(tail(__xar_m));
          const why = head(tail(tail(__xar_m)));
          if ((al_equal(p, srv) && al_eq(why, sym("noproc")))) {
            const m = monitor(srv);
            if (numberp(m)) {
              return al_wrap((m + 0n));
            } else {
              return -1n;
            }
          }
        }
        return null;
      }
    })();
    if ((mref < 0n)) {
      send(caller, GenCallFailed(ref));
      return sym("noproc");
    } else {
      send(srv, GenCall(ref, me, req));
      const got = genProxyWait(srv, ref, mref, timeoutMs);
      if ((mref > 0n)) {
        otpDemonitor(mref);
      } else {
        sup.unlink(srv);
      }
      if ((got === null)) {
        send(caller, GenCallFailed(ref));
      } else {
        send(caller, GenCallReply(ref, tail(got)));
      }
      return sym("done");
    }
  }

  /**
   * Synchronous call with crash fast-fail and timeout; a one-shot proxy keeps the server's monitor
   * list bounded (no per-call monitor) and absorbs replies that arrive after the timeout.
   */
  /** @caps (!io !actors) */
  export function genCall<Q, R, K>(srv: Pid<GenMsg<Q, R, K>>, req: Q, timeoutMs: bigint): R | null {
    genFlushStale();
    const me: Pid<GenReply<R>> = self();
    const ref = sysTimeNs();
    const _p = spawn(
      (() => {
        return genCallProxy(srv, req, ref, me, timeoutMs);
      }),
      null
    );
    if ((timeoutMs < 0n)) {
      const __xar_msg = recv(); // recv-match
      if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "GenCallReply")) {
        const r2 = __xar_msg.ref;
        const reply = __xar_msg.val;
        if ((r2 === ref)) {
          return reply;
        }
      }
      if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "GenCallFailed")) {
        const r2 = __xar_msg.ref;
        if ((r2 === ref)) {
          return null;
        }
      }
      return null;
    } else {
      const __xar_msg = recvTimeout(al_wrap((timeoutMs + 2000n))); // recv-match
      if (__xar_msg === null) {
        return null;
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "GenCallReply")) {
          const r2 = __xar_m.ref;
          const reply = __xar_m.val;
          if ((r2 === ref)) {
            return reply;
          }
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "GenCallFailed")) {
          const r2 = __xar_m.ref;
          if ((r2 === ref)) {
            return null;
          }
        }
        return null;
      }
    }
  }

  /** Asynchronous fire-and-forget cast to a gen-server. */
  /** @caps !actors */
  export function genCast<Q, R, K>(srv: Pid<GenMsg<Q, R, K>>, msg: K): boolean {
    return send(srv, GenCast(msg));
  }

  /**
   * Cleanly stop a gen-server, returning t on stop or already-down and nil on timeout.
   * The single monitor it installs is released when the server exits.
   */
  /** @caps (!io !actors) */
  export function genStop<Q, R, K>(srv: Pid<GenMsg<Q, R, K>>, timeoutMs: bigint): boolean {
    genFlushStale();
    const me: Pid<GenReply<R>> = self();
    const ref = sysTimeNs();
    const mref = monitor(srv);
    send(srv, GenStop(ref, me));
    const how = (() => {
      const __xar_msg = recvTimeout(timeoutMs); // recv-match
      if (__xar_msg === null) {
        return null;
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "GenStopped")) {
          const r2 = __xar_m.ref;
          if ((r2 === ref)) {
            return sym("stopped");
          }
        }
        if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
          const p = head(tail(__xar_m));
          if ((al_truthy(pidp(p)) && al_equal(p, srv))) {
            return sym("down");
          }
        }
        if ((isPair(__xar_m) && (head(__xar_m) === sym(":down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (isPair(tail(tail(tail(__xar_m)))) && true && (tail(tail(tail(tail(__xar_m)))) === null)))))) {
          const mr = head(tail(__xar_m));
          if ((numberp(mref) && al_equal(mr, mref))) {
            return sym("down");
          }
        }
        return null;
      }
    })();
    if (numberp(mref)) {
      otpDemonitor(al_wrap((mref + 0n)));
    }
    if ((how === null)) {
      return null;
    } else if ((al_eq(how, sym("stopped")) && (!numberp(mref)))) {
      const __xar_msg = recvTimeout(1000n); // recv-match
      if (__xar_msg === null) {
        return true;
      } else {
        const __xar_m = __xar_msg[1];
        if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
          const p = head(tail(__xar_m));
          if ((al_truthy(pidp(p)) && al_equal(p, srv))) {
            return true;
          }
        }
        return null;
      }
    } else {
      return true;
    }
  }

  /** Reply messages sent by a dynamic supervisor back to callers. */
  export type DynSupReply<M> = { tag: "DynSupStarted"; ref: bigint; cpid: Pid<M> | null } | { tag: "DynSupTermed"; ref: bigint; ok: boolean } | { tag: "DynSupChildren"; ref: bigint; items: readonly [string, Pid<M>][] } | { tag: "DynSupStopped"; ref: bigint };
  export function DynSupStarted<M>(ref: bigint, cpid: Pid<M> | null): DynSupReply<M> { return { tag: "DynSupStarted", ref, cpid }; }
  export function DynSupTermed<M>(ref: bigint, ok: boolean): DynSupReply<M> { return { tag: "DynSupTermed", ref, ok }; }
  export function DynSupChildren<M>(ref: bigint, items: readonly [string, Pid<M>][]): DynSupReply<M> { return { tag: "DynSupChildren", ref, items }; }
  export function DynSupStopped<M>(ref: bigint): DynSupReply<M> { return { tag: "DynSupStopped", ref }; }

  /** Command messages accepted by a dynamic supervisor actor. */
  export type DynSupCmd<M> = { tag: "DynSupStartChild"; ref: bigint; replyTo: Pid<DynSupReply<M>>; id: string } | { tag: "DynSupTermChild"; ref: bigint; replyTo: Pid<DynSupReply<M>>; id: string } | { tag: "DynSupWhichChildren"; ref: bigint; replyTo: Pid<DynSupReply<M>> } | { tag: "DynSupStop"; ref: bigint; replyTo: Pid<DynSupReply<M>> };
  export function DynSupStartChild<M>(ref: bigint, replyTo: Pid<DynSupReply<M>>, id: string): DynSupCmd<M> { return { tag: "DynSupStartChild", ref, replyTo, id }; }
  export function DynSupTermChild<M>(ref: bigint, replyTo: Pid<DynSupReply<M>>, id: string): DynSupCmd<M> { return { tag: "DynSupTermChild", ref, replyTo, id }; }
  export function DynSupWhichChildren<M>(ref: bigint, replyTo: Pid<DynSupReply<M>>): DynSupCmd<M> { return { tag: "DynSupWhichChildren", ref, replyTo }; }
  export function DynSupStop<M>(ref: bigint, replyTo: Pid<DynSupReply<M>>): DynSupCmd<M> { return { tag: "DynSupStop", ref, replyTo }; }

  /**
   * Supervisor bookkeeping: live children by id, children whose kill was not yet confirmed, and
   * the restart timestamps inside the sliding intensity window.
   */
  export interface DsupState<M> {
    readonly children: ReadonlyMap<string, Pid<M>>;
    readonly zombies: ReadonlyMap<string, Pid<M>>;
    readonly restartTs: readonly bigint[];
    readonly maxRestarts: bigint;
    readonly maxSeconds: bigint;
  }

  /** Prune restart timestamps older than the sliding window cutoff. */
  // local
  function dsupPruneTs(ts: readonly bigint[], cutoff: bigint, acc: readonly bigint[]): readonly bigint[] {
    if ((ts === null)) {
      return reverse(acc);
    } else if ((head(ts) >= cutoff)) {
      return dsupPruneTs(tail(ts), cutoff, cons(head(ts), acc));
    } else {
      return dsupPruneTs(tail(ts), cutoff, acc);
    }
  }

  /**
   * Spawn a child that links itself to the supervisor before running its body, so a fast
   * normal exit can never race the link into a spurious noproc crash report.
   */
  // local
  /** @caps (!actors !ef) */
  function dsupSpawnChild<M, R>(supSelf: Pid<DynSupCmd<M>>, body: ((a0: string) => R), cid: string): Pid<M> {
    const c: Pid<M> = spawn(
      (() => {
        sup.link(supSelf);
        return body(cid);
      }),
      null
    );
    return c;
  }

  /** Await 'down for every pid in the map until the shared deadline; returns the pids still alive. */
  // local
  /** @caps (!io !actors) */
  function dsupAwaitDowns<M>(waiting: ReadonlyMap<Pid<M>, boolean>, deadlineNs: bigint): ReadonlyMap<Pid<M>, boolean> {
    if ((al_len(waiting) === 0n)) {
      return waiting;
    } else {
      const remMs = al_div((deadlineNs - sysTimeNs()), 1000000n);
      if ((remMs <= 0n)) {
        return waiting;
      } else {
        const __xar_msg = recvTimeout(remMs); // recv-match
        if (__xar_msg === null) {
          return waiting;
        } else {
          const __xar_m = __xar_msg[1];
          if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
            const p = head(tail(__xar_m));
            if ((al_truthy(pidp(p)) && waiting.has(p))) {
              return dsupAwaitDowns(mapDel(waiting, p), deadlineNs);
            }
          }
          return null;
        }
      }
    }
  }

  /** Monitor and kill every child pid without waiting, collecting the pids that owe a 'down. */
  // local
  /** @caps !actors */
  function dsupKillPids<M>(pids: readonly Pid<M>[], acc: ReadonlyMap<Pid<M>, boolean>): ReadonlyMap<Pid<M>, boolean> {
    if ((pids === null)) {
      return acc;
    } else {
      const p = head(pids);
      monitor(p);
      sup.exitActor(p, sym("kill"));
      return dsupKillPids(tail(pids), mapPut(acc, p, true));
    }
  }

  /** Collect the pid values of a children map. */
  // local
  function dsupPidsOf<M>(ks: readonly string[], ch: ReadonlyMap<string, Pid<M>>, acc: readonly Pid<M>[]): readonly Pid<M>[] {
    if ((ks === null)) {
      return acc;
    } else {
      return dsupPidsOf(tail(ks), ch, cons(ch.get(head(ks)), acc));
    }
  }

  /** Kill all children concurrently and wait for them under one shared deadline; t when all died. */
  // local
  /** @caps (!io !actors) */
  function dsupKillAll<M>(ch: ReadonlyMap<string, Pid<M>>, timeoutMs: bigint): boolean {
    const waiting = dsupKillPids(dsupPidsOf(mapKeys(ch), ch, null), new Map());
    const left = dsupAwaitDowns(waiting, (sysTimeNs() + (timeoutMs * 1000000n)));
    return al_bool((al_len(left) === 0n));
  }

  /** Collect (pair id pid) entries from the children map tail-recursively. */
  // local
  function dsupChildrenList<M>(ks: readonly string[], ch: ReadonlyMap<string, Pid<M>>, acc: readonly [string, Pid<M>][]): readonly [string, Pid<M>][] {
    if ((ks === null)) {
      return reverse(acc);
    } else {
      const k = head(ks);
      return dsupChildrenList(tail(ks), ch, cons(cons(k, ch.get(k)), acc));
    }
  }

  /** Find the child id whose pid matches dead-pid, or nil. */
  // local
  function dsupFindIdByPid<M>(ks: readonly string[], ch: ReadonlyMap<string, Pid<M>>, deadPid: Pid<M>): string | null {
    if ((ks === null)) {
      return null;
    } else if (al_equal(ch.get(head(ks)), deadPid)) {
      return head(ks);
    } else {
      return dsupFindIdByPid(tail(ks), ch, deadPid);
    }
  }

  /** Copy a supervisor state with new children and zombie maps. */
  // local
  function dsupWith<M>(st: DsupState<M>, ch: ReadonlyMap<string, Pid<M>>, zs: ReadonlyMap<string, Pid<M>>): DsupState<M> {
    return makeDsupstate(ch, zs, dsupstateRestartTs(st), dsupstateMaxRestarts(st), dsupstateMaxSeconds(st));
  }

  /** Forget a zombie child once its exit or down notice proves it is gone. */
  // local
  function dsupReapZombie<M>(st: DsupState<M>, dead: Pid<M>): DsupState<M> {
    const zs = dsupstateZombies(st);
    const zid = dsupFindIdByPid(mapKeys(zs), zs, dead);
    if ((zid === null)) {
      return st;
    } else {
      return dsupWith(st, dsupstateChildren(st), mapDel(zs, zid));
    }
  }

  /** Dynamic supervisor loop with captured child body closure for child (re)spawning. */
  // local
  /** @caps (!io !actors !ef) */
  function dsupLoop<M, R>(body: ((a0: string) => R), st: DsupState<M>): string {
    const me: Pid<DynSupCmd<M>> = self();
    const children = dsupstateChildren(st);
    const zombies = dsupstateZombies(st);
    const __xar_msg = recv(); // recv-match
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "DynSupStartChild")) {
      const ref = __xar_msg.ref;
      const from = __xar_msg.replyTo;
      const cid = __xar_msg.id;
      if ((children.has(cid) || zombies.has(cid))) {
        send(from, DynSupStarted(ref, null));
        return dsupLoop(body, st);
      } else {
        const cpid = dsupSpawnChild(me, body, cid);
        send(from, DynSupStarted(ref, cpid));
        return dsupLoop(body, dsupWith(st, mapPut(children, cid, cpid), zombies));
      }
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "DynSupTermChild")) {
      const ref = __xar_msg.ref;
      const from = __xar_msg.replyTo;
      const cid = __xar_msg.id;
      if ((!children.has(cid))) {
        send(from, DynSupTermed(ref, null));
        return dsupLoop(body, st);
      } else {
        const cpid = children.get(cid);
        const dead = dsupKillAll(mapPut(new Map(), cid, cpid), 5000n);
        send(from, DynSupTermed(ref, dead));
        return dsupLoop(body, dsupWith(st, mapDel(children, cid), (al_truthy(dead) ? zombies : mapPut(zombies, cid, cpid))));
      }
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "DynSupWhichChildren")) {
      const ref = __xar_msg.ref;
      const from = __xar_msg.replyTo;
      send(from, DynSupChildren(ref, dsupChildrenList(mapKeys(children), children, null)));
      return dsupLoop(body, st);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "DynSupStop")) {
      const ref = __xar_msg.ref;
      const from = __xar_msg.replyTo;
      dsupKillAll(children, 5000n);
      send(from, DynSupStopped(ref));
      return sym("stopped");
    }
    if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
      const deadPid = head(tail(__xar_msg));
      return dsupLoop(body, (al_truthy(pidp(deadPid)) ? dsupReapZombie(st, deadPid) : st));
    }
    if ((isPair(__xar_msg) && (head(__xar_msg) === sym("exit")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
      const deadPid = head(tail(__xar_msg));
      const reason = head(tail(tail(__xar_msg)));
      const cid = (al_truthy(pidp(deadPid)) ? dsupFindIdByPid(mapKeys(children), children, deadPid) : null);
      if ((cid === null)) {
        return dsupLoop(body, (al_truthy(pidp(deadPid)) ? dsupReapZombie(st, deadPid) : st));
      } else if (al_eq(reason, sym("normal"))) {
        return dsupLoop(body, dsupWith(st, mapDel(children, cid), zombies));
      } else {
        const now = sysTimeNs();
        const windowNs = (dsupstateMaxSeconds(st) * 1000000000n);
        const cutoff = (now - windowNs);
        const recent = cons(now, dsupPruneTs(dsupstateRestartTs(st), cutoff, null));
        if ((al_len(recent) > dsupstateMaxRestarts(st))) {
          dsupKillAll(mapDel(children, cid), 5000n);
          return sym("max-restarts");
        } else {
          const newPid = dsupSpawnChild(me, body, cid);
          return dsupLoop(body, makeDsupstate(
            mapPut(children, cid, newPid),
            zombies,
            recent,
            dsupstateMaxRestarts(st),
            dsupstateMaxSeconds(st)
          ));
        }
      }
    }
    return dsupLoop(body, st);
  }

  /**
   * Spawn a dynamic supervisor whose children run child-body (given the child id) under a sliding
   * restart-intensity window; each child is linked to the supervisor before its body starts.
   */
  /** @caps (!io !actors !ef) */
  export function dynSupStart<M, R>(maxRestarts: bigint, maxSeconds: bigint, childBody: ((a0: string) => R)): Pid<DynSupCmd<M>> {
    return spawn(
      (() => {
        sup.trapExit(true);
        return dsupLoop(childBody, makeDsupstate(new Map(), new Map(), null, maxRestarts, maxSeconds));
      }),
      null
    );
  }

  /** Discard dynamic-supervisor replies left over from earlier timed-out calls. */
  // local
  /** @caps !actors */
  function dsupFlushStale<M>(): boolean {
    const __xar_msg = recvTimeout(0n); // recv-match
    if (__xar_msg === null) {
      return true;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "DynSupStarted")) {
        return dsupFlushStale();
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "DynSupTermed")) {
        return dsupFlushStale();
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "DynSupChildren")) {
        return dsupFlushStale();
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "DynSupStopped")) {
        return dsupFlushStale();
      }
      return null;
    }
  }

  /** Request the dynamic supervisor to start a new child by id; nil if the id is taken or still dying. */
  /** @caps (!io !actors) */
  export function dynSupStartChild<M>(supPid: Pid<DynSupCmd<M>>, id: string): Pid<M> | null {
    dsupFlushStale();
    const me: Pid<DynSupReply<M>> = self();
    const ref = sysTimeNs();
    send(supPid, DynSupStartChild(ref, me, id));
    const __xar_msg = recvTimeout(10000n); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "DynSupStarted")) {
        const r2 = __xar_m.ref;
        const cpid = __xar_m.cpid;
        if ((r2 === ref)) {
          return cpid;
        }
      }
      return null;
    }
  }

  /** Terminate a child by id; t only when its death was confirmed, nil if unknown or not yet dead. */
  /** @caps (!io !actors) */
  export function dynSupTerminateChild<M>(supPid: Pid<DynSupCmd<M>>, id: string): boolean {
    dsupFlushStale();
    const me: Pid<DynSupReply<M>> = self();
    const ref = sysTimeNs();
    send(supPid, DynSupTermChild(ref, me, id));
    const __xar_msg = recvTimeout(10000n); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "DynSupTermed")) {
        const r2 = __xar_m.ref;
        const ok = __xar_m.ok;
        if ((r2 === ref)) {
          return ok;
        }
      }
      return null;
    }
  }

  /** Query the dynamic supervisor for the current list of children as (list (pair sym pid)). */
  /** @caps (!io !actors) */
  export function dynSupWhichChildren<M>(supPid: Pid<DynSupCmd<M>>): readonly [string, Pid<M>][] {
    dsupFlushStale();
    const me: Pid<DynSupReply<M>> = self();
    const ref = sysTimeNs();
    send(supPid, DynSupWhichChildren(ref, me));
    const __xar_msg = recvTimeout(10000n); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "DynSupChildren")) {
        const r2 = __xar_m.ref;
        const result = __xar_m.items;
        if ((r2 === ref)) {
          return result;
        }
      }
      return null;
    }
  }

  /** Cleanly stop the dynamic supervisor, killing all children concurrently (5 s shared deadline). */
  /** @caps (!io !actors) */
  export function dynSupStop<M>(supPid: Pid<DynSupCmd<M>>): boolean {
    dsupFlushStale();
    const me: Pid<DynSupReply<M>> = self();
    const ref = sysTimeNs();
    send(supPid, DynSupStop(ref, me));
    const __xar_msg = recvTimeout(10000n); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "DynSupStopped")) {
        const r2 = __xar_m.ref;
        if ((r2 === ref)) {
          return true;
        }
      }
      return null;
    }
  }

  /** Reply messages sent from a task pool back to a submitter (TpFull: queue at max-pending). */
  export type TaskPoolReply<R> = { tag: "TpResult"; ref: bigint; val: R } | { tag: "TpError"; ref: bigint } | { tag: "TpFull"; ref: bigint };
  export function TpResult<R>(ref: bigint, val: R): TaskPoolReply<R> { return { tag: "TpResult", ref, val }; }
  export function TpError<R>(ref: bigint): TaskPoolReply<R> { return { tag: "TpError", ref }; }
  export function TpFull<R>(ref: bigint): TaskPoolReply<R> { return { tag: "TpFull", ref }; }

  /** Pending task entry waiting in the pool queue; deadline is absolute sys-time-ns (0 = none). */
  export interface TpPending<A, R> {
    readonly ref: bigint;
    readonly caller: Pid<TaskPoolReply<R>>;
    readonly arg: A;
    readonly deadline: bigint;
  }

  /** In-flight task metadata tracked per busy worker for crash fast-fail and completion checks. */
  export interface TpInFlight<R> {
    readonly ref: bigint;
    readonly caller: Pid<TaskPoolReply<R>>;
  }

  /** Command messages accepted by a task-pool worker actor. */
  export type TpWorkerCmd<A, R> = { tag: "TpRunTask"; ref: bigint; caller: Pid<TaskPoolReply<R>>; arg: A } | { tag: "TpWorkerStop" };
  export function TpRunTask<A, R>(ref: bigint, caller: Pid<TaskPoolReply<R>>, arg: A): TpWorkerCmd<A, R> { return { tag: "TpRunTask", ref, caller, arg }; }
  export function TpWorkerStop<A, R>(): TpWorkerCmd<A, R> { return { tag: "TpWorkerStop" }; }

  /** Command messages accepted by a task-pool dispatcher actor. */
  export type TaskPoolCmd<A, R> = { tag: "TpSubmit"; ref: bigint; caller: Pid<TaskPoolReply<R>>; arg: A; deadline: bigint } | { tag: "TpDone"; ref: bigint; caller: Pid<TaskPoolReply<R>>; val: R; worker: Pid<TpWorkerCmd<A, R>> } | { tag: "TpPoolStop" };
  export function TpSubmit<A, R>(ref: bigint, caller: Pid<TaskPoolReply<R>>, arg: A, deadline: bigint): TaskPoolCmd<A, R> { return { tag: "TpSubmit", ref, caller, arg, deadline }; }
  export function TpDone<A, R>(ref: bigint, caller: Pid<TaskPoolReply<R>>, val: R, worker: Pid<TpWorkerCmd<A, R>>): TaskPoolCmd<A, R> { return { tag: "TpDone", ref, caller, val, worker }; }
  export function TpPoolStop<A, R>(): TaskPoolCmd<A, R> { return { tag: "TpPoolStop" }; }

  /** Dispatcher state: idle and all workers, busy assignments, and a bounded two-list FIFO queue. */
  export interface TpState<A, R> {
    readonly idle: readonly Pid<TpWorkerCmd<A, R>>[];
    readonly all: readonly Pid<TpWorkerCmd<A, R>>[];
    readonly busy: ReadonlyMap<Pid<TpWorkerCmd<A, R>>, TpInFlight<R>>;
    readonly front: readonly TpPending<A, R>[];
    readonly back: readonly TpPending<A, R>[];
    readonly npend: bigint;
    readonly maxPend: bigint;
  }

  /** Worker actor loop: executes captured worker-fn on submitted args and reports results to the pool. */
  // local
  /** @caps (!actors !e) */
  function tpWorkerLoop<A, R>(pool: Pid<TaskPoolCmd<A, R>>, workerFn: ((a0: A) => R)): string {
    const me: Pid<TpWorkerCmd<A, R>> = self();
    const __xar_msg = recv(); // recv-match
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "TpRunTask")) {
      const ref = __xar_msg.ref;
      const caller = __xar_msg.caller;
      const arg = __xar_msg.arg;
      {
        const result = workerFn(arg);
        send(pool, TpDone(ref, caller, result, me));
      }
      return tpWorkerLoop(pool, workerFn);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "TpWorkerStop")) {
      return sym("stopped");
    }
    return tpWorkerLoop(pool, workerFn);
  }

  /** Send stop signal to all workers. */
  // local
  /** @caps !actors */
  function tpStopWorkers<A, R>(ws: readonly Pid<TpWorkerCmd<A, R>>[]): boolean {
    if ((ws === null)) {
      return true;
    } else {
      send(head(ws), TpWorkerStop());
      return tpStopWorkers(tail(ws));
    }
  }

  /** Remove a specific worker pid from a worker list. */
  // local
  function tpRemoveWorker<A, R>(ws: readonly Pid<TpWorkerCmd<A, R>>[], target: Pid<TpWorkerCmd<A, R>>, acc: readonly Pid<TpWorkerCmd<A, R>>[]): readonly Pid<TpWorkerCmd<A, R>>[] {
    if ((ws === null)) {
      return reverse(acc);
    } else if (al_equal(head(ws), target)) {
      return tpRemoveWorker(tail(ws), target, acc);
    } else {
      return tpRemoveWorker(tail(ws), target, cons(head(ws), acc));
    }
  }

  /** True when pid is a member of the worker list. */
  // local
  function tpMember<A, R>(ws: readonly Pid<TpWorkerCmd<A, R>>[], target: Pid<TpWorkerCmd<A, R>>): boolean {
    if ((ws === null)) {
      return null;
    } else if (al_equal(head(ws), target)) {
      return true;
    } else {
      return tpMember(tail(ws), target);
    }
  }

  /**
   * Spawn one worker linked to the (exit-trapping) pool, so worker death reaches the pool as an
   * exit message and pool death takes its workers down; links leave no residue on the pool.
   */
  // local
  /** @caps (!actors !e) */
  function tpSpawnWorker<A, R>(pool: Pid<TaskPoolCmd<A, R>>, workerFn: ((a0: A) => R)): Pid<TpWorkerCmd<A, R>> {
    const w: Pid<TpWorkerCmd<A, R>> = spawn(
      (() => {
        return tpWorkerLoop(pool, workerFn);
      }),
      null
    );
    sup.link(w);
    return w;
  }

  /** Spawn n linked worker actors, collecting their typed pids. */
  // local
  /** @caps (!actors !e) */
  function tpSpawnWorkers<A, R>(pool: Pid<TaskPoolCmd<A, R>>, workerFn: ((a0: A) => R), n: bigint, acc: readonly Pid<TpWorkerCmd<A, R>>[]): readonly Pid<TpWorkerCmd<A, R>>[] {
    if ((n <= 0n)) {
      return acc;
    } else {
      return tpSpawnWorkers(pool, workerFn, al_wrap((n - 1n)), cons(tpSpawnWorker(pool, workerFn), acc));
    }
  }

  /** Copy a pool state with replaced queue fields. */
  // local
  function tpWithQueue<A, R>(st: TpState<A, R>, front: readonly TpPending<A, R>[], back: readonly TpPending<A, R>[], npend: bigint): TpState<A, R> {
    return makeTpstate(
      tpstateIdle(st),
      tpstateAll(st),
      tpstateBusy(st),
      front,
      back,
      npend,
      tpstateMaxPend(st)
    );
  }

  /**
   * Pop the next pending task whose caller has not given up, dropping expired ones; returns
   * (pair task-or-nil state).
   */
  // local
  /** @caps !io */
  function tpPopLive<A, R>(st: TpState<A, R>): [TpPending<A, R> | null, TpState<A, R>] {
    const front = tpstateFront(st);
    const back = tpstateBack(st);
    if (((front === null) && (back === null))) {
      return cons(null, st);
    } else if ((front === null)) {
      return tpPopLive(tpWithQueue(st, reverse(back), null, tpstateNpend(st)));
    } else {
      const task = head(front);
      const dl = tppendingDeadline(task);
      const st1 = tpWithQueue(st, tail(front), back, al_wrap((tpstateNpend(st) - 1n)));
      if (((dl > 0n) && (sysTimeNs() > dl))) {
        return tpPopLive(st1);
      } else {
        return cons(task, st1);
      }
    }
  }

  /** Give worker w the next live pending task, or return it to the idle list when the queue is empty. */
  // local
  /** @caps (!io !actors) */
  function tpAssign<A, R>(st: TpState<A, R>, w: Pid<TpWorkerCmd<A, R>>): TpState<A, R> {
    const popped = tpPopLive(st);
    const task = head(popped);
    const st1 = tail(popped);
    if ((task === null)) {
      return makeTpstate(
        cons(w, tpstateIdle(st1)),
        tpstateAll(st1),
        tpstateBusy(st1),
        tpstateFront(st1),
        tpstateBack(st1),
        tpstateNpend(st1),
        tpstateMaxPend(st1)
      );
    } else {
      send(w, TpRunTask(tppendingRef(task), tppendingCaller(task), tppendingArg(task)));
      return makeTpstate(
        tpstateIdle(st1),
        tpstateAll(st1),
        mapPut(tpstateBusy(st1), w, makeTpinflight(tppendingRef(task), tppendingCaller(task))),
        tpstateFront(st1),
        tpstateBack(st1),
        tpstateNpend(st1),
        tpstateMaxPend(st1)
      );
    }
  }

  /** Reply TpError to every queued caller. */
  // local
  /** @caps !actors */
  function tpFailPending<A, R>(ps: readonly TpPending<A, R>[]): boolean {
    if ((ps === null)) {
      return true;
    } else {
      send(tppendingCaller(head(ps)), TpError(tppendingRef(head(ps))));
      return tpFailPending(tail(ps));
    }
  }

  /** Reply TpError to every caller with a task in flight. */
  // local
  /** @caps !actors */
  function tpFailBusy<A, R>(ks: readonly Pid<TpWorkerCmd<A, R>>[], busy: ReadonlyMap<Pid<TpWorkerCmd<A, R>>, TpInFlight<R>>): boolean {
    if ((ks === null)) {
      return true;
    } else {
      const inf = busy.get(head(ks));
      send(tpinflightCaller(inf), TpError(tpinflightRef(inf)));
      return tpFailBusy(tail(ks), busy);
    }
  }

  /**
   * Pool dispatcher recv-match TCO loop: bounded admission, validated completions, and replacement
   * of any dead worker (busy or idle) so capacity is never lost.
   */
  // local
  /** @caps (!io !actors !e) */
  function tpPoolLoop<A, R>(poolSelf: Pid<TaskPoolCmd<A, R>>, workerFn: ((a0: A) => R), st: TpState<A, R>): string {
    const idle = tpstateIdle(st);
    const busy = tpstateBusy(st);
    const __xar_msg = recv(); // recv-match
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "TpSubmit")) {
      const ref = __xar_msg.ref;
      const caller = __xar_msg.caller;
      const arg = __xar_msg.arg;
      const dl = __xar_msg.deadline;
      if ((!(idle === null))) {
        const w = head(idle);
        send(w, TpRunTask(ref, caller, arg));
        return tpPoolLoop(poolSelf, workerFn, makeTpstate(
          tail(idle),
          tpstateAll(st),
          mapPut(busy, w, makeTpinflight(ref, caller)),
          tpstateFront(st),
          tpstateBack(st),
          tpstateNpend(st),
          tpstateMaxPend(st)
        ));
      } else if ((tpstateNpend(st) >= tpstateMaxPend(st))) {
        send(caller, TpFull(ref));
        return tpPoolLoop(poolSelf, workerFn, st);
      } else {
        return tpPoolLoop(poolSelf, workerFn, tpWithQueue(st, tpstateFront(st), cons(makeTppending(ref, caller, arg, dl), tpstateBack(st)), al_wrap((tpstateNpend(st) + 1n))));
      }
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "TpDone")) {
      const ref = __xar_msg.ref;
      const caller = __xar_msg.caller;
      const result = __xar_msg.val;
      const workerPid = __xar_msg.worker;
      if ((busy.has(workerPid) &&
        (tpinflightRef(busy.get(workerPid)) === ref) &&
        al_equal(tpinflightCaller(busy.get(workerPid)), caller))) {
        send(caller, TpResult(ref, result));
        return tpPoolLoop(poolSelf, workerFn, tpAssign(makeTpstate(
          idle,
          tpstateAll(st),
          mapDel(busy, workerPid),
          tpstateFront(st),
          tpstateBack(st),
          tpstateNpend(st),
          tpstateMaxPend(st)
        ), workerPid));
      } else {
        return tpPoolLoop(poolSelf, workerFn, st);
      }
    }
    if ((isPair(__xar_msg) && (head(__xar_msg) === sym("exit")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
      const deadW = head(tail(__xar_msg));
      if ((al_truthy(pidp(deadW)) && al_truthy(tpMember(tpstateAll(st), deadW)))) {
        const busy1 = (
          busy.has(deadW)
            ? (() => {
              const inf = busy.get(deadW);
              send(tpinflightCaller(inf), TpError(tpinflightRef(inf)));
              return mapDel(busy, deadW);
            })()
            : busy
        );
        const idle1 = tpRemoveWorker(idle, deadW, null);
        const all1 = tpRemoveWorker(tpstateAll(st), deadW, null);
        const newW = tpSpawnWorker(poolSelf, workerFn);
        return tpPoolLoop(poolSelf, workerFn, tpAssign(makeTpstate(
          idle1,
          cons(newW, all1),
          busy1,
          tpstateFront(st),
          tpstateBack(st),
          tpstateNpend(st),
          tpstateMaxPend(st)
        ), newW));
      } else {
        return tpPoolLoop(poolSelf, workerFn, st);
      }
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "TpPoolStop")) {
      tpFailBusy(mapKeys(busy), busy);
      tpFailPending(tpstateFront(st));
      tpFailPending(reverse(tpstateBack(st)));
      tpStopWorkers(tpstateAll(st));
      return sym("stopped");
    }
    return tpPoolLoop(poolSelf, workerFn, st);
  }

  /**
   * Start a task pool with at least 1 worker and at most max-pending queued tasks (>= 1);
   * submissions beyond the bound are rejected immediately instead of growing the queue.
   */
  /** @caps (!io !actors !e) */
  export function taskPoolStartOpts<A, R>(workers: bigint, maxPending: bigint, workerFn: ((a0: A) => R)): Pid<TaskPoolCmd<A, R>> {
    const n = ((workers < 1n) ? 1n : workers);
    const cap = ((maxPending < 1n) ? 1n : maxPending);
    return spawn(
      (() => {
        sup.trapExit(true);
        const me: Pid<TaskPoolCmd<A, R>> = self();
        const ws = tpSpawnWorkers(me, workerFn, n, null);
        return tpPoolLoop(me, workerFn, makeTpstate(ws, ws, new Map(), null, null, 0n, cap));
      }),
      null
    );
  }

  /** Start a task pool with at least 1 worker green actor and the default 1024-task queue bound. */
  /** @caps (!io !actors !e) */
  export function taskPoolStart<A, R>(workers: bigint, workerFn: ((a0: A) => R)): Pid<TaskPoolCmd<A, R>> {
    return taskPoolStartOpts(workers, 1024n, workerFn);
  }

  /** Discard task-pool replies left over from earlier timed-out submissions (submits are synchronous). */
  // local
  /** @caps !actors */
  function tpFlushStale<R>(): boolean {
    const __xar_msg = recvTimeout(0n); // recv-match
    if (__xar_msg === null) {
      return true;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "TpResult")) {
        return tpFlushStale();
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "TpError")) {
        return tpFlushStale();
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "TpFull")) {
        return tpFlushStale();
      }
      return null;
    }
  }

  /**
   * Submit a serializable argument and block until result, worker crash, full queue, or timeout
   * (nil for all failures); a task still queued at its deadline is dropped unexecuted.
   */
  /** @caps (!io !actors) */
  export function taskPoolSubmit<A, R>(pool: Pid<TaskPoolCmd<A, R>>, arg: A, timeoutMs: bigint): R | null {
    tpFlushStale();
    const me: Pid<TaskPoolReply<R>> = self();
    const ref = sysTimeNs();
    const dl = ((timeoutMs < 0n) ? 0n : al_wrap((ref + al_wrap((timeoutMs * 1000000n)))));
    send(pool, TpSubmit(ref, me, arg, dl));
    if ((timeoutMs < 0n)) {
      const __xar_msg = recv(); // recv-match
      if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "TpResult")) {
        const r2 = __xar_msg.ref;
        const result = __xar_msg.val;
        if ((r2 === ref)) {
          return result;
        }
      }
      if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "TpError")) {
        const r2 = __xar_msg.ref;
        if ((r2 === ref)) {
          return null;
        }
      }
      if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "TpFull")) {
        const r2 = __xar_msg.ref;
        if ((r2 === ref)) {
          return null;
        }
      }
      return null;
    } else {
      const __xar_msg = recvTimeout(timeoutMs); // recv-match
      if (__xar_msg === null) {
        return null;
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "TpResult")) {
          const r2 = __xar_m.ref;
          const result = __xar_m.val;
          if ((r2 === ref)) {
            return result;
          }
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "TpError")) {
          const r2 = __xar_m.ref;
          if ((r2 === ref)) {
            return null;
          }
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "TpFull")) {
          const r2 = __xar_m.ref;
          if ((r2 === ref)) {
            return null;
          }
        }
        return null;
      }
    }
  }

  /** Stop the task pool: queued and in-flight callers get TpError, then all workers stop. */
  /** @caps !actors */
  export function taskPoolStop<A, R>(pool: Pid<TaskPoolCmd<A, R>>): boolean {
    return send(pool, TpPoolStop());
  }

  /** Message protocol accepted by pub-sub subscribers: published events or control tags. */
  export type PubSubSubMsg<Q> = { _tag: "PsEvent"; topic: string; payload: Q } | { _tag: "PsCtrl"; tag: string };
  export function PsEvent<Q>(topic: string, payload: Q): PubSubSubMsg<Q> { return { _tag: "PsEvent", topic, payload }; }
  export function PsCtrl<Q>(tag: string): PubSubSubMsg<Q> { return { _tag: "PsCtrl", tag }; }

  /** Reply messages sent by a pub-sub actor back to callers. */
  export type PubSubReply = { tag: "PubSubStopped"; ref: bigint };
  export function PubSubStopped(ref: bigint): PubSubReply { return { tag: "PubSubStopped", ref }; }

  /** Command messages accepted by a pub-sub actor. */
  export type PubSubCmd<Q> = { tag: "PsSubscribe"; topic: string; sub: Pid<PubSubSubMsg<Q>> } | { tag: "PsUnsubscribe"; topic: string; sub: Pid<PubSubSubMsg<Q>> } | { tag: "PsPublish"; topic: string; payload: Q } | { tag: "PsStop"; ref: bigint; replyTo: Pid<PubSubReply> };
  export function PsSubscribe<Q>(topic: string, sub: Pid<PubSubSubMsg<Q>>): PubSubCmd<Q> { return { tag: "PsSubscribe", topic, sub }; }
  export function PsUnsubscribe<Q>(topic: string, sub: Pid<PubSubSubMsg<Q>>): PubSubCmd<Q> { return { tag: "PsUnsubscribe", topic, sub }; }
  export function PsPublish<Q>(topic: string, payload: Q): PubSubCmd<Q> { return { tag: "PsPublish", topic, payload }; }
  export function PsStop<Q>(ref: bigint, replyTo: Pid<PubSubReply>): PubSubCmd<Q> { return { tag: "PsStop", ref, replyTo }; }

  /** Remove a subscriber pid from all topics in the topic map. */
  // local
  function psEvictFromAll<P>(topics: ReadonlyMap<string, ReadonlyMap<P, boolean>>, ks: readonly string[], dead: P): ReadonlyMap<string, ReadonlyMap<P, boolean>> {
    if ((ks === null)) {
      return topics;
    } else {
      const k = head(ks);
      const subs = topics.get(k);
      const subs1 = (subs.has(dead) ? mapDel(subs, dead) : subs);
      const topics1 = ((al_len(subs1) === 0n) ? mapDel(topics, k) : mapPut(topics, k, subs1));
      return psEvictFromAll(topics1, tail(ks), dead);
    }
  }

  /** True when pid is still subscribed to any topic. */
  // local
  function psSubscribedP<P>(topics: ReadonlyMap<string, ReadonlyMap<P, boolean>>, ks: readonly string[], who: P): boolean {
    if ((ks === null)) {
      return null;
    } else if (topics.get(head(ks)).has(who)) {
      return true;
    } else {
      return psSubscribedP(topics, tail(ks), who);
    }
  }

  /**
   * Deliver one event, dropping it for a subscriber whose mailbox is full: a send that raises
   * (ALIEN_ACR_MAX_MBOX back-pressure) must never crash the broker shared by every subscriber.
   */
  // local
  /** @caps (!actors !try) */
  function psTrySend<Q>(sub: Pid<PubSubSubMsg<Q>>, msg: PubSubSubMsg<Q>): boolean {
    const r = xaTry(
      ((): boolean => {
        send(sub, msg);
        return true;
      })
    );
    return (vecp(r) && al_eq(al_at(r, 0n), sym("ok")));
  }

  /** Send a message to each subscriber pid for a topic (lossy only for overloaded subscribers). */
  // local
  /** @caps (!actors !try) */
  function psFanout<Q>(ks: readonly Pid<PubSubSubMsg<Q>>[], topic: string, payload: Q): boolean {
    if ((ks === null)) {
      return true;
    } else {
      psTrySend(head(ks), PsEvent(topic, payload));
      return psFanout(tail(ks), topic, payload);
    }
  }

  /**
   * Cancel and forget the remote monitor of a subscriber that left its last topic. A local monitor (ref 0)
   * cannot be cancelled, so its entry stays until the subscriber's 'down and a re-subscribe reuses it
   * instead of stacking one more uncancellable monitor per subscribe/unsubscribe cycle.
   */
  // local
  /** @caps !actors */
  function psPrune<Q>(topics: ReadonlyMap<string, ReadonlyMap<Pid<PubSubSubMsg<Q>>, boolean>>, monitored: ReadonlyMap<Pid<PubSubSubMsg<Q>>, bigint>, who: Pid<PubSubSubMsg<Q>>): ReadonlyMap<Pid<PubSubSubMsg<Q>>, bigint> {
    if ((monitored.has(who) &&
      (monitored.get(who) > 0n) &&
      (!(al_truthy(psSubscribedP(topics, mapKeys(topics), who)))))) {
      otpDemonitor(monitored.get(who));
      return mapDel(monitored, who);
    } else {
      return monitored;
    }
  }

  /** Give a stopping caller time to drain its mailbox before dropping an undeliverable acknowledgment. */
  // local
  /** @caps (!actors !try) */
  function psAckStop(to_2: Pid<PubSubReply>, reply: PubSubReply, retries: bigint): boolean {
    const r = xaTry(
      (() => {
        return send(to_2, reply);
      })
    );
    if (al_eq(al_at(r, 0n), sym("ok"))) {
      return true;
    } else if ((retries <= 0n)) {
      return null;
    } else {
      const __xar_msg = recvTimeout(10n); // recv-match
      if (__xar_msg === null) {
        return psAckStop(to_2, reply, al_wrap((retries - 1n)));
      } else {
        return null;
      }
    }
  }

  /**
   * Pub-sub monitor bookkeeping without spawning an actor: a local subscriber (monitor ref 0) stays in the
   * monitored set after leaving its last topic, since its runtime monitor cannot be cancelled and a new one
   * per re-subscribe would leak, and a subscriber still in another topic keeps its local or remote entry.
   */
  /** @caps !actors */
  export function acrOtpSelfCheck(): boolean {
    const who: Pid<PubSubSubMsg<string>> = self();
    const topics = mapPut(new Map(), sym("other"), mapPut(new Map(), who, true));
    const local = mapPut(new Map(), who, 0n);
    const remote = mapPut(new Map(), who, 7n);
    return (
      al_bool((psPrune(new Map(), local, who)).has(who)) &&
      (
        al_bool((psPrune(topics, local, who)).has(who)) &&
        al_bool((psPrune(topics, remote, who)).has(who))
      )
    );
  }

  /**
   * Pub-sub actor main recv-match TCO loop managing topics, subscribers, and monitors; monitored maps each
   * watched subscriber to its remote monitor ref (pruned on its last unsubscribe) or 0 for a local monitor
   * (kept until its 'down, since the runtime cannot cancel it).
   *   Runtime monitor delivery is best effort when the broker mailbox fills;
   *   an explicit unsubscribe does not depend on a monitor notice.
   */
  // local
  /** @caps (!actors !try) */
  function psLoop<Q>(topics: ReadonlyMap<string, ReadonlyMap<Pid<PubSubSubMsg<Q>>, boolean>>, monitored: ReadonlyMap<Pid<PubSubSubMsg<Q>>, bigint>): string {
    const __xar_msg = recv(); // recv-match
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "PsSubscribe")) {
      const topic = __xar_msg.topic;
      const subscriber = __xar_msg.sub;
      const subs = (topics.has(topic) ? topics.get(topic) : new Map());
      const subs1 = mapPut(subs, subscriber, true);
      const topics1 = mapPut(topics, topic, subs1);
      const monitored1 = (
        monitored.has(subscriber)
          ? monitored
          : (() => {
            const mr = monitor(subscriber);
            return mapPut(monitored, subscriber, (numberp(mr) ? al_wrap((mr + 0n)) : 0n));
          })()
      );
      return psLoop(topics1, monitored1);
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "PsUnsubscribe")) {
      const topic = __xar_msg.topic;
      const subscriber = __xar_msg.sub;
      if (topics.has(topic)) {
        const subs = topics.get(topic);
        const subs1 = (subs.has(subscriber) ? mapDel(subs, subscriber) : subs);
        const topics1 = ((al_len(subs1) === 0n) ? mapDel(topics, topic) : mapPut(topics, topic, subs1));
        return psLoop(topics1, psPrune(topics1, monitored, subscriber));
      } else {
        return psLoop(topics, monitored);
      }
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "PsPublish")) {
      const topic = __xar_msg.topic;
      const payload = __xar_msg.payload;
      if (topics.has(topic)) {
        const subs = topics.get(topic);
        psFanout(mapKeys(subs), topic, payload);
        return psLoop(topics, monitored);
      } else {
        return psLoop(topics, monitored);
      }
    }
    if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
      const deadPid = head(tail(__xar_msg));
      if ((al_truthy(pidp(deadPid)) && monitored.has(deadPid))) {
        return psLoop(psEvictFromAll(topics, mapKeys(topics), deadPid), mapDel(monitored, deadPid));
      } else {
        return psLoop(topics, monitored);
      }
    }
    if ((isPair(__xar_msg) && (head(__xar_msg) === sym(":down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (isPair(tail(tail(tail(__xar_msg)))) && true && (tail(tail(tail(tail(__xar_msg)))) === null)))))) {
      const mr = head(tail(__xar_msg));
      const deadPid = head(tail(tail(__xar_msg)));
      if ((al_truthy(pidp(deadPid)) && monitored.has(deadPid) && al_equal(monitored.get(deadPid), mr))) {
        return psLoop(psEvictFromAll(topics, mapKeys(topics), deadPid), mapDel(monitored, deadPid));
      } else {
        return psLoop(topics, monitored);
      }
    }
    if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "PsStop")) {
      const ref = __xar_msg.ref;
      const from = __xar_msg.replyTo;
      psAckStop(from, PubSubStopped(ref), 50n);
      return sym("stopped");
    }
    return psLoop(topics, monitored);
  }

  /**
   * Start a pub-sub actor managing topic subscriptions with automatic dead-subscriber eviction; it needs
   * !try because fanout drops (rather than crashes on) events for subscribers whose mailbox is full.
   */
  /** @caps (!actors !try) */
  export function pubsubStart<Q>(): Pid<PubSubCmd<Q>> {
    return spawn(
      (() => {
        return psLoop(new Map(), new Map());
      }),
      null
    );
  }

  /** Subscribe a pid to a topic on the pub-sub actor. */
  /** @caps !actors */
  export function pubsubSubscribe<Q>(ps: Pid<PubSubCmd<Q>>, topic: string, subscriber: Pid<PubSubSubMsg<Q>>): boolean {
    return send(ps, PsSubscribe(topic, subscriber));
  }

  /** Unsubscribe a pid from a topic on the pub-sub actor. */
  /** @caps !actors */
  export function pubsubUnsubscribe<Q>(ps: Pid<PubSubCmd<Q>>, topic: string, subscriber: Pid<PubSubSubMsg<Q>>): boolean {
    return send(ps, PsUnsubscribe(topic, subscriber));
  }

  /** Publish a message to all subscribers of a topic. */
  /** @caps !actors */
  export function pubsubPublish<Q>(ps: Pid<PubSubCmd<Q>>, topic: string, msg: Q): boolean {
    return send(ps, PsPublish(topic, msg));
  }

  /** Request broker shutdown and wait for its acknowledgment, preserving unrelated caller messages. */
  /** @caps (!io !actors) */
  export function pubsubStop<Q>(ps: Pid<PubSubCmd<Q>>): boolean {
    const me: Pid<PubSubReply> = self();
    const ref = sysTimeNs();
    send(ps, PsStop(ref, me));
    const __xar_msg = recvTimeout(5000n); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "PubSubStopped")) {
        const r2 = __xar_m.ref;
        if ((r2 === ref)) {
          return true;
        }
      }
      return null;
    }
  }

}

