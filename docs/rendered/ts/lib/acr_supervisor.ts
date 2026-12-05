// [Alien pure view (ts) | 36 fns, 1 structs | 26 effectful]
// effects: spawn=2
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
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

export namespace acr_supervisor {
  // export: link, unlink, trap-exit, exit-actor, start-supervisor, start-supervisor-opts, acr-child-spec, start-supervisor-typed, start-supervisor-typed-opts, childspec, suppid, supnotice, supctl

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

  /** Split result around a crashed child: #(prefix-entries crashed-entry suffix-entries). */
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

  /** A child spec is exactly three fields, with a callable and proper argument list. */
  // local
  function supChildSpecP<A>(spec0: A): boolean {
    const spec = ((0n === 1n) ? sym("spec") : spec0);
    const __xar_m = spec;
    if ((isPair(__xar_m) && true && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
      const fn = head(tail(__xar_m));
      const args = head(tail(tail(__xar_m)));
      return (al_truthy(functionp(fn)) ? supProperListP(args) : null);
    }
    return null;
  }

  /** Reject a malformed child spec before starting the supervisor or any of its children. */
  // local
  function supCheckChildSpecs<E>(specs: readonly E[]): boolean {
    if ((specs === null)) {
      return true;
    } else if (al_truthy(supChildSpecP(head(specs)))) {
      return supCheckChildSpecs(tail(specs));
    } else {
      throw new Error("supervisor: child spec must be (list id fn args)");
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

  /** Look up a child entry by pid, or return nil. */
  // local
  /** @caps !e */
  function supFindChild<I, R>(children: readonly ChildEntry<I, R>[], targetPid: SupPid): ChildEntry<I, R> | null {
    if ((children === null)) {
      return null;
    } else if (al_equal(al_at(head(children), 0n), targetPid)) {
      return head(children);
    } else {
      return supFindChild(tail(children), targetPid);
    }
  }

  /** Remove the child entry matching dead-pid from children. */
  // local
  /** @caps !e */
  function supRemoveChild<I, R>(children: readonly ChildEntry<I, R>[], deadPid: SupPid, acc: readonly ChildEntry<I, R>[]): readonly ChildEntry<I, R>[] {
    if ((children === null)) {
      return reverse(acc);
    } else {
      const ent = head(children);
      if (al_equal(al_at(ent, 0n), deadPid)) {
        return supRemoveChild(tail(children), deadPid, acc);
      } else {
        return supRemoveChild(tail(children), deadPid, cons(ent, acc));
      }
    }
  }

  /** Replace the pid of the child entry matching dead-pid with new-pid. */
  // local
  /** @caps !e */
  function supReplaceChild<I, R>(children: readonly ChildEntry<I, R>[], deadPid: SupPid, newPid: SupPid, acc: readonly ChildEntry<I, R>[]): readonly ChildEntry<I, R>[] {
    if ((children === null)) {
      return reverse(acc);
    } else {
      const ent = head(children);
      if (al_equal(al_at(ent, 0n), deadPid)) {
        return supReplaceChild(tail(children), deadPid, newPid, cons([newPid, al_at(ent, 1n), al_at(ent, 2n)], acc));
      } else {
        return supReplaceChild(tail(children), deadPid, newPid, cons(ent, acc));
      }
    }
  }

  /** Monitor, unlink, and send untrappable 'kill to every child in children order before awaiting exits. */
  // local
  /** @caps !actors */
  function supSendKills<I, R>(children: readonly ChildEntry<I, R>[]): boolean {
    if ((children === null)) {
      return true;
    } else {
      const cpid = al_at(head(children), 0n);
      monitor(cpid);
      unlink(cpid);
      exitActor(cpid, sym("kill"));
      return supSendKills(tail(children));
    }
  }

  /** Block until a 'down notice arrives for cpid, re-sending 'kill every 5s until it terminates. */
  // local
  /** @caps !actors */
  function supAwaitDown(cpid: SupPid): boolean {
    const done = (() => {
      const __xar_msg = recvTimeout(5000n); // recv-match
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
      return true;
    } else {
      exitActor(cpid, sym("kill"));
      return supAwaitDown(cpid);
    }
  }

  /** Wait for every child in children to deliver its 'down notice. */
  // local
  /** @caps !actors */
  function supAwaitAll<I, R>(children: readonly ChildEntry<I, R>[]): boolean {
    if ((children === null)) {
      return true;
    } else {
      supAwaitDown(al_at(head(children), 0n));
      return supAwaitAll(tail(children));
    }
  }

  /**
   * Monitor, unlink, and send untrappable 'kill to all children first, then await every 'down
   * notice so old children are dead before replacements spawn or stop confirmation is sent.
   */
  // local
  /** @caps !actors */
  function supKillAll<I, R>(children: readonly ChildEntry<I, R>[]): boolean {
    supSendKills(children);
    return supAwaitAll(children);
  }

  /** Split children around target-pid into #(prefix entry suffix) preserving spec order, or nil if absent. */
  // local
  /** @caps !e */
  function supSplitAt<I, R>(children: readonly ChildEntry<I, R>[], targetPid: SupPid, prefixRev: readonly ChildEntry<I, R>[]): ChildSplit<I, R> | null {
    if ((children === null)) {
      return null;
    } else if (al_equal(al_at(head(children), 0n), targetPid)) {
      return [reverse(prefixRev), head(children), tail(children)];
    } else {
      return supSplitAt(tail(children), targetPid, cons(head(children), prefixRev));
    }
  }

  /** Prune restart timestamps strictly older than cutoff (now - window_ns). */
  // local
  function supPruneTs(tsList: readonly bigint[], cutoff: bigint, acc: readonly bigint[]): readonly bigint[] {
    if ((tsList === null)) {
      return reverse(acc);
    } else {
      const t0 = head(tsList);
      if ((t0 >= cutoff)) {
        return supPruneTs(tail(tsList), cutoff, cons(t0, acc));
      } else {
        return supPruneTs(tail(tsList), cutoff, acc);
      }
    }
  }

  /** Validate supervision restart strategy symbol, aborting on unsupported strategy names. */
  // local
  function supCheckStrategy(strategy: string): string {
    if ((al_eq(strategy, sym("one-for-one")) ||
      al_eq(strategy, sym("one-for-all")) ||
      al_eq(strategy, sym("rest-for-one")))) {
      return strategy;
    } else {
      throw new Error(("supervisor: unsupported strategy: " + String(strategy)));
    }
  }

  /**
   * Main supervisor event loop supporting one-for-one, one-for-all, rest-for-one, and sliding restart intensity.
   * Parent notices are consed so every element checks against the typed SupNotice handle protocol.
   */
  // local
  /** @caps (!io !actors !e) */
  function supLoop<I, R>(parent: Pid<SupNotice>, strategy: string, children: readonly ChildEntry<I, R>[], restartTs: readonly bigint[], maxRestarts: bigint, maxSeconds: bigint): string {
    const msg = recv();
    if (al_eq(msg, sym("stop"))) {
      supKillAll(reverse(children));
      send(parent, cons(sym("sup-stopped"), cons(self(), null)));
      return sym("stopped");
    } else if ((pairp(msg) && al_eq(head(msg), sym("stop")) && pairp(tail(msg)))) {
      supKillAll(reverse(children));
      {
        const replyTo = nth(1n, msg);
        if (al_truthy(pidp(replyTo))) {
          send(replyTo, [sym("sup-stopped"), self()]);
        } else {
          send(parent, cons(sym("sup-stopped"), cons(self(), null)));
        }
      }
      return sym("stopped");
    } else if ((pairp(msg) && al_eq(head(msg), sym("which-children")) && pairp(tail(msg)))) {
      {
        const replyTo = nth(1n, msg);
        if (al_truthy(pidp(replyTo))) {
          send(replyTo, [sym("children"), supChildSummary(children, null)]);
        }
      }
      return supLoop(parent, strategy, children, restartTs, maxRestarts, maxSeconds);
    } else if ((pairp(msg) && al_eq(head(msg), sym("exit")) && pairp(tail(msg)) && pairp(tail(tail(msg))))) {
      const deadPid = nth(1n, msg);
      const reason = nth(2n, msg);
      const entry = (al_truthy(pidp(deadPid)) ? supFindChild(children, deadPid) : null);
      if ((al_truthy(pidp(deadPid)) && al_equal(deadPid, parent))) {
        supKillAll(reverse(children));
        if (al_eq(reason, sym("normal"))) {
          return sym("parent-exit");
        } else {
          throw new Error(("supervisor: parent exited: " + String(reason)));
        }
      } else if (((entry === null) || (!al_truthy(pidp(deadPid))))) {
        return supLoop(parent, strategy, children, restartTs, maxRestarts, maxSeconds);
      } else if (al_eq(reason, sym("normal"))) {
        send(parent, cons(sym("child-done"), cons(al_at(entry, 1n), cons(deadPid, null))));
        return supLoop(parent, strategy, supRemoveChild(children, deadPid, null), restartTs, maxRestarts, maxSeconds);
      } else {
        const now = sysTimeNs();
        const winSec = ((maxSeconds < 1n) ? 1n : ((maxSeconds > 1000000000n) ? 1000000000n : maxSeconds));
        const windowNs = (winSec * 1000000000n);
        const cutoff = (now - windowNs);
        const recent = cons(now, supPruneTs(restartTs, cutoff, null));
        const recentCount = al_len(recent);
        const cid = al_at(entry, 1n);
        if ((recentCount > maxRestarts)) {
          supKillAll(reverse(supRemoveChild(children, deadPid, null)));
          send(
            parent,
            cons(sym("sup-max-restarts"), cons(cid, cons(deadPid, cons(al_wrap((recentCount - 1n)), null))))
          );
          return sym("max-restarts");
        } else if (al_eq(strategy, sym("one-for-all"))) {
          const others = supRemoveChild(children, deadPid, null);
          const _kill = supKillAll(reverse(others));
          const nextChildren = supRespawnAll(children, null);
          send(
            parent,
            cons(
              sym("children-restarted"),
              cons(
                strategy,
                cons(cid, cons(deadPid, cons(supChildSummary(nextChildren, null), cons(recentCount, null))))
              )
            )
          );
          return supLoop(parent, strategy, nextChildren, recent, maxRestarts, maxSeconds);
        } else if (al_eq(strategy, sym("rest-for-one"))) {
          const sp = supSplitAt(children, deadPid, null);
          if ((sp === null)) {
            return supLoop(parent, strategy, children, recent, maxRestarts, maxSeconds);
          } else {
            const prefix = al_at(sp, 0n);
            const crashed = al_at(sp, 1n);
            const suffix = al_at(sp, 2n);
            const _kill = supKillAll(reverse(suffix));
            const restarted = supRespawnAll(cons(crashed, suffix), null);
            const nextChildren = append(prefix, restarted);
            send(
              parent,
              cons(
                sym("children-restarted"),
                cons(
                  strategy,
                  cons(cid, cons(deadPid, cons(supChildSummary(nextChildren, null), cons(recentCount, null))))
                )
              )
            );
            return supLoop(parent, strategy, nextChildren, recent, maxRestarts, maxSeconds);
          }
        } else {
          const sp = al_at(entry, 2n);
          const newPid = supSpawnChild(sp);
          const nextChildren = supReplaceChild(children, deadPid, newPid, null);
          send(
            parent,
            cons(sym("child-restarted"), cons(cid, cons(deadPid, cons(newPid, cons(recentCount, null)))))
          );
          return supLoop(parent, strategy, nextChildren, recent, maxRestarts, maxSeconds);
        }
      }
    } else {
      return supLoop(parent, strategy, children, restartTs, maxRestarts, maxSeconds);
    }
  }

  /** Supervisor actor entry: enables trap-exit, spawns/links children, notifies parent, and loops. */
  // local
  /** @caps (!io !actors !e) */
  function supEntry<I, R>(parent: Pid<SupNotice>, strategy: string, childSpecs: readonly ChildSpec<I, R>[], maxRestarts: bigint, maxSeconds: bigint): string {
    trapExit(true);
    const children = supSpawnAll(childSpecs, null);
    send(parent, cons(sym("sup-ready"), cons(self(), cons(supChildSummary(children, null), null))));
    return supLoop(parent, strategy, children, null, maxRestarts, maxSeconds);
  }

  /** Spawn the supervisor actor itself, which owns starting and restarting the given specs. */
  // local
  /** @caps (!io !actors !e) */
  function supStart<I, R>(parent: Pid<SupNotice>, strategy: string, childSpecs: readonly ChildSpec<I, R>[], maxRestarts: bigint, maxSeconds: bigint): Pid<SupCtl> {
    return spawn(
      (() => {
        return supEntry(parent, strategy, childSpecs, maxRestarts, maxSeconds);
      }),
      null
    );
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

  /** Validate the complete legacy child list in the caller, then start the supervisor on typed specs. */
  // local
  /** @caps (!io !actors !dyn) */
  function supStartLegacy<E>(parent: Pid<SupNotice>, strategy: string, childSpecs: readonly E[], maxRestarts: bigint, maxSeconds: bigint): Pid<SupCtl> {
    supCheckChildSpecs(childSpecs);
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
      return supStartLegacy(self(), supCheckStrategy(stringToSymbol(String(strategyOrParent))), childSpecs, maxRestarts, 60n);
    } else {
      throw new Error(("supervisor: expected strategy symbol or parent pid, got: " + String(strategyOrParent)));
    }
  }

}

