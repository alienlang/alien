// [Alien pure view (ts) | 23 fns, 0 structs | 15 effectful]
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
function al_len(v: any): any { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

export namespace acr_supervisor {
  // export: link, unlink, trap-exit, exit-actor, start-supervisor, start-supervisor-opts

  /**
   * Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_link) p).
   * Calls (self) so stock -O2 leaf inlining never eliminates the direct call site.
   */
  // local
  /** @caps (!actors) */
  function __acr_rt_link(p: Pid): unknown {
    const _s = self();
    return al_eq(p, _s);
  }

  /** Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_unlink) p). */
  // local
  /** @caps (!actors) */
  function __acr_rt_unlink(p: Pid): unknown {
    const _s = self();
    return al_eq(p, _s);
  }

  /** Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_trap_exit) flag). */
  // local
  /** @caps (!actors) */
  function __acr_rt_trap_exit(flag: unknown): unknown {
    const _s = self();
    if (al_truthy(flag)) {
      return true;
    } else {
      return null;
    }
  }

  /** Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_exit_signal) p reason). */
  // local
  /** @caps (!actors) */
  function __acr_rt_exit_signal(p: Pid, reason: unknown): unknown {
    const _s = self();
    if (al_eq(p, _s)) {
      return al_bool((!(reason === null)));
    } else {
      return true;
    }
  }

  /** Establish a bidirectional supervision link between the current actor and target pid p. */
  /** @caps (!actors) */
  export function link(p: Pid): unknown {
    return __acr_rt_link(p);
  }

  /** Remove a bidirectional supervision link between the current actor and target pid p. */
  /** @caps (!actors) */
  export function unlink(p: Pid): unknown {
    return __acr_rt_unlink(p);
  }

  /** Enable or disable exit trapping on the current actor, returning the previous boolean state. */
  /** @caps (!actors) */
  export function trapExit(flag: unknown): unknown {
    return __acr_rt_trap_exit(flag);
  }

  /** Send an supervision exit signal with reason to target pid p. */
  /** @caps (!actors) */
  export function exitActor(p: Pid, reason: unknown): unknown {
    return __acr_rt_exit_signal(p, reason);
  }

  /** Gate the child until its link is installed, even if its body exits immediately. */
  // local
  /** @caps (!actors !dyn) */
  function supSpawnChild(fn: unknown, args: unknown): Pid {
    const p = spawn(
      (() => {
        recv();
        return fn(...args);
      }),
      null
    );
    link(p);
    send(p, sym("start"));
    return p;
  }

  /** Spawn and link every child spec (list id fn args), returning list of (list pid id fn args). */
  // local
  /** @caps (!actors !dyn) */
  function supSpawnAll(specs: unknown, acc: unknown): unknown {
    if ((specs === null)) {
      return reverse(acc);
    } else {
      const sp = head(specs);
      const cid = nth(0n, sp);
      const cfn = nth(1n, sp);
      const cargs = nth(2n, sp);
      const cpid = supSpawnChild(cfn, cargs);
      return supSpawnAll(tail(specs), cons([cpid, cid, cfn, cargs], acc));
    }
  }

  /** Collect (list id pid) pairs for all currently supervised children. */
  // local
  function supChildSummary(children: unknown, acc: unknown): unknown {
    if ((children === null)) {
      return reverse(acc);
    } else {
      const e = head(children);
      return supChildSummary(tail(children), cons([nth(1n, e), nth(0n, e)], acc));
    }
  }

  /** Look up a child entry (list pid id fn args) by pid, or return nil. */
  // local
  function supFindChild(children: unknown, targetPid: unknown): unknown {
    if ((children === null)) {
      return null;
    } else if (al_equal(nth(0n, head(children)), targetPid)) {
      return head(children);
    } else {
      return supFindChild(tail(children), targetPid);
    }
  }

  /** Remove the child entry matching dead-pid from children. */
  // local
  function supRemoveChild(children: unknown, deadPid: unknown, acc: unknown): unknown {
    if ((children === null)) {
      return reverse(acc);
    } else {
      const e = head(children);
      if (al_equal(nth(0n, e), deadPid)) {
        return supRemoveChild(tail(children), deadPid, acc);
      } else {
        return supRemoveChild(tail(children), deadPid, cons(e, acc));
      }
    }
  }

  /** Replace the pid of the child entry matching dead-pid with new-pid. */
  // local
  function supReplaceChild(children: unknown, deadPid: unknown, newPid: unknown, acc: unknown): unknown {
    if ((children === null)) {
      return reverse(acc);
    } else {
      const e = head(children);
      if (al_equal(nth(0n, e), deadPid)) {
        return supReplaceChild(tail(children), deadPid, newPid, cons([newPid, nth(1n, e), nth(2n, e), nth(3n, e)], acc));
      } else {
        return supReplaceChild(tail(children), deadPid, newPid, cons(e, acc));
      }
    }
  }

  /** Unlink and forcefully terminate all remaining supervised children. */
  // local
  /** @caps (!actors) */
  function supKillAll(children: unknown): unknown {
    if ((children === null)) {
      return true;
    } else {
      const cpid = nth(0n, head(children));
      unlink(cpid);
      exitActor(cpid, sym("kill"));
      return supKillAll(tail(children));
    }
  }

  /** Convert a list of running child entries (list pid id fn args) back into child specs (list id fn args). */
  // local
  function supEntriesToSpecs(children: unknown, acc: unknown): unknown {
    if ((children === null)) {
      return reverse(acc);
    } else {
      const e = head(children);
      return supEntriesToSpecs(tail(children), cons([nth(1n, e), nth(2n, e), nth(3n, e)], acc));
    }
  }

  /** Split children around target-pid into (list prefix entry suffix) preserving spec order, or nil if absent. */
  // local
  function supSplitAt(children: unknown, targetPid: unknown, prefixRev: unknown): unknown {
    if ((children === null)) {
      return null;
    } else if (al_equal(nth(0n, head(children)), targetPid)) {
      return [reverse(prefixRev), head(children), tail(children)];
    } else {
      return supSplitAt(tail(children), targetPid, cons(head(children), prefixRev));
    }
  }

  /** Prune restart timestamps strictly older than cutoff (now - window_ns). */
  // local
  function supPruneTs(tsList: unknown, cutoff: unknown, acc: unknown): unknown {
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
  function supCheckStrategy(strategy: unknown): unknown {
    if ((al_eq(strategy, sym("one-for-one")) ||
      al_eq(strategy, sym("one-for-all")) ||
      al_eq(strategy, sym("rest-for-one")))) {
      return strategy;
    } else {
      throw new Error(("supervisor: unsupported strategy: " + String(strategy)));
    }
  }

  /** Main supervisor event loop supporting one-for-one, one-for-all, rest-for-one, and sliding restart intensity. */
  // local
  /** @caps (!io !actors !dyn) */
  function supLoop(parent: Pid, strategy: unknown, children: unknown, restartTs: unknown, maxRestarts: bigint, maxSeconds: bigint): unknown {
    const msg = recv();
    if (al_eq(msg, sym("stop"))) {
      supKillAll(reverse(children));
      send(parent, [sym("sup-stopped"), self()]);
      return sym("stopped");
    } else if ((pairp(msg) && al_eq(head(msg), sym("which-children")) && pairp(tail(msg)))) {
      send(nth(1n, msg), [sym("children"), supChildSummary(children, null)]);
      return supLoop(parent, strategy, children, restartTs, maxRestarts, maxSeconds);
    } else if ((pairp(msg) && al_eq(head(msg), sym("exit")) && pairp(tail(msg)) && pairp(tail(tail(msg))))) {
      const deadPid = nth(1n, msg);
      const reason = nth(2n, msg);
      const entry = supFindChild(children, deadPid);
      if ((entry === null)) {
        return supLoop(parent, strategy, children, restartTs, maxRestarts, maxSeconds);
      } else if (al_eq(reason, sym("normal"))) {
        send(parent, [sym("child-done"), nth(1n, entry), deadPid]);
        return supLoop(parent, strategy, supRemoveChild(children, deadPid, null), restartTs, maxRestarts, maxSeconds);
      } else {
        const now = sysTimeNs();
        const winSec = ((maxSeconds < 1n) ? 1n : ((maxSeconds > 1000000000n) ? 1000000000n : maxSeconds));
        const windowNs = (winSec * 1000000000n);
        const cutoff = (now - windowNs);
        const recent = cons(now, supPruneTs(restartTs, cutoff, null));
        const recentCount = al_len(recent);
        const cid = nth(1n, entry);
        if ((recentCount > maxRestarts)) {
          supKillAll(reverse(supRemoveChild(children, deadPid, null)));
          send(parent, [sym("sup-max-restarts"), cid, deadPid, al_wrap((recentCount - 1n))]);
          return sym("max-restarts");
        } else if (al_eq(strategy, sym("one-for-all"))) {
          const others = supRemoveChild(children, deadPid, null);
          const _kill = supKillAll(reverse(others));
          const allSpecs = supEntriesToSpecs(children, null);
          const nextChildren = supSpawnAll(allSpecs, null);
          send(
            parent,
            [
              sym("children-restarted"),
              strategy,
              cid,
              deadPid,
              supChildSummary(nextChildren, null),
              recentCount
            ]
          );
          return supLoop(parent, strategy, nextChildren, recent, maxRestarts, maxSeconds);
        } else if (al_eq(strategy, sym("rest-for-one"))) {
          const sp = supSplitAt(children, deadPid, null);
          const prefix = nth(0n, sp);
          const crashed = nth(1n, sp);
          const suffix = nth(2n, sp);
          const _kill = supKillAll(reverse(suffix));
          const restSpecs = supEntriesToSpecs(cons(crashed, suffix), null);
          const restarted = supSpawnAll(restSpecs, null);
          const nextChildren = append(prefix, restarted);
          send(
            parent,
            [
              sym("children-restarted"),
              strategy,
              cid,
              deadPid,
              supChildSummary(nextChildren, null),
              recentCount
            ]
          );
          return supLoop(parent, strategy, nextChildren, recent, maxRestarts, maxSeconds);
        } else {
          const cfn = nth(2n, entry);
          const cargs = nth(3n, entry);
          const newPid = supSpawnChild(cfn, cargs);
          const nextChildren = supReplaceChild(children, deadPid, newPid, null);
          send(parent, [sym("child-restarted"), cid, deadPid, newPid, recentCount]);
          return supLoop(parent, strategy, nextChildren, recent, maxRestarts, maxSeconds);
        }
      }
    } else {
      return supLoop(parent, strategy, children, restartTs, maxRestarts, maxSeconds);
    }
  }

  /** Supervisor actor entry: enables trap-exit, spawns/links children, notifies parent, and loops. */
  // local
  /** @caps (!io !actors !dyn) */
  function supEntry(parent: Pid, strategy: unknown, childSpecs: unknown, maxRestarts: bigint, maxSeconds: bigint): unknown {
    trapExit(true);
    const children = supSpawnAll(childSpecs, null);
    send(parent, [sym("sup-ready"), self(), supChildSummary(children, null)]);
    return supLoop(parent, strategy, children, null, maxRestarts, maxSeconds);
  }

  /**
   * Start a supervisor actor with strategy ('one-for-one, 'one-for-all, or 'rest-for-one),
   * child-specs (list of (list id fn args)), and sliding intensity window (max-restarts in max-seconds).
   */
  /** @caps (!io !actors !dyn) */
  export function startSupervisorOpts(strategy: unknown, childSpecs: unknown, maxRestarts: bigint, maxSeconds: bigint): unknown {
    const strat = supCheckStrategy(strategy);
    const parent = self();
    return spawn(
      (() => {
        return supEntry(parent, strat, childSpecs, maxRestarts, maxSeconds);
      }),
      null
    );
  }

  /**
   * Start a supervisor actor with a default 60-second sliding restart-intensity window.
   * Accepts (strategy specs max-restarts) or legacy (parent-pid specs max-restarts) as one-for-one.
   */
  /** @caps (!io !actors !dyn) */
  export function startSupervisor(strategyOrParent: unknown, childSpecs: unknown, maxRestarts: bigint): unknown {
    if (al_truthy(pidp(strategyOrParent))) {
      return spawn(
        (() => {
          return supEntry(strategyOrParent, sym("one-for-one"), childSpecs, maxRestarts, 60n);
        }),
        null
      );
    } else {
      return startSupervisorOpts(strategyOrParent, childSpecs, maxRestarts, 60n);
    }
  }

}

