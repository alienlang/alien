// [Alien pure view (ts) | 40 fns, 1 structs | 27 effectful]
// effects: spawn=2
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a: any, b: any): any { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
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
function al_len(v: any): any { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

export namespace acr_supervisor {
  // export: link, unlink, trap-exit, exit-actor, start-supervisor, start-supervisor-opts, acr-child-spec, start-supervisor-typed, start-supervisor-typed-opts, childspec, suppid, supnotice, supctl, supstrategy

  /**
   * Closed set of restart strategies; sup-check-strategy narrows a caller's sym into it, so the
   * supervisor loop dispatches with an exhaustive case and an unknown strategy never reaches it.
   */
  export type SupStrategy = "one-for-one" | "one-for-all" | "rest-for-one";

  /** Validated restart budget: max-restarts in the intensity window is never negative. */
  export type SupRestarts = bigint /* refine n: (>= n 0) */;

  /** Validated intensity window length in seconds (or nanoseconds once scaled): always at least 1. */
  export type SupWindow = bigint /* refine n: (>= n 1) */;

  /**
   * Supervised child handle: the supervisor itself only ever sends the 'start gate symbol to a child
   * (links, monitors, and exit signals carry no mailbox message), so children are (pid sym) handles.
   */
  export type SupPid = Pid<string>;

  /**
   * Child id as carried in specs, notices, and summaries: the symbol of the documented
   * (list id fn args) child-spec convention (ids of other types still flow through the gradual lookup).
   */
  export type ChildId = string;

  /**
   * Statically typed supervised child: an id plus the nullary entry thunk the supervisor starts and
   * restarts. The !e parameter publishes that thunk's capabilities, so starting it needs no dynamic call.
   */
  export interface ChildSpec<I, R> {
    readonly id: I;
    readonly start: (() => R);
  }

  /** Running supervised child record carrying live pid, child id, and the spec that (re)starts it. */
  export type ChildEntry<I, R> = [SupPid, ChildId, ChildSpec<I, R>];

  /** Child summary pair (list id pid) sent in sup-ready, children, and children-restarted notices. */
  export type ChildSummaryItem = [ChildId, readonly SupPid[]];

  /** Split result around a crashed child: #(reversed-prefix-entries crashed-entry suffix-entries). */
  export type ChildSplit<I, R> = [readonly ChildEntry<I, R>[], ChildEntry<I, R>, readonly ChildEntry<I, R>[]];

  /**
   * Parent notice protocol: the (list tag ...) notices a supervisor sends to the actor that started it
   * (sup-ready, children, child-done, child-restarted, children-restarted, sup-max-restarts, sup-stopped),
   * whose elements are tags and ids, pids, restart counts, and child summaries.
   */
  export type SupNotice = readonly (string | bigint | SupPid | readonly ChildSummaryItem[])[];

  /**
   * Supervisor control protocol: bare 'stop or list-shaped requests ((list 'stop reply-to),
   * (list 'which-children reply-to)) carrying a (pid SupNotice) reply handle.
   */
  export type SupCtl = string | readonly (string | Pid<SupNotice>)[];

  /**
   * Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_link) p).
   * Calls (self) so stock -O2 leaf inlining never eliminates the direct call site.
   */
  // local
  /** @caps !actors */
  function __acr_rt_link<M>(p: Pid<M>): boolean {
    const _s = self();
    return al_eq(p, _s);
  }

  /** Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_unlink) p). */
  // local
  /** @caps !actors */
  function __acr_rt_unlink<M>(p: Pid<M>): boolean {
    const _s = self();
    return al_eq(p, _s);
  }

  /** Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_trap_exit) flag). */
  // local
  /** @caps !actors */
  function __acr_rt_trap_exit(flag: boolean): boolean {
    const _s = self();
    if (al_truthy(flag)) {
      return true;
    } else {
      return null;
    }
  }

  /** Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_exit_signal) p reason). */
  // local
  /** @caps !actors */
  function __acr_rt_exit_signal<M, A>(p: Pid<M>, reason: A): boolean {
    const _s = self();
    if (al_eq(p, _s)) {
      return al_bool((!(reason === null)));
    } else {
      return true;
    }
  }

  /**
   * Establish a bidirectional supervision link between the current actor and target pid p,
   * whose message protocol m stays opaque to the link.
   */
  /** @caps !actors */
  export function link<M>(p: Pid<M>): boolean {
    return __acr_rt_link(p);
  }

  /** Remove a bidirectional supervision link between the current actor and target pid p. */
  /** @caps !actors */
  export function unlink<M>(p: Pid<M>): boolean {
    return __acr_rt_unlink(p);
  }

  /** Enable or disable exit trapping on the current actor, returning the previous boolean state. */
  /** @caps !actors */
  export function trapExit(flag: boolean): boolean {
    return __acr_rt_trap_exit(flag);
  }

  /**
   * Send a supervision exit signal with reason to target pid p (an exit signal is not a mailbox
   * message, so p's own protocol m is unconstrained).
   */
  /** @caps !actors */
  export function exitActor<M, A>(p: Pid<M>, reason: A): boolean {
    return __acr_rt_exit_signal(p, reason);
  }

  /**
   * Gate the child until its link is installed, even if its body exits immediately.
   * The spec's !e instantiation keeps the entry call statically checked instead of dynamic.
   */
  // local
  /** @caps (!actors !e) */
  function supSpawnChild<I, R>(spec: ChildSpec<I, R>): SupPid {
    const p = spawn(
      (() => {
        recv();
        return childspecStart(spec)();
      }),
      null
    );
    link(p);
    send(p, sym("start"));
    return p;
  }

  /** Check that apply can consume the argument list before starting any actors. */
  // local
  function supProperListP<A>(xs0: A): boolean {
    const xs = ((0n === 1n) ? sym("xs") : xs0);
    if ((xs === null)) {
      return true;
    } else if (pairp(xs)) {
      return supProperListP(tail(xs));
    } else {
      return null;
    }
  }

  /** Return t iff child id cid already appears in seen (by structural equality). */
  // local
  function supIdMemP<A>(cid: A, seen: readonly A[]): boolean {
    if ((seen === null)) {
      return null;
    } else if (al_equal(cid, head(seen))) {
      return true;
    } else {
      return supIdMemP(cid, tail(seen));
    }
  }

  /**
   * Validate every legacy child spec synchronously before spawning: proper spec list, exact
   * (list id fn args) shape, callable fn, proper args list, and unique child ids across the supervisor.
   */
  // local
  function supValidateSpecs<E>(specs: readonly E[], seen: readonly E[]): boolean {
    if ((specs === null)) {
      return true;
    } else if ((!pairp(specs))) {
      throw new Error("supervisor: child-specs must be a proper list");
    } else {
      const sp0 = head(specs);
      const sp = ((0n === 1n) ? sym("spec") : sp0);
      if ((!(pairp(sp) && pairp(tail(sp)) && pairp(tail(tail(sp))) && (tail(tail(tail(sp))) === null)))) {
        throw new Error("supervisor: child spec must be (list id fn args)");
      } else if ((!(al_truthy(functionp(nth(1n, sp)))))) {
        throw new Error(("supervisor: child fn must be callable for id: " + al_str(nth(0n, sp))));
      } else if ((!(al_truthy(supProperListP(nth(2n, sp)))))) {
        throw new Error(("supervisor: child args must be a proper list for id: " + al_str(nth(0n, sp))));
      } else if (al_truthy(supIdMemP(nth(0n, sp), seen))) {
        throw new Error(("supervisor: duplicate child id: " + al_str(nth(0n, sp))));
      } else {
        return supValidateSpecs(tail(specs), cons(nth(0n, sp), seen));
      }
    }
  }

  /** Reject duplicate child ids among typed child specs (by structural equality) before spawning anything. */
  // local
  /** @caps !e */
  function supCheckTypedIds<I, R>(specs: readonly ChildSpec<I, R>[], seen: readonly I[]): boolean {
    if ((specs === null)) {
      return true;
    } else if (al_truthy(supIdMemP(childspecId(head(specs)), seen))) {
      throw new Error(("supervisor: duplicate child id: " + al_str(childspecId(head(specs)))));
    } else {
      return supCheckTypedIds(tail(specs), cons(childspecId(head(specs)), seen));
    }
  }

  /** Validate restart-intensity bounds: max-restarts >= 0 and max-seconds >= 1. */
  // local
  function supCheckIntensity(maxRestarts: bigint, maxSeconds: bigint): boolean {
    if ((maxRestarts < 0n)) {
      throw new Error(("supervisor: max-restarts must be >= 0, got: " + al_str(maxRestarts)));
    } else if ((maxSeconds < 1n)) {
      throw new Error(("supervisor: max-seconds must be >= 1, got: " + al_str(maxSeconds)));
    } else {
      return true;
    }
  }

  /** Spawn and link every validated child spec, preserving declaration order. */
  // local
  /** @caps (!actors !e) */
  function supSpawnAll<I, R>(specs: readonly ChildSpec<I, R>[], acc: readonly ChildEntry<I, R>[]): readonly ChildEntry<I, R>[] {
    if ((specs === null)) {
      return reverse(acc);
    } else {
      const sp = head(specs);
      const cpid = supSpawnChild(sp);
      return supSpawnAll(tail(specs), cons([cpid, nth(0n, [childspecId(sp), sym("id")]), sp], acc));
    }
  }

  /** Respawn and link every child from existing ChildEntry tuples, preserving spec order. */
  // local
  /** @caps (!actors !e) */
  function supRespawnAll<I, R>(entries: readonly ChildEntry<I, R>[], acc: readonly ChildEntry<I, R>[]): readonly ChildEntry<I, R>[] {
    if ((entries === null)) {
      return reverse(acc);
    } else {
      const ent = head(entries);
      const sp = al_at(ent, 2n);
      const cpid = supSpawnChild(sp);
      return supRespawnAll(tail(entries), cons([cpid, al_at(ent, 1n), sp], acc));
    }
  }

  /** Collect (list id pid) pairs for all currently supervised children. */
  // local
  /** @caps !e */
  function supChildSummary<I, R>(children: readonly ChildEntry<I, R>[], acc: readonly ChildSummaryItem[]): readonly ChildSummaryItem[] {
    if ((children === null)) {
      return reverse(acc);
    } else {
      const ent = head(children);
      return supChildSummary(tail(children), cons(cons(al_at(ent, 1n), cons(al_at(ent, 0n), null)), acc));
    }
  }

  /** Reverse child entry list xs onto acc without allocating an intermediate reversed list. */
  // local
  /** @caps !e */
  function supRevAppend<I, R>(xs: readonly ChildEntry<I, R>[], acc: readonly ChildEntry<I, R>[]): readonly ChildEntry<I, R>[] {
    if ((xs === null)) {
      return acc;
    } else {
      return supRevAppend(tail(xs), cons(head(xs), acc));
    }
  }

  /**
   * Block until a 'down notice arrives for cpid, re-sending untrappable 'kill every 250ms,
   * then drain any stale (exit cpid _) signal already queued in the supervisor mailbox.
   */
  // local
  /** @caps !actors */
  function supAwaitDown(cpid: SupPid): boolean {
    const done = (() => {
      const __xar_msg = recvTimeout(250n); // recv-match
      if (__xar_msg === null) {
        return null;
      } else {
        const __xar_m = __xar_msg[1];
        if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
          const p = head(tail(__xar_m));
          if (al_equal(p, cpid)) {
            return true;
          }
        }
        return null;
      }
    })();
    if (al_truthy(done)) {
      {
        const __xar_msg = recvTimeout(0n); // recv-match
        if (__xar_msg === null) {
          null;
        } else {
          const __xar_m = __xar_msg[1];
          if (((isPair(__xar_m) && (head(__xar_m) === sym("exit")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null)))) &&
            ((p) => al_equal(p, cpid))(head(tail(__xar_m))))) {
            const p = head(tail(__xar_m));
            true;
          }
        }
      }
      return true;
    } else {
      exitActor(cpid, sym("kill"));
      return supAwaitDown(cpid);
    }
  }

  /**
   * Terminate children sequentially in list order (callers pass reversed spec order): monitor, unlink,
   * send untrappable 'kill, and await 'down for each child before stopping the next, so old children are
   * dead before replacements spawn or stop confirmation is sent.
   */
  // local
  /** @caps !actors */
  function supKillAll<I, R>(children: readonly ChildEntry<I, R>[]): boolean {
    if ((children === null)) {
      return true;
    } else {
      const cpid = al_at(head(children), 0n);
      monitor(cpid);
      unlink(cpid);
      exitActor(cpid, sym("kill"));
      supAwaitDown(cpid);
      return supKillAll(tail(children));
    }
  }

  /** Split children around target-pid into #(prefix-rev entry suffix) in a single pass, or nil if absent. */
  // local
  /** @caps !e */
  function supSplitAt<I, R>(children: readonly ChildEntry<I, R>[], targetPid: SupPid, prefixRev: readonly ChildEntry<I, R>[]): ChildSplit<I, R> | null {
    if ((children === null)) {
      return null;
    } else if (al_equal(al_at(head(children), 0n), targetPid)) {
      return [prefixRev, head(children), tail(children)];
    } else {
      return supSplitAt(tail(children), targetPid, cons(head(children), prefixRev));
    }
  }

  /**
   * Prune newest-first restart timestamps strictly older than window-ns relative to now,
   * using overflow-proof age comparison (now - t0 <= window-ns) and stopping at the first expired entry.
   */
  // local
  function supPruneTs(tsList: readonly bigint[], now: bigint, windowNs: bigint, acc: readonly bigint[]): readonly bigint[] {
    if ((tsList === null)) {
      return reverse(acc);
    } else {
      const t0 = head(tsList);
      if ((al_wrap((now - t0)) <= windowNs)) {
        return supPruneTs(tail(tsList), now, windowNs, cons(t0, acc));
      } else {
        return reverse(acc);
      }
    }
  }

  /** Narrow a caller-supplied strategy symbol into SupStrategy, aborting on unsupported strategy names. */
  // local
  function supCheckStrategy(strategy: string): SupStrategy {
    switch (strategy) {
      case sym("one-for-one"):
      {
        return sym("one-for-one");
      }
      case sym("one-for-all"):
      {
        return sym("one-for-all");
      }
      case sym("rest-for-one"):
      {
        return sym("rest-for-one");
      }
      default:
      {
        throw new Error(("supervisor: unsupported strategy: " + al_str(strategy)));
      }
    }
  }

  /** Build a typed parent notice as cons cells, preserving the wire order without a runtime builder. */
  // macro
  export function supSendNotice(parent: unknown, tag: unknown, ...fields: readonly unknown[]): unknown {
    const cells = ((loop, xs, acc) => {
      if ((xs === null)) {
        return acc;
      } else {
        return loop(loop, tail(xs), [sym("cons"), head(xs), acc]);
      }
    });
    return [sym("send"), parent, [sym("cons"), tag, cells(cells, reverse(fields), null)]];
  }

  /** one-for-one: respawn only the crashed entry in place and report child-restarted to the parent. */
  // local
  /** @caps (!actors !e) */
  function supRestartOne<I, R>(parent: Pid<SupNotice>, entry: ChildEntry<I, R>, prefixRev: readonly ChildEntry<I, R>[], suffix: readonly ChildEntry<I, R>[], recentCount: bigint): readonly ChildEntry<I, R>[] {
    const spec = al_at(entry, 2n);
    const newPid = supSpawnChild(spec);
    const nextChildren = supRevAppend(prefixRev, cons([newPid, al_at(entry, 1n), spec], suffix));
    supSendNotice(parent, sym("child-restarted"), al_at(entry, 1n), al_at(entry, 0n), newPid, recentCount);
    return nextChildren;
  }

  /**
   * one-for-all: kill every surviving sibling (newest first), respawn all children in spec order,
   * and report children-restarted with the fresh child summary.
   */
  // local
  /** @caps (!actors !e) */
  function supRestartAll<I, R>(parent: Pid<SupNotice>, children: readonly ChildEntry<I, R>[], entry: ChildEntry<I, R>, prefixRev: readonly ChildEntry<I, R>[], suffix: readonly ChildEntry<I, R>[], recentCount: bigint): readonly ChildEntry<I, R>[] {
    supKillAll(supRevAppend(suffix, prefixRev));
    const nextChildren = supRespawnAll(children, null);
    supSendNotice(parent, sym("children-restarted"), sym("one-for-all"), al_at(entry, 1n), al_at(entry, 0n), supChildSummary(nextChildren, null), recentCount);
    return nextChildren;
  }

  /**
   * rest-for-one: kill the siblings started after the crashed child (newest first), respawn the crashed
   * child and those siblings in spec order, and report children-restarted with the fresh child summary.
   */
  // local
  /** @caps (!actors !e) */
  function supRestartRest<I, R>(parent: Pid<SupNotice>, entry: ChildEntry<I, R>, prefixRev: readonly ChildEntry<I, R>[], suffix: readonly ChildEntry<I, R>[], recentCount: bigint): readonly ChildEntry<I, R>[] {
    supKillAll(reverse(suffix));
    const nextChildren = supRevAppend(prefixRev, supRespawnAll(cons(entry, suffix), null));
    supSendNotice(parent, sym("children-restarted"), sym("rest-for-one"), al_at(entry, 1n), al_at(entry, 0n), supChildSummary(nextChildren, null), recentCount);
    return nextChildren;
  }

  /**
   * Main supervisor event loop supporting one-for-one, one-for-all, rest-for-one, and sliding restart intensity.
   * Parent notices are consed so every element checks against the typed SupNotice handle protocol.
   */
  // local
  /** @caps (!io !actors !e) */
  function supLoop<I, R>(parent: Pid<SupNotice>, strategy: SupStrategy, children: readonly ChildEntry<I, R>[], restartTs: readonly bigint[], maxRestarts: SupRestarts, windowNs: SupWindow): string {
    const msg = recv();
    if (al_eq(msg, sym("stop"))) {
      supKillAll(reverse(children));
      supSendNotice(parent, sym("sup-stopped"), self());
      return sym("stopped");
    } else if ((!pairp(msg))) {
      return supLoop(parent, strategy, children, restartTs, maxRestarts, windowNs);
    } else {
      const tag = head(msg);
      const rest1 = tail(msg);
      if ((al_eq(tag, sym("exit")) && pairp(rest1) && pairp(tail(rest1)))) {
        const deadPid = head(rest1);
        const reason = head(tail(rest1));
        if ((!al_truthy(pidp(deadPid)))) {
          return supLoop(parent, strategy, children, restartTs, maxRestarts, windowNs);
        } else if (al_equal(deadPid, parent)) {
          supKillAll(reverse(children));
          if (al_eq(reason, sym("normal"))) {
            return sym("parent-exit");
          } else {
            throw new Error(("supervisor: parent exited: " + al_str(reason)));
          }
        } else {
          const sp = supSplitAt(children, deadPid, null);
          if ((sp === null)) {
            return supLoop(parent, strategy, children, restartTs, maxRestarts, windowNs);
          } else {
            const prefixRev = al_at(sp, 0n);
            const entry = al_at(sp, 1n);
            const suffix = al_at(sp, 2n);
            const childPid = al_at(entry, 0n);
            const cid = al_at(entry, 1n);
            if (al_eq(reason, sym("normal"))) {
              supSendNotice(parent, sym("child-done"), cid, childPid);
              return supLoop(parent, strategy, supRevAppend(prefixRev, suffix), restartTs, maxRestarts, windowNs);
            } else {
              const now = sysTimeNs();
              const recent = cons(now, supPruneTs(restartTs, now, windowNs, null));
              const recentCount = al_len(recent);
              if ((recentCount > maxRestarts)) {
                supKillAll(supRevAppend(suffix, prefixRev));
                supSendNotice(parent, sym("sup-max-restarts"), cid, childPid, al_wrap((recentCount - 1n)));
                return sym("max-restarts");
              } else {
                return supLoop(parent, strategy, (() => {
                  switch (strategy) {
                    case sym("one-for-one"):
                    {
                      return supRestartOne(parent, entry, prefixRev, suffix, recentCount);
                    }
                    case sym("one-for-all"):
                    {
                      return supRestartAll(parent, children, entry, prefixRev, suffix, recentCount);
                    }
                    case sym("rest-for-one"):
                    {
                      return supRestartRest(parent, entry, prefixRev, suffix, recentCount);
                    }
                    default: {
                      return null;
                    }
                  }
                })(), recent, maxRestarts, windowNs);
              }
            }
          }
        }
      } else if ((al_eq(tag, sym("which-children")) && pairp(rest1))) {
        {
          const replyTo = head(rest1);
          if (al_truthy(pidp(replyTo))) {
            send(replyTo, [sym("children"), supChildSummary(children, null)]);
          }
        }
        return supLoop(parent, strategy, children, restartTs, maxRestarts, windowNs);
      } else if ((al_eq(tag, sym("stop")) && pairp(rest1))) {
        supKillAll(reverse(children));
        {
          const replyTo = head(rest1);
          if (al_truthy(pidp(replyTo))) {
            send(replyTo, [sym("sup-stopped"), self()]);
          } else {
            supSendNotice(parent, sym("sup-stopped"), self());
          }
        }
        return sym("stopped");
      } else {
        return supLoop(parent, strategy, children, restartTs, maxRestarts, windowNs);
      }
    }
  }

  /**
   * Supervisor actor entry: enables trap-exit, precomputes the clamped restart window, spawns/links
   * children, notifies parent, and loops.
   */
  // local
  /** @caps (!io !actors !e) */
  function supEntry<I, R>(parent: Pid<SupNotice>, strategy: SupStrategy, childSpecs: readonly ChildSpec<I, R>[], maxRestarts: SupRestarts, maxSeconds: SupWindow): string {
    trapExit(true);
    const winSec = ((maxSeconds < 1n) ? 1n : ((maxSeconds > 1000000000n) ? 1000000000n : maxSeconds));
    const windowNs = al_wrap((winSec * 1000000000n));
    const children = supSpawnAll(childSpecs, null);
    supSendNotice(parent, sym("sup-ready"), self(), supChildSummary(children, null));
    return supLoop(parent, strategy, children, null, maxRestarts, windowNs);
  }

  /** Spawn the supervisor actor itself, which owns starting and restarting the given specs. */
  // local
  /** @caps (!io !actors !e) */
  function supStart<I, R>(parent: Pid<SupNotice>, strategy: SupStrategy, childSpecs: readonly ChildSpec<I, R>[], maxRestarts: SupRestarts, maxSeconds: SupWindow): Pid<SupCtl> {
    return spawn(
      (() => {
        return supEntry(parent, strategy, childSpecs, maxRestarts, maxSeconds);
      }),
      null
    );
  }

  /**
   * Verify that a dynamically supplied typed child spec is a ChildSpec built by acr-child-spec.
   * make-ChildSpec is module-private and acr-child-spec guards its start thunk as a function.
   */
  // local
  function supTypedSpecP<A>(spec0: A): boolean {
    const spec = ((0n === 1n) ? sym("spec") : spec0);
    return childspecP(spec);
  }

  /** Walk a typed child-spec list dynamically so malformed elements or dotted tails fail synchronously. */
  // local
  function supCheckTypedSpecsLoop<A>(specs0: A): boolean {
    const specs = ((0n === 1n) ? sym("specs") : specs0);
    if ((specs === null)) {
      return true;
    } else if ((!pairp(specs))) {
      throw new Error("supervisor: typed child specs must be a proper list");
    } else if (al_truthy(supTypedSpecP(head(specs)))) {
      return supCheckTypedSpecsLoop(tail(specs));
    } else {
      throw new Error("supervisor: typed child spec must be a ChildSpec created by acr-child-spec");
    }
  }

  /** Reject a malformed typed child-spec list in the caller before spawning the supervisor or children. */
  // local
  /** @caps !e */
  function supCheckTypedSpecs<I, R>(specs: readonly ChildSpec<I, R>[]): boolean {
    return supCheckTypedSpecsLoop(specs);
  }

  /**
   * Build a typed child spec for start-supervisor-typed from an id and a nullary entry thunk.
   * Taking !e here is what stops a pure caller from smuggling in an effectful child.
   */
  /** @caps !e */
  export function acrChildSpec<I, R>(id: I, start: (() => R)): ChildSpec<I, R> {
    return makeChildspec(id, start);
  }

  /**
   * Start a supervisor over typed child specs with an explicit sliding intensity window
   * (max-restarts in max-seconds). Every child start is checked through !e, so nothing here is dynamic.
   */
  /** @caps (!io !actors !e) */
  export function startSupervisorTypedOpts<I, R>(strategy: string, childSpecs: readonly ChildSpec<I, R>[], maxRestarts: bigint, maxSeconds: bigint): Pid<SupCtl> {
    supCheckIntensity(maxRestarts, maxSeconds);
    supCheckTypedSpecs(childSpecs);
    supCheckTypedIds(childSpecs, null);
    return supStart(self(), supCheckStrategy(strategy), childSpecs, maxRestarts, maxSeconds);
  }

  /** Start a supervisor over typed child specs with the default 60-second restart-intensity window. */
  /** @caps (!io !actors !e) */
  export function startSupervisorTyped<I, R>(strategy: string, childSpecs: readonly ChildSpec<I, R>[], maxRestarts: bigint): Pid<SupCtl> {
    return startSupervisorTypedOpts(strategy, childSpecs, maxRestarts, 60n);
  }

  /**
   * Child spec built from a legacy untyped (list id fn args) entry: its callable publishes no effects,
   * so only this adapter is instantiated at !dyn and pays for dynamic application.
   */
  export type LegacySpec<I, R> = ChildSpec<I, R>;

  /** Convert one validated legacy child spec into a ChildSpec whose thunk applies fn to args. */
  // local
  /** @caps !dyn */
  function legacyChildSpec<E, I, R>(spec0: E): LegacySpec<I, R> {
    const spec = nth(0n, [spec0, sym("spec")]);
    const cfn = nth(1n, spec);
    const cargs = nth(2n, spec);
    return makeChildspec(
      nth(0n, spec),
      (() => {
        return cfn(...cargs);
      })
    );
  }

  /** Convert a validated legacy child-spec list into typed specs, preserving declaration order. */
  // local
  /** @caps !dyn */
  function legacyChildSpecs<E, I, R>(specs: readonly E[], acc: readonly LegacySpec<I, R>[]): readonly LegacySpec<I, R>[] {
    if ((specs === null)) {
      return reverse(acc);
    } else {
      return legacyChildSpecs(tail(specs), cons(legacyChildSpec(head(specs)), acc));
    }
  }

  /**
   * Validate restart limits and the complete legacy child list in the caller, then start the supervisor on
   * typed specs.
   */
  // local
  /** @caps (!io !actors !dyn) */
  function supStartLegacy<E>(parent: Pid<SupNotice>, strategy: SupStrategy, childSpecs: readonly E[], maxRestarts: bigint, maxSeconds: bigint): Pid<SupCtl> {
    supCheckIntensity(maxRestarts, maxSeconds);
    supValidateSpecs(childSpecs, null);
    return supStart(parent, strategy, legacyChildSpecs(childSpecs, null), maxRestarts, maxSeconds);
  }

  /**
   * Start a supervisor actor with strategy ('one-for-one, 'one-for-all, or 'rest-for-one),
   * child-specs (list of (list id fn args)), and sliding intensity window (max-restarts in max-seconds).
   */
  /** @caps (!io !actors !dyn) */
  export function startSupervisorOpts<E>(strategy: string, childSpecs: readonly E[], maxRestarts: bigint, maxSeconds: bigint): Pid<SupCtl> {
    return supStartLegacy(self(), supCheckStrategy(strategy), childSpecs, maxRestarts, maxSeconds);
  }

  /**
   * Start a supervisor actor with a default 60-second sliding restart-intensity window.
   * Accepts (strategy specs max-restarts) or legacy (parent-pid specs max-restarts) as one-for-one.
   */
  /** @caps (!io !actors !dyn) */
  export function startSupervisor<S, E>(strategyOrParent: S, childSpecs: readonly E[], maxRestarts: bigint): Pid<SupCtl> {
    if (al_truthy(pidp(strategyOrParent))) {
      const parent = nth(0n, [strategyOrParent, sym("pid")]);
      return supStartLegacy(parent, sym("one-for-one"), childSpecs, maxRestarts, 60n);
    } else if (symbolp(strategyOrParent)) {
      return supStartLegacy(self(), supCheckStrategy(stringToSymbol(al_str(strategyOrParent))), childSpecs, maxRestarts, 60n);
    } else {
      throw new Error(("supervisor: expected strategy symbol or parent pid, got: " + al_str(strategyOrParent)));
    }
  }

}

