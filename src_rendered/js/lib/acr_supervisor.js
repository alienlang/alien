// [Alien pure view (js) | 23 fns, 0 structs | 15 effectful]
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
function al_len(v) { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

// module acr_supervisor

// export: link, unlink, trap-exit, exit-actor, start-supervisor, start-supervisor-opts

/**
 * Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_link) p).
 * Calls (self) so stock -O2 leaf inlining never eliminates the direct call site.
 */
// local
/** @param {Pid} p @caps (!actors) */
function acr_supervisor____acr_rt_link(p) {
  const _s = self();
  return al_eq(p, _s);
}

/** Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_unlink) p). */
// local
/** @param {Pid} p @caps (!actors) */
function acr_supervisor____acr_rt_unlink(p) {
  const _s = self();
  return al_eq(p, _s);
}

/** Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_trap_exit) flag). */
// local
/** @caps (!actors) */
function acr_supervisor____acr_rt_trap_exit(flag) {
  const _s = self();
  if (al_truthy(flag)) {
    return true;
  } else {
    return null;
  }
}

/** Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_exit_signal) p reason). */
// local
/** @param {Pid} p @caps (!actors) */
function acr_supervisor____acr_rt_exit_signal(p, reason) {
  const _s = self();
  if (al_eq(p, _s)) {
    return al_bool((!(reason === null)));
  } else {
    return true;
  }
}

/** Establish a bidirectional supervision link between the current actor and target pid p. */
/** @param {Pid} p @caps (!actors) */
function acr_supervisor__link(p) {
  return acr_supervisor____acr_rt_link(p);
}

/** Remove a bidirectional supervision link between the current actor and target pid p. */
/** @param {Pid} p @caps (!actors) */
function acr_supervisor__unlink(p) {
  return acr_supervisor____acr_rt_unlink(p);
}

/** Enable or disable exit trapping on the current actor, returning the previous boolean state. */
/** @caps (!actors) */
function acr_supervisor__trapExit(flag) {
  return acr_supervisor____acr_rt_trap_exit(flag);
}

/** Send an supervision exit signal with reason to target pid p. */
/** @param {Pid} p @caps (!actors) */
function acr_supervisor__exitActor(p, reason) {
  return acr_supervisor____acr_rt_exit_signal(p, reason);
}

/** Gate the child until its link is installed, even if its body exits immediately. */
// local
/** @caps (!actors !dyn) @returns {Pid} */
function acr_supervisor__supSpawnChild(fn, args) {
  const p = spawn(
    (() => {
      recv();
      return fn(...args);
    }),
    null
  );
  acr_supervisor__link(p);
  send(p, sym("start"));
  return p;
}

/** Spawn and link every child spec (list id fn args), returning list of (list pid id fn args). */
// local
/** @caps (!actors !dyn) */
function acr_supervisor__supSpawnAll(specs, acc) {
  if ((specs === null)) {
    return reverse(acc);
  } else {
    const sp = head(specs);
    const cid = nth(0n, sp);
    const cfn = nth(1n, sp);
    const cargs = nth(2n, sp);
    const cpid = acr_supervisor__supSpawnChild(cfn, cargs);
    return acr_supervisor__supSpawnAll(tail(specs), cons([cpid, cid, cfn, cargs], acc));
  }
}

/** Collect (list id pid) pairs for all currently supervised children. */
// local
function acr_supervisor__supChildSummary(children, acc) {
  if ((children === null)) {
    return reverse(acc);
  } else {
    const e = head(children);
    return acr_supervisor__supChildSummary(tail(children), cons([nth(1n, e), nth(0n, e)], acc));
  }
}

/** Look up a child entry (list pid id fn args) by pid, or return nil. */
// local
function acr_supervisor__supFindChild(children, targetPid) {
  if ((children === null)) {
    return null;
  } else if (al_equal(nth(0n, head(children)), targetPid)) {
    return head(children);
  } else {
    return acr_supervisor__supFindChild(tail(children), targetPid);
  }
}

/** Remove the child entry matching dead-pid from children. */
// local
function acr_supervisor__supRemoveChild(children, deadPid, acc) {
  if ((children === null)) {
    return reverse(acc);
  } else {
    const e = head(children);
    if (al_equal(nth(0n, e), deadPid)) {
      return acr_supervisor__supRemoveChild(tail(children), deadPid, acc);
    } else {
      return acr_supervisor__supRemoveChild(tail(children), deadPid, cons(e, acc));
    }
  }
}

/** Replace the pid of the child entry matching dead-pid with new-pid. */
// local
function acr_supervisor__supReplaceChild(children, deadPid, newPid, acc) {
  if ((children === null)) {
    return reverse(acc);
  } else {
    const e = head(children);
    if (al_equal(nth(0n, e), deadPid)) {
      return acr_supervisor__supReplaceChild(tail(children), deadPid, newPid, cons([newPid, nth(1n, e), nth(2n, e), nth(3n, e)], acc));
    } else {
      return acr_supervisor__supReplaceChild(tail(children), deadPid, newPid, cons(e, acc));
    }
  }
}

/** Unlink and forcefully terminate all remaining supervised children. */
// local
/** @caps (!actors) */
function acr_supervisor__supKillAll(children) {
  if ((children === null)) {
    return true;
  } else {
    const cpid = nth(0n, head(children));
    acr_supervisor__unlink(cpid);
    acr_supervisor__exitActor(cpid, sym("kill"));
    return acr_supervisor__supKillAll(tail(children));
  }
}

/** Convert a list of running child entries (list pid id fn args) back into child specs (list id fn args). */
// local
function acr_supervisor__supEntriesToSpecs(children, acc) {
  if ((children === null)) {
    return reverse(acc);
  } else {
    const e = head(children);
    return acr_supervisor__supEntriesToSpecs(tail(children), cons([nth(1n, e), nth(2n, e), nth(3n, e)], acc));
  }
}

/** Split children around target-pid into (list prefix entry suffix) preserving spec order, or nil if absent. */
// local
function acr_supervisor__supSplitAt(children, targetPid, prefixRev) {
  if ((children === null)) {
    return null;
  } else if (al_equal(nth(0n, head(children)), targetPid)) {
    return [reverse(prefixRev), head(children), tail(children)];
  } else {
    return acr_supervisor__supSplitAt(tail(children), targetPid, cons(head(children), prefixRev));
  }
}

/** Prune restart timestamps strictly older than cutoff (now - window_ns). */
// local
function acr_supervisor__supPruneTs(tsList, cutoff, acc) {
  if ((tsList === null)) {
    return reverse(acc);
  } else {
    const t0 = head(tsList);
    if ((t0 >= cutoff)) {
      return acr_supervisor__supPruneTs(tail(tsList), cutoff, cons(t0, acc));
    } else {
      return acr_supervisor__supPruneTs(tail(tsList), cutoff, acc);
    }
  }
}

/** Validate supervision restart strategy symbol, aborting on unsupported strategy names. */
// local
function acr_supervisor__supCheckStrategy(strategy) {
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
/** @param {Pid} parent @param {bigint} maxRestarts @param {bigint} maxSeconds @caps (!io !actors !dyn) */
function acr_supervisor__supLoop(parent, strategy, children, restartTs, maxRestarts, maxSeconds) {
  const msg = recv();
  if (al_eq(msg, sym("stop"))) {
    acr_supervisor__supKillAll(reverse(children));
    send(parent, [sym("sup-stopped"), self()]);
    return sym("stopped");
  } else if ((pairp(msg) && al_eq(head(msg), sym("which-children")) && pairp(tail(msg)))) {
    send(nth(1n, msg), [sym("children"), acr_supervisor__supChildSummary(children, null)]);
    return acr_supervisor__supLoop(parent, strategy, children, restartTs, maxRestarts, maxSeconds);
  } else if ((pairp(msg) && al_eq(head(msg), sym("exit")) && pairp(tail(msg)) && pairp(tail(tail(msg))))) {
    const deadPid = nth(1n, msg);
    const reason = nth(2n, msg);
    const entry = acr_supervisor__supFindChild(children, deadPid);
    if ((entry === null)) {
      return acr_supervisor__supLoop(parent, strategy, children, restartTs, maxRestarts, maxSeconds);
    } else if (al_eq(reason, sym("normal"))) {
      send(parent, [sym("child-done"), nth(1n, entry), deadPid]);
      return acr_supervisor__supLoop(parent, strategy, acr_supervisor__supRemoveChild(children, deadPid, null), restartTs, maxRestarts, maxSeconds);
    } else {
      const now = sysTimeNs();
      const winSec = ((maxSeconds < 1n) ? 1n : ((maxSeconds > 1000000000n) ? 1000000000n : maxSeconds));
      const windowNs = (winSec * 1000000000n);
      const cutoff = (now - windowNs);
      const recent = cons(now, acr_supervisor__supPruneTs(restartTs, cutoff, null));
      const recentCount = al_len(recent);
      const cid = nth(1n, entry);
      if ((recentCount > maxRestarts)) {
        acr_supervisor__supKillAll(reverse(acr_supervisor__supRemoveChild(children, deadPid, null)));
        send(parent, [sym("sup-max-restarts"), cid, deadPid, al_wrap((recentCount - 1n))]);
        return sym("max-restarts");
      } else if (al_eq(strategy, sym("one-for-all"))) {
        const others = acr_supervisor__supRemoveChild(children, deadPid, null);
        const _kill = acr_supervisor__supKillAll(reverse(others));
        const allSpecs = acr_supervisor__supEntriesToSpecs(children, null);
        const nextChildren = acr_supervisor__supSpawnAll(allSpecs, null);
        send(
          parent,
          [
            sym("children-restarted"),
            strategy,
            cid,
            deadPid,
            acr_supervisor__supChildSummary(nextChildren, null),
            recentCount
          ]
        );
        return acr_supervisor__supLoop(parent, strategy, nextChildren, recent, maxRestarts, maxSeconds);
      } else if (al_eq(strategy, sym("rest-for-one"))) {
        const sp = acr_supervisor__supSplitAt(children, deadPid, null);
        const prefix = nth(0n, sp);
        const crashed = nth(1n, sp);
        const suffix = nth(2n, sp);
        const _kill = acr_supervisor__supKillAll(reverse(suffix));
        const restSpecs = acr_supervisor__supEntriesToSpecs(cons(crashed, suffix), null);
        const restarted = acr_supervisor__supSpawnAll(restSpecs, null);
        const nextChildren = append(prefix, restarted);
        send(
          parent,
          [
            sym("children-restarted"),
            strategy,
            cid,
            deadPid,
            acr_supervisor__supChildSummary(nextChildren, null),
            recentCount
          ]
        );
        return acr_supervisor__supLoop(parent, strategy, nextChildren, recent, maxRestarts, maxSeconds);
      } else {
        const cfn = nth(2n, entry);
        const cargs = nth(3n, entry);
        const newPid = acr_supervisor__supSpawnChild(cfn, cargs);
        const nextChildren = acr_supervisor__supReplaceChild(children, deadPid, newPid, null);
        send(parent, [sym("child-restarted"), cid, deadPid, newPid, recentCount]);
        return acr_supervisor__supLoop(parent, strategy, nextChildren, recent, maxRestarts, maxSeconds);
      }
    }
  } else {
    return acr_supervisor__supLoop(parent, strategy, children, restartTs, maxRestarts, maxSeconds);
  }
}

/** Supervisor actor entry: enables trap-exit, spawns/links children, notifies parent, and loops. */
// local
/** @param {Pid} parent @param {bigint} maxRestarts @param {bigint} maxSeconds @caps (!io !actors !dyn) */
function acr_supervisor__supEntry(parent, strategy, childSpecs, maxRestarts, maxSeconds) {
  acr_supervisor__trapExit(true);
  const children = acr_supervisor__supSpawnAll(childSpecs, null);
  send(parent, [sym("sup-ready"), self(), acr_supervisor__supChildSummary(children, null)]);
  return acr_supervisor__supLoop(parent, strategy, children, null, maxRestarts, maxSeconds);
}

/**
 * Start a supervisor actor with strategy ('one-for-one, 'one-for-all, or 'rest-for-one),
 * child-specs (list of (list id fn args)), and sliding intensity window (max-restarts in max-seconds).
 */
/** @param {bigint} maxRestarts @param {bigint} maxSeconds @caps (!io !actors !dyn) */
function acr_supervisor__startSupervisorOpts(strategy, childSpecs, maxRestarts, maxSeconds) {
  const strat = acr_supervisor__supCheckStrategy(strategy);
  const parent = self();
  return spawn(
    (() => {
      return acr_supervisor__supEntry(parent, strat, childSpecs, maxRestarts, maxSeconds);
    }),
    null
  );
}

/**
 * Start a supervisor actor with a default 60-second sliding restart-intensity window.
 * Accepts (strategy specs max-restarts) or legacy (parent-pid specs max-restarts) as one-for-one.
 */
/** @param {bigint} maxRestarts @caps (!io !actors !dyn) */
function acr_supervisor__startSupervisor(strategyOrParent, childSpecs, maxRestarts) {
  if (al_truthy(pidp(strategyOrParent))) {
    return spawn(
      (() => {
        return acr_supervisor__supEntry(strategyOrParent, sym("one-for-one"), childSpecs, maxRestarts, 60n);
      }),
      null
    );
  } else {
    return acr_supervisor__startSupervisorOpts(strategyOrParent, childSpecs, maxRestarts, 60n);
  }
}

