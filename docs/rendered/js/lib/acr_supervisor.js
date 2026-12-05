// [Alien pure view (js) | 36 fns, 1 structs | 26 effectful]
// effects: spawn=2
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
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

// module acr_supervisor

// export: link, unlink, trap-exit, exit-actor, start-supervisor, start-supervisor-opts, acr-child-spec, start-supervisor-typed, start-supervisor-typed-opts, childspec, suppid, supnotice, supctl

/**
 * Supervised child handle: the supervisor itself only ever sends the 'start gate symbol to a child
 * (links, monitors, and exit signals carry no mailbox message), so children are (pid sym) handles.
 */
/** @typedef {Pid<string>} AcrSupervisor__SupPid */

/**
 * Child id as carried in specs, notices, and summaries: the symbol of the documented
 * (list id fn args) child-spec convention (ids of other types still flow through the gradual lookup).
 */
/** @typedef {string} AcrSupervisor__ChildId */

/**
 * Statically typed supervised child: an id plus the nullary entry thunk the supervisor starts and
 * restarts. The !e parameter publishes that thunk's capabilities, so starting it needs no dynamic call.
 */
/** @template I, R */
class AcrSupervisor__ChildSpec {
  constructor(id, start) {
    this.id = id;
    this.start = start;
    Object.freeze(this);
  }
}

/** Running supervised child record carrying live pid, child id, and the spec that (re)starts it. */
/** @template I, R @typedef {[AcrSupervisor__SupPid, AcrSupervisor__ChildId, AcrSupervisor__ChildSpec<I, R>]} AcrSupervisor__ChildEntry */

/** Child summary pair (list id pid) sent in sup-ready, children, and children-restarted notices. */
/** @typedef {[AcrSupervisor__ChildId, readonly AcrSupervisor__SupPid[]]} AcrSupervisor__ChildSummaryItem */

/** Split result around a crashed child: #(prefix-entries crashed-entry suffix-entries). */
/** @template I, R @typedef {[readonly AcrSupervisor__ChildEntry<I, R>[], AcrSupervisor__ChildEntry<I, R>, readonly AcrSupervisor__ChildEntry<I, R>[]]} AcrSupervisor__ChildSplit */

/**
 * Parent notice protocol: the (list tag ...) notices a supervisor sends to the actor that started it
 * (sup-ready, children, child-done, child-restarted, children-restarted, sup-max-restarts, sup-stopped),
 * whose elements are tags and ids, pids, restart counts, and child summaries.
 */
/** @typedef {readonly (string | bigint | AcrSupervisor__SupPid | readonly AcrSupervisor__ChildSummaryItem[])[]} AcrSupervisor__SupNotice */

/**
 * Supervisor control protocol: bare 'stop or list-shaped requests ((list 'stop reply-to),
 * (list 'which-children reply-to)) carrying a (pid SupNotice) reply handle.
 */
/** @typedef {(string | readonly (string | Pid<AcrSupervisor__SupNotice>)[])} AcrSupervisor__SupCtl */

/**
 * Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_link) p).
 * Calls (self) so stock -O2 leaf inlining never eliminates the direct call site.
 */
// local
/** @template M @param {Pid<M>} p @caps !actors @returns {boolean} */
function acr_supervisor____acr_rt_link(p) {
  const _s = self();
  return al_eq(p, _s);
}

/** Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_unlink) p). */
// local
/** @template M @param {Pid<M>} p @caps !actors @returns {boolean} */
function acr_supervisor____acr_rt_unlink(p) {
  const _s = self();
  return al_eq(p, _s);
}

/** Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_trap_exit) flag). */
// local
/** @param {boolean} flag @caps !actors @returns {boolean} */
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
/** @template M, A @param {Pid<M>} p @param {A} reason @caps !actors @returns {boolean} */
function acr_supervisor____acr_rt_exit_signal(p, reason) {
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
/** @template M @param {Pid<M>} p @caps !actors @returns {boolean} */
function acr_supervisor__link(p) {
  return acr_supervisor____acr_rt_link(p);
}

/** Remove a bidirectional supervision link between the current actor and target pid p. */
/** @template M @param {Pid<M>} p @caps !actors @returns {boolean} */
function acr_supervisor__unlink(p) {
  return acr_supervisor____acr_rt_unlink(p);
}

/** Enable or disable exit trapping on the current actor, returning the previous boolean state. */
/** @param {boolean} flag @caps !actors @returns {boolean} */
function acr_supervisor__trapExit(flag) {
  return acr_supervisor____acr_rt_trap_exit(flag);
}

/**
 * Send a supervision exit signal with reason to target pid p (an exit signal is not a mailbox
 * message, so p's own protocol m is unconstrained).
 */
/** @template M, A @param {Pid<M>} p @param {A} reason @caps !actors @returns {boolean} */
function acr_supervisor__exitActor(p, reason) {
  return acr_supervisor____acr_rt_exit_signal(p, reason);
}

/**
 * Gate the child until its link is installed, even if its body exits immediately.
 * The spec's !e instantiation keeps the entry call statically checked instead of dynamic.
 */
// local
/** @template I, R @param {AcrSupervisor__ChildSpec<I, R>} spec @caps (!actors !e) @returns {AcrSupervisor__SupPid} */
function acr_supervisor__supSpawnChild(spec) {
  const p = spawn(
    (() => {
      recv();
      return acr_supervisor__childspecStart(spec)();
    }),
    null
  );
  acr_supervisor__link(p);
  send(p, sym("start"));
  return p;
}

/** Check that apply can consume the argument list before starting any actors. */
// local
/** @template A @param {A} xs0 @returns {boolean} */
function acr_supervisor__supProperListP(xs0) {
  const xs = ((0n === 1n) ? sym("xs") : xs0);
  if ((xs === null)) {
    return true;
  } else if (pairp(xs)) {
    return acr_supervisor__supProperListP(tail(xs));
  } else {
    return null;
  }
}

/** A child spec is exactly three fields, with a callable and proper argument list. */
// local
/** @template A @param {A} spec0 @returns {boolean} */
function acr_supervisor__supChildSpecP(spec0) {
  const spec = ((0n === 1n) ? sym("spec") : spec0);
  const __xar_m = spec;
  if ((isPair(__xar_m) && true && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
    const fn = head(tail(__xar_m));
    const args = head(tail(tail(__xar_m)));
    return (al_truthy(functionp(fn)) ? acr_supervisor__supProperListP(args) : null);
  }
  return null;
}

/** Reject a malformed child spec before starting the supervisor or any of its children. */
// local
/** @template E @param {readonly E[]} specs @returns {boolean} */
function acr_supervisor__supCheckChildSpecs(specs) {
  if ((specs === null)) {
    return true;
  } else if (al_truthy(acr_supervisor__supChildSpecP(head(specs)))) {
    return acr_supervisor__supCheckChildSpecs(tail(specs));
  } else {
    throw new Error("supervisor: child spec must be (list id fn args)");
  }
}

/** Spawn and link every validated child spec, preserving declaration order. */
// local
/** @template I, R @param {readonly AcrSupervisor__ChildSpec<I, R>[]} specs @param {readonly AcrSupervisor__ChildEntry<I, R>[]} acc @caps (!actors !e) @returns {readonly AcrSupervisor__ChildEntry<I, R>[]} */
function acr_supervisor__supSpawnAll(specs, acc) {
  if ((specs === null)) {
    return reverse(acc);
  } else {
    const sp = head(specs);
    const cpid = acr_supervisor__supSpawnChild(sp);
    return acr_supervisor__supSpawnAll(tail(specs), cons([cpid, nth(0n, [acr_supervisor__childspecId(sp), sym("id")]), sp], acc));
  }
}

/** Respawn and link every child from existing ChildEntry tuples, preserving spec order. */
// local
/** @template I, R @param {readonly AcrSupervisor__ChildEntry<I, R>[]} entries @param {readonly AcrSupervisor__ChildEntry<I, R>[]} acc @caps (!actors !e) @returns {readonly AcrSupervisor__ChildEntry<I, R>[]} */
function acr_supervisor__supRespawnAll(entries, acc) {
  if ((entries === null)) {
    return reverse(acc);
  } else {
    const ent = head(entries);
    const sp = al_at(ent, 2n);
    const cpid = acr_supervisor__supSpawnChild(sp);
    return acr_supervisor__supRespawnAll(tail(entries), cons([cpid, al_at(ent, 1n), sp], acc));
  }
}

/** Collect (list id pid) pairs for all currently supervised children. */
// local
/** @template I, R @param {readonly AcrSupervisor__ChildEntry<I, R>[]} children @param {readonly AcrSupervisor__ChildSummaryItem[]} acc @caps !e @returns {readonly AcrSupervisor__ChildSummaryItem[]} */
function acr_supervisor__supChildSummary(children, acc) {
  if ((children === null)) {
    return reverse(acc);
  } else {
    const ent = head(children);
    return acr_supervisor__supChildSummary(tail(children), cons(cons(al_at(ent, 1n), cons(al_at(ent, 0n), null)), acc));
  }
}

/** Look up a child entry by pid, or return nil. */
// local
/** @template I, R @param {readonly AcrSupervisor__ChildEntry<I, R>[]} children @param {AcrSupervisor__SupPid} targetPid @caps !e @returns {(AcrSupervisor__ChildEntry<I, R> | null)} */
function acr_supervisor__supFindChild(children, targetPid) {
  if ((children === null)) {
    return null;
  } else if (al_equal(al_at(head(children), 0n), targetPid)) {
    return head(children);
  } else {
    return acr_supervisor__supFindChild(tail(children), targetPid);
  }
}

/** Remove the child entry matching dead-pid from children. */
// local
/** @template I, R @param {readonly AcrSupervisor__ChildEntry<I, R>[]} children @param {AcrSupervisor__SupPid} deadPid @param {readonly AcrSupervisor__ChildEntry<I, R>[]} acc @caps !e @returns {readonly AcrSupervisor__ChildEntry<I, R>[]} */
function acr_supervisor__supRemoveChild(children, deadPid, acc) {
  if ((children === null)) {
    return reverse(acc);
  } else {
    const ent = head(children);
    if (al_equal(al_at(ent, 0n), deadPid)) {
      return acr_supervisor__supRemoveChild(tail(children), deadPid, acc);
    } else {
      return acr_supervisor__supRemoveChild(tail(children), deadPid, cons(ent, acc));
    }
  }
}

/** Replace the pid of the child entry matching dead-pid with new-pid. */
// local
/** @template I, R @param {readonly AcrSupervisor__ChildEntry<I, R>[]} children @param {AcrSupervisor__SupPid} deadPid @param {AcrSupervisor__SupPid} newPid @param {readonly AcrSupervisor__ChildEntry<I, R>[]} acc @caps !e @returns {readonly AcrSupervisor__ChildEntry<I, R>[]} */
function acr_supervisor__supReplaceChild(children, deadPid, newPid, acc) {
  if ((children === null)) {
    return reverse(acc);
  } else {
    const ent = head(children);
    if (al_equal(al_at(ent, 0n), deadPid)) {
      return acr_supervisor__supReplaceChild(tail(children), deadPid, newPid, cons([newPid, al_at(ent, 1n), al_at(ent, 2n)], acc));
    } else {
      return acr_supervisor__supReplaceChild(tail(children), deadPid, newPid, cons(ent, acc));
    }
  }
}

/** Monitor, unlink, and send untrappable 'kill to every child in children order before awaiting exits. */
// local
/** @template I, R @param {readonly AcrSupervisor__ChildEntry<I, R>[]} children @caps !actors @returns {boolean} */
function acr_supervisor__supSendKills(children) {
  if ((children === null)) {
    return true;
  } else {
    const cpid = al_at(head(children), 0n);
    monitor(cpid);
    acr_supervisor__unlink(cpid);
    acr_supervisor__exitActor(cpid, sym("kill"));
    return acr_supervisor__supSendKills(tail(children));
  }
}

/** Block until a 'down notice arrives for cpid, re-sending 'kill every 5s until it terminates. */
// local
/** @param {AcrSupervisor__SupPid} cpid @caps !actors @returns {boolean} */
function acr_supervisor__supAwaitDown(cpid) {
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
    acr_supervisor__exitActor(cpid, sym("kill"));
    return acr_supervisor__supAwaitDown(cpid);
  }
}

/** Wait for every child in children to deliver its 'down notice. */
// local
/** @template I, R @param {readonly AcrSupervisor__ChildEntry<I, R>[]} children @caps !actors @returns {boolean} */
function acr_supervisor__supAwaitAll(children) {
  if ((children === null)) {
    return true;
  } else {
    acr_supervisor__supAwaitDown(al_at(head(children), 0n));
    return acr_supervisor__supAwaitAll(tail(children));
  }
}

/**
 * Monitor, unlink, and send untrappable 'kill to all children first, then await every 'down
 * notice so old children are dead before replacements spawn or stop confirmation is sent.
 */
// local
/** @template I, R @param {readonly AcrSupervisor__ChildEntry<I, R>[]} children @caps !actors @returns {boolean} */
function acr_supervisor__supKillAll(children) {
  acr_supervisor__supSendKills(children);
  return acr_supervisor__supAwaitAll(children);
}

/** Split children around target-pid into #(prefix entry suffix) preserving spec order, or nil if absent. */
// local
/** @template I, R @param {readonly AcrSupervisor__ChildEntry<I, R>[]} children @param {AcrSupervisor__SupPid} targetPid @param {readonly AcrSupervisor__ChildEntry<I, R>[]} prefixRev @caps !e @returns {(AcrSupervisor__ChildSplit<I, R> | null)} */
function acr_supervisor__supSplitAt(children, targetPid, prefixRev) {
  if ((children === null)) {
    return null;
  } else if (al_equal(al_at(head(children), 0n), targetPid)) {
    return [reverse(prefixRev), head(children), tail(children)];
  } else {
    return acr_supervisor__supSplitAt(tail(children), targetPid, cons(head(children), prefixRev));
  }
}

/** Prune restart timestamps strictly older than cutoff (now - window_ns). */
// local
/** @param {readonly bigint[]} tsList @param {bigint} cutoff @param {readonly bigint[]} acc @returns {readonly bigint[]} */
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
/** @param {string} strategy @returns {string} */
function acr_supervisor__supCheckStrategy(strategy) {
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
/** @template I, R @param {Pid<AcrSupervisor__SupNotice>} parent @param {string} strategy @param {readonly AcrSupervisor__ChildEntry<I, R>[]} children @param {readonly bigint[]} restartTs @param {bigint} maxRestarts @param {bigint} maxSeconds @caps (!io !actors !e) @returns {string} */
function acr_supervisor__supLoop(parent, strategy, children, restartTs, maxRestarts, maxSeconds) {
  const msg = recv();
  if (al_eq(msg, sym("stop"))) {
    acr_supervisor__supKillAll(reverse(children));
    send(parent, cons(sym("sup-stopped"), cons(self(), null)));
    return sym("stopped");
  } else if ((pairp(msg) && al_eq(head(msg), sym("stop")) && pairp(tail(msg)))) {
    acr_supervisor__supKillAll(reverse(children));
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
        send(replyTo, [sym("children"), acr_supervisor__supChildSummary(children, null)]);
      }
    }
    return acr_supervisor__supLoop(parent, strategy, children, restartTs, maxRestarts, maxSeconds);
  } else if ((pairp(msg) && al_eq(head(msg), sym("exit")) && pairp(tail(msg)) && pairp(tail(tail(msg))))) {
    const deadPid = nth(1n, msg);
    const reason = nth(2n, msg);
    const entry = (al_truthy(pidp(deadPid)) ? acr_supervisor__supFindChild(children, deadPid) : null);
    if ((al_truthy(pidp(deadPid)) && al_equal(deadPid, parent))) {
      acr_supervisor__supKillAll(reverse(children));
      if (al_eq(reason, sym("normal"))) {
        return sym("parent-exit");
      } else {
        throw new Error(("supervisor: parent exited: " + String(reason)));
      }
    } else if (((entry === null) || (!al_truthy(pidp(deadPid))))) {
      return acr_supervisor__supLoop(parent, strategy, children, restartTs, maxRestarts, maxSeconds);
    } else if (al_eq(reason, sym("normal"))) {
      send(parent, cons(sym("child-done"), cons(al_at(entry, 1n), cons(deadPid, null))));
      return acr_supervisor__supLoop(parent, strategy, acr_supervisor__supRemoveChild(children, deadPid, null), restartTs, maxRestarts, maxSeconds);
    } else {
      const now = sysTimeNs();
      const winSec = ((maxSeconds < 1n) ? 1n : ((maxSeconds > 1000000000n) ? 1000000000n : maxSeconds));
      const windowNs = (winSec * 1000000000n);
      const cutoff = (now - windowNs);
      const recent = cons(now, acr_supervisor__supPruneTs(restartTs, cutoff, null));
      const recentCount = al_len(recent);
      const cid = al_at(entry, 1n);
      if ((recentCount > maxRestarts)) {
        acr_supervisor__supKillAll(reverse(acr_supervisor__supRemoveChild(children, deadPid, null)));
        send(
          parent,
          cons(sym("sup-max-restarts"), cons(cid, cons(deadPid, cons(al_wrap((recentCount - 1n)), null))))
        );
        return sym("max-restarts");
      } else if (al_eq(strategy, sym("one-for-all"))) {
        const others = acr_supervisor__supRemoveChild(children, deadPid, null);
        const _kill = acr_supervisor__supKillAll(reverse(others));
        const nextChildren = acr_supervisor__supRespawnAll(children, null);
        send(
          parent,
          cons(
            sym("children-restarted"),
            cons(
              strategy,
              cons(
                cid,
                cons(deadPid, cons(acr_supervisor__supChildSummary(nextChildren, null), cons(recentCount, null)))
              )
            )
          )
        );
        return acr_supervisor__supLoop(parent, strategy, nextChildren, recent, maxRestarts, maxSeconds);
      } else if (al_eq(strategy, sym("rest-for-one"))) {
        const sp = acr_supervisor__supSplitAt(children, deadPid, null);
        if ((sp === null)) {
          return acr_supervisor__supLoop(parent, strategy, children, recent, maxRestarts, maxSeconds);
        } else {
          const prefix = al_at(sp, 0n);
          const crashed = al_at(sp, 1n);
          const suffix = al_at(sp, 2n);
          const _kill = acr_supervisor__supKillAll(reverse(suffix));
          const restarted = acr_supervisor__supRespawnAll(cons(crashed, suffix), null);
          const nextChildren = append(prefix, restarted);
          send(
            parent,
            cons(
              sym("children-restarted"),
              cons(
                strategy,
                cons(
                  cid,
                  cons(deadPid, cons(acr_supervisor__supChildSummary(nextChildren, null), cons(recentCount, null)))
                )
              )
            )
          );
          return acr_supervisor__supLoop(parent, strategy, nextChildren, recent, maxRestarts, maxSeconds);
        }
      } else {
        const sp = al_at(entry, 2n);
        const newPid = acr_supervisor__supSpawnChild(sp);
        const nextChildren = acr_supervisor__supReplaceChild(children, deadPid, newPid, null);
        send(
          parent,
          cons(sym("child-restarted"), cons(cid, cons(deadPid, cons(newPid, cons(recentCount, null)))))
        );
        return acr_supervisor__supLoop(parent, strategy, nextChildren, recent, maxRestarts, maxSeconds);
      }
    }
  } else {
    return acr_supervisor__supLoop(parent, strategy, children, restartTs, maxRestarts, maxSeconds);
  }
}

/** Supervisor actor entry: enables trap-exit, spawns/links children, notifies parent, and loops. */
// local
/** @template I, R @param {Pid<AcrSupervisor__SupNotice>} parent @param {string} strategy @param {readonly AcrSupervisor__ChildSpec<I, R>[]} childSpecs @param {bigint} maxRestarts @param {bigint} maxSeconds @caps (!io !actors !e) @returns {string} */
function acr_supervisor__supEntry(parent, strategy, childSpecs, maxRestarts, maxSeconds) {
  acr_supervisor__trapExit(true);
  const children = acr_supervisor__supSpawnAll(childSpecs, null);
  send(
    parent,
    cons(sym("sup-ready"), cons(self(), cons(acr_supervisor__supChildSummary(children, null), null)))
  );
  return acr_supervisor__supLoop(parent, strategy, children, null, maxRestarts, maxSeconds);
}

/** Spawn the supervisor actor itself, which owns starting and restarting the given specs. */
// local
/** @template I, R @param {Pid<AcrSupervisor__SupNotice>} parent @param {string} strategy @param {readonly AcrSupervisor__ChildSpec<I, R>[]} childSpecs @param {bigint} maxRestarts @param {bigint} maxSeconds @caps (!io !actors !e) @returns {Pid<AcrSupervisor__SupCtl>} */
function acr_supervisor__supStart(parent, strategy, childSpecs, maxRestarts, maxSeconds) {
  return spawn(
    (() => {
      return acr_supervisor__supEntry(parent, strategy, childSpecs, maxRestarts, maxSeconds);
    }),
    null
  );
}

/**
 * Build a typed child spec for start-supervisor-typed from an id and a nullary entry thunk.
 * Taking !e here is what stops a pure caller from smuggling in an effectful child.
 */
/** @template I, R @param {I} id @param {(() => R)} start @caps !e @returns {AcrSupervisor__ChildSpec<I, R>} */
function acr_supervisor__acrChildSpec(id, start) {
  return acr_supervisor__makeChildspec(id, start);
}

/**
 * Start a supervisor over typed child specs with an explicit sliding intensity window
 * (max-restarts in max-seconds). Every child start is checked through !e, so nothing here is dynamic.
 */
/** @template I, R @param {string} strategy @param {readonly AcrSupervisor__ChildSpec<I, R>[]} childSpecs @param {bigint} maxRestarts @param {bigint} maxSeconds @caps (!io !actors !e) @returns {Pid<AcrSupervisor__SupCtl>} */
function acr_supervisor__startSupervisorTypedOpts(strategy, childSpecs, maxRestarts, maxSeconds) {
  return acr_supervisor__supStart(self(), acr_supervisor__supCheckStrategy(strategy), childSpecs, maxRestarts, maxSeconds);
}

/** Start a supervisor over typed child specs with the default 60-second restart-intensity window. */
/** @template I, R @param {string} strategy @param {readonly AcrSupervisor__ChildSpec<I, R>[]} childSpecs @param {bigint} maxRestarts @caps (!io !actors !e) @returns {Pid<AcrSupervisor__SupCtl>} */
function acr_supervisor__startSupervisorTyped(strategy, childSpecs, maxRestarts) {
  return acr_supervisor__startSupervisorTypedOpts(strategy, childSpecs, maxRestarts, 60n);
}

/**
 * Child spec built from a legacy untyped (list id fn args) entry: its callable publishes no effects,
 * so only this adapter is instantiated at !dyn and pays for dynamic application.
 */
/** @template I, R @typedef {AcrSupervisor__ChildSpec<I, R>} AcrSupervisor__LegacySpec */

/** Convert one validated legacy child spec into a ChildSpec whose thunk applies fn to args. */
// local
/** @template E, I, R @param {E} spec0 @caps !dyn @returns {AcrSupervisor__LegacySpec<I, R>} */
function acr_supervisor__legacyChildSpec(spec0) {
  const spec = nth(0n, [spec0, sym("spec")]);
  const cfn = nth(1n, spec);
  const cargs = nth(2n, spec);
  return acr_supervisor__makeChildspec(
    nth(0n, spec),
    (() => {
      return cfn(...cargs);
    })
  );
}

/** Convert a validated legacy child-spec list into typed specs, preserving declaration order. */
// local
/** @template E, I, R @param {readonly E[]} specs @param {readonly AcrSupervisor__LegacySpec<I, R>[]} acc @caps !dyn @returns {readonly AcrSupervisor__LegacySpec<I, R>[]} */
function acr_supervisor__legacyChildSpecs(specs, acc) {
  if ((specs === null)) {
    return reverse(acc);
  } else {
    return acr_supervisor__legacyChildSpecs(tail(specs), cons(acr_supervisor__legacyChildSpec(head(specs)), acc));
  }
}

/** Validate the complete legacy child list in the caller, then start the supervisor on typed specs. */
// local
/** @template E @param {Pid<AcrSupervisor__SupNotice>} parent @param {string} strategy @param {readonly E[]} childSpecs @param {bigint} maxRestarts @param {bigint} maxSeconds @caps (!io !actors !dyn) @returns {Pid<AcrSupervisor__SupCtl>} */
function acr_supervisor__supStartLegacy(parent, strategy, childSpecs, maxRestarts, maxSeconds) {
  acr_supervisor__supCheckChildSpecs(childSpecs);
  return acr_supervisor__supStart(parent, strategy, acr_supervisor__legacyChildSpecs(childSpecs, null), maxRestarts, maxSeconds);
}

/**
 * Start a supervisor actor with strategy ('one-for-one, 'one-for-all, or 'rest-for-one),
 * child-specs (list of (list id fn args)), and sliding intensity window (max-restarts in max-seconds).
 */
/** @template E @param {string} strategy @param {readonly E[]} childSpecs @param {bigint} maxRestarts @param {bigint} maxSeconds @caps (!io !actors !dyn) @returns {Pid<AcrSupervisor__SupCtl>} */
function acr_supervisor__startSupervisorOpts(strategy, childSpecs, maxRestarts, maxSeconds) {
  return acr_supervisor__supStartLegacy(self(), acr_supervisor__supCheckStrategy(strategy), childSpecs, maxRestarts, maxSeconds);
}

/**
 * Start a supervisor actor with a default 60-second sliding restart-intensity window.
 * Accepts (strategy specs max-restarts) or legacy (parent-pid specs max-restarts) as one-for-one.
 */
/** @template S, E @param {S} strategyOrParent @param {readonly E[]} childSpecs @param {bigint} maxRestarts @caps (!io !actors !dyn) @returns {Pid<AcrSupervisor__SupCtl>} */
function acr_supervisor__startSupervisor(strategyOrParent, childSpecs, maxRestarts) {
  if (al_truthy(pidp(strategyOrParent))) {
    const parent = nth(0n, [strategyOrParent, sym("pid")]);
    return acr_supervisor__supStartLegacy(parent, sym("one-for-one"), childSpecs, maxRestarts, 60n);
  } else if (symbolp(strategyOrParent)) {
    return acr_supervisor__supStartLegacy(self(), acr_supervisor__supCheckStrategy(stringToSymbol(String(strategyOrParent))), childSpecs, maxRestarts, 60n);
  } else {
    throw new Error(("supervisor: expected strategy symbol or parent pid, got: " + String(strategyOrParent)));
  }
}

