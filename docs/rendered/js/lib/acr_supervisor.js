// [Alien pure view (js) | 40 fns, 1 structs | 27 effectful]
// effects: spawn=2
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x) => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
const al_eq = (a, b) => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a, b) { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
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
function al_len(v) { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

// module acr_supervisor

// export: link, unlink, trap-exit, exit-actor, start-supervisor, start-supervisor-opts, acr-child-spec, start-supervisor-typed, start-supervisor-typed-opts, childspec, suppid, supnotice, supctl, supstrategy

/**
 * Closed set of restart strategies; sup-check-strategy narrows a caller's sym into it, so the
 * supervisor loop dispatches with an exhaustive case and an unknown strategy never reaches it.
 */
/** @typedef {("one-for-one" | "one-for-all" | "rest-for-one")} AcrSupervisor__SupStrategy */

/** Validated restart budget: max-restarts in the intensity window is never negative. */
/** @typedef {bigint} AcrSupervisor__SupRestarts */

/** Validated intensity window length in seconds (or nanoseconds once scaled): always at least 1. */
/** @typedef {bigint} AcrSupervisor__SupWindow */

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

/** Split result around a crashed child: #(reversed-prefix-entries crashed-entry suffix-entries). */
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

/** Return t iff child id cid already appears in seen (by structural equality). */
// local
/** @template A @param {A} cid @param {readonly A[]} seen @returns {boolean} */
function acr_supervisor__supIdMemP(cid, seen) {
  if ((seen === null)) {
    return null;
  } else if (al_equal(cid, head(seen))) {
    return true;
  } else {
    return acr_supervisor__supIdMemP(cid, tail(seen));
  }
}

/**
 * Validate every legacy child spec synchronously before spawning: proper spec list, exact
 * (list id fn args) shape, callable fn, proper args list, and unique child ids across the supervisor.
 */
// local
/** @template E @param {readonly E[]} specs @param {readonly E[]} seen @returns {boolean} */
function acr_supervisor__supValidateSpecs(specs, seen) {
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
    } else if ((!(al_truthy(acr_supervisor__supProperListP(nth(2n, sp)))))) {
      throw new Error(("supervisor: child args must be a proper list for id: " + al_str(nth(0n, sp))));
    } else if (al_truthy(acr_supervisor__supIdMemP(nth(0n, sp), seen))) {
      throw new Error(("supervisor: duplicate child id: " + al_str(nth(0n, sp))));
    } else {
      return acr_supervisor__supValidateSpecs(tail(specs), cons(nth(0n, sp), seen));
    }
  }
}

/** Reject duplicate child ids among typed child specs (by structural equality) before spawning anything. */
// local
/** @template I, R @param {readonly AcrSupervisor__ChildSpec<I, R>[]} specs @param {readonly I[]} seen @caps !e @returns {boolean} */
function acr_supervisor__supCheckTypedIds(specs, seen) {
  if ((specs === null)) {
    return true;
  } else if (al_truthy(acr_supervisor__supIdMemP(acr_supervisor__childspecId(head(specs)), seen))) {
    throw new Error(("supervisor: duplicate child id: " + al_str(acr_supervisor__childspecId(head(specs)))));
  } else {
    return acr_supervisor__supCheckTypedIds(tail(specs), cons(acr_supervisor__childspecId(head(specs)), seen));
  }
}

/** Validate restart-intensity bounds: max-restarts >= 0 and max-seconds >= 1. */
// local
/** @param {bigint} maxRestarts @param {bigint} maxSeconds @returns {boolean} */
function acr_supervisor__supCheckIntensity(maxRestarts, maxSeconds) {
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

/** Reverse child entry list xs onto acc without allocating an intermediate reversed list. */
// local
/** @template I, R @param {readonly AcrSupervisor__ChildEntry<I, R>[]} xs @param {readonly AcrSupervisor__ChildEntry<I, R>[]} acc @caps !e @returns {readonly AcrSupervisor__ChildEntry<I, R>[]} */
function acr_supervisor__supRevAppend(xs, acc) {
  if ((xs === null)) {
    return acc;
  } else {
    return acr_supervisor__supRevAppend(tail(xs), cons(head(xs), acc));
  }
}

/**
 * Block until a 'down notice arrives for cpid, re-sending untrappable 'kill every 250ms,
 * then drain any stale (exit cpid _) signal already queued in the supervisor mailbox.
 */
// local
/** @param {AcrSupervisor__SupPid} cpid @caps !actors @returns {boolean} */
function acr_supervisor__supAwaitDown(cpid) {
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
    acr_supervisor__exitActor(cpid, sym("kill"));
    return acr_supervisor__supAwaitDown(cpid);
  }
}

/**
 * Terminate children sequentially in list order (callers pass reversed spec order): monitor, unlink,
 * send untrappable 'kill, and await 'down for each child before stopping the next, so old children are
 * dead before replacements spawn or stop confirmation is sent.
 */
// local
/** @template I, R @param {readonly AcrSupervisor__ChildEntry<I, R>[]} children @caps !actors @returns {boolean} */
function acr_supervisor__supKillAll(children) {
  if ((children === null)) {
    return true;
  } else {
    const cpid = al_at(head(children), 0n);
    monitor(cpid);
    acr_supervisor__unlink(cpid);
    acr_supervisor__exitActor(cpid, sym("kill"));
    acr_supervisor__supAwaitDown(cpid);
    return acr_supervisor__supKillAll(tail(children));
  }
}

/** Split children around target-pid into #(prefix-rev entry suffix) in a single pass, or nil if absent. */
// local
/** @template I, R @param {readonly AcrSupervisor__ChildEntry<I, R>[]} children @param {AcrSupervisor__SupPid} targetPid @param {readonly AcrSupervisor__ChildEntry<I, R>[]} prefixRev @caps !e @returns {(AcrSupervisor__ChildSplit<I, R> | null)} */
function acr_supervisor__supSplitAt(children, targetPid, prefixRev) {
  if ((children === null)) {
    return null;
  } else if (al_equal(al_at(head(children), 0n), targetPid)) {
    return [prefixRev, head(children), tail(children)];
  } else {
    return acr_supervisor__supSplitAt(tail(children), targetPid, cons(head(children), prefixRev));
  }
}

/**
 * Prune newest-first restart timestamps strictly older than window-ns relative to now,
 * using overflow-proof age comparison (now - t0 <= window-ns) and stopping at the first expired entry.
 */
// local
/** @param {readonly bigint[]} tsList @param {bigint} now @param {bigint} windowNs @param {readonly bigint[]} acc @returns {readonly bigint[]} */
function acr_supervisor__supPruneTs(tsList, now, windowNs, acc) {
  if ((tsList === null)) {
    return reverse(acc);
  } else {
    const t0 = head(tsList);
    if ((al_wrap((now - t0)) <= windowNs)) {
      return acr_supervisor__supPruneTs(tail(tsList), now, windowNs, cons(t0, acc));
    } else {
      return reverse(acc);
    }
  }
}

/** Narrow a caller-supplied strategy symbol into SupStrategy, aborting on unsupported strategy names. */
// local
/** @param {string} strategy @returns {AcrSupervisor__SupStrategy} */
function acr_supervisor__supCheckStrategy(strategy) {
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
function acr_supervisor__supSendNotice(parent, tag, ...fields) {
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
/** @template I, R @param {Pid<AcrSupervisor__SupNotice>} parent @param {AcrSupervisor__ChildEntry<I, R>} entry @param {readonly AcrSupervisor__ChildEntry<I, R>[]} prefixRev @param {readonly AcrSupervisor__ChildEntry<I, R>[]} suffix @param {bigint} recentCount @caps (!actors !e) @returns {readonly AcrSupervisor__ChildEntry<I, R>[]} */
function acr_supervisor__supRestartOne(parent, entry, prefixRev, suffix, recentCount) {
  const spec = al_at(entry, 2n);
  const newPid = acr_supervisor__supSpawnChild(spec);
  const nextChildren = acr_supervisor__supRevAppend(prefixRev, cons([newPid, al_at(entry, 1n), spec], suffix));
  acr_supervisor__supSendNotice(parent, sym("child-restarted"), al_at(entry, 1n), al_at(entry, 0n), newPid, recentCount);
  return nextChildren;
}

/**
 * one-for-all: kill every surviving sibling (newest first), respawn all children in spec order,
 * and report children-restarted with the fresh child summary.
 */
// local
/** @template I, R @param {Pid<AcrSupervisor__SupNotice>} parent @param {readonly AcrSupervisor__ChildEntry<I, R>[]} children @param {AcrSupervisor__ChildEntry<I, R>} entry @param {readonly AcrSupervisor__ChildEntry<I, R>[]} prefixRev @param {readonly AcrSupervisor__ChildEntry<I, R>[]} suffix @param {bigint} recentCount @caps (!actors !e) @returns {readonly AcrSupervisor__ChildEntry<I, R>[]} */
function acr_supervisor__supRestartAll(parent, children, entry, prefixRev, suffix, recentCount) {
  acr_supervisor__supKillAll(acr_supervisor__supRevAppend(suffix, prefixRev));
  const nextChildren = acr_supervisor__supRespawnAll(children, null);
  acr_supervisor__supSendNotice(parent, sym("children-restarted"), sym("one-for-all"), al_at(entry, 1n), al_at(entry, 0n), acr_supervisor__supChildSummary(nextChildren, null), recentCount);
  return nextChildren;
}

/**
 * rest-for-one: kill the siblings started after the crashed child (newest first), respawn the crashed
 * child and those siblings in spec order, and report children-restarted with the fresh child summary.
 */
// local
/** @template I, R @param {Pid<AcrSupervisor__SupNotice>} parent @param {AcrSupervisor__ChildEntry<I, R>} entry @param {readonly AcrSupervisor__ChildEntry<I, R>[]} prefixRev @param {readonly AcrSupervisor__ChildEntry<I, R>[]} suffix @param {bigint} recentCount @caps (!actors !e) @returns {readonly AcrSupervisor__ChildEntry<I, R>[]} */
function acr_supervisor__supRestartRest(parent, entry, prefixRev, suffix, recentCount) {
  acr_supervisor__supKillAll(reverse(suffix));
  const nextChildren = acr_supervisor__supRevAppend(prefixRev, acr_supervisor__supRespawnAll(cons(entry, suffix), null));
  acr_supervisor__supSendNotice(parent, sym("children-restarted"), sym("rest-for-one"), al_at(entry, 1n), al_at(entry, 0n), acr_supervisor__supChildSummary(nextChildren, null), recentCount);
  return nextChildren;
}

/**
 * Main supervisor event loop supporting one-for-one, one-for-all, rest-for-one, and sliding restart intensity.
 * Parent notices are consed so every element checks against the typed SupNotice handle protocol.
 */
// local
/** @template I, R @param {Pid<AcrSupervisor__SupNotice>} parent @param {AcrSupervisor__SupStrategy} strategy @param {readonly AcrSupervisor__ChildEntry<I, R>[]} children @param {readonly bigint[]} restartTs @param {AcrSupervisor__SupRestarts} maxRestarts @param {AcrSupervisor__SupWindow} windowNs @caps (!io !actors !e) @returns {string} */
function acr_supervisor__supLoop(parent, strategy, children, restartTs, maxRestarts, windowNs) {
  const msg = recv();
  if (al_eq(msg, sym("stop"))) {
    acr_supervisor__supKillAll(reverse(children));
    acr_supervisor__supSendNotice(parent, sym("sup-stopped"), self());
    return sym("stopped");
  } else if ((!pairp(msg))) {
    return acr_supervisor__supLoop(parent, strategy, children, restartTs, maxRestarts, windowNs);
  } else {
    const tag = head(msg);
    const rest1 = tail(msg);
    if ((al_eq(tag, sym("exit")) && pairp(rest1) && pairp(tail(rest1)))) {
      const deadPid = head(rest1);
      const reason = head(tail(rest1));
      if ((!al_truthy(pidp(deadPid)))) {
        return acr_supervisor__supLoop(parent, strategy, children, restartTs, maxRestarts, windowNs);
      } else if (al_equal(deadPid, parent)) {
        acr_supervisor__supKillAll(reverse(children));
        if (al_eq(reason, sym("normal"))) {
          return sym("parent-exit");
        } else {
          throw new Error(("supervisor: parent exited: " + al_str(reason)));
        }
      } else {
        const sp = acr_supervisor__supSplitAt(children, deadPid, null);
        if ((sp === null)) {
          return acr_supervisor__supLoop(parent, strategy, children, restartTs, maxRestarts, windowNs);
        } else {
          const prefixRev = al_at(sp, 0n);
          const entry = al_at(sp, 1n);
          const suffix = al_at(sp, 2n);
          const childPid = al_at(entry, 0n);
          const cid = al_at(entry, 1n);
          if (al_eq(reason, sym("normal"))) {
            acr_supervisor__supSendNotice(parent, sym("child-done"), cid, childPid);
            return acr_supervisor__supLoop(parent, strategy, acr_supervisor__supRevAppend(prefixRev, suffix), restartTs, maxRestarts, windowNs);
          } else {
            const now = sysTimeNs();
            const recent = cons(now, acr_supervisor__supPruneTs(restartTs, now, windowNs, null));
            const recentCount = al_len(recent);
            if ((recentCount > maxRestarts)) {
              acr_supervisor__supKillAll(acr_supervisor__supRevAppend(suffix, prefixRev));
              acr_supervisor__supSendNotice(parent, sym("sup-max-restarts"), cid, childPid, al_wrap((recentCount - 1n)));
              return sym("max-restarts");
            } else {
              return acr_supervisor__supLoop(parent, strategy, (() => {
                switch (strategy) {
                  case sym("one-for-one"):
                  {
                    return acr_supervisor__supRestartOne(parent, entry, prefixRev, suffix, recentCount);
                  }
                  case sym("one-for-all"):
                  {
                    return acr_supervisor__supRestartAll(parent, children, entry, prefixRev, suffix, recentCount);
                  }
                  case sym("rest-for-one"):
                  {
                    return acr_supervisor__supRestartRest(parent, entry, prefixRev, suffix, recentCount);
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
          send(replyTo, [sym("children"), acr_supervisor__supChildSummary(children, null)]);
        }
      }
      return acr_supervisor__supLoop(parent, strategy, children, restartTs, maxRestarts, windowNs);
    } else if ((al_eq(tag, sym("stop")) && pairp(rest1))) {
      acr_supervisor__supKillAll(reverse(children));
      {
        const replyTo = head(rest1);
        if (al_truthy(pidp(replyTo))) {
          send(replyTo, [sym("sup-stopped"), self()]);
        } else {
          acr_supervisor__supSendNotice(parent, sym("sup-stopped"), self());
        }
      }
      return sym("stopped");
    } else {
      return acr_supervisor__supLoop(parent, strategy, children, restartTs, maxRestarts, windowNs);
    }
  }
}

/**
 * Supervisor actor entry: enables trap-exit, precomputes the clamped restart window, spawns/links
 * children, notifies parent, and loops.
 */
// local
/** @template I, R @param {Pid<AcrSupervisor__SupNotice>} parent @param {AcrSupervisor__SupStrategy} strategy @param {readonly AcrSupervisor__ChildSpec<I, R>[]} childSpecs @param {AcrSupervisor__SupRestarts} maxRestarts @param {AcrSupervisor__SupWindow} maxSeconds @caps (!io !actors !e) @returns {string} */
function acr_supervisor__supEntry(parent, strategy, childSpecs, maxRestarts, maxSeconds) {
  acr_supervisor__trapExit(true);
  const winSec = ((maxSeconds < 1n) ? 1n : ((maxSeconds > 1000000000n) ? 1000000000n : maxSeconds));
  const windowNs = al_wrap((winSec * 1000000000n));
  const children = acr_supervisor__supSpawnAll(childSpecs, null);
  acr_supervisor__supSendNotice(parent, sym("sup-ready"), self(), acr_supervisor__supChildSummary(children, null));
  return acr_supervisor__supLoop(parent, strategy, children, null, maxRestarts, windowNs);
}

/** Spawn the supervisor actor itself, which owns starting and restarting the given specs. */
// local
/** @template I, R @param {Pid<AcrSupervisor__SupNotice>} parent @param {AcrSupervisor__SupStrategy} strategy @param {readonly AcrSupervisor__ChildSpec<I, R>[]} childSpecs @param {AcrSupervisor__SupRestarts} maxRestarts @param {AcrSupervisor__SupWindow} maxSeconds @caps (!io !actors !e) @returns {Pid<AcrSupervisor__SupCtl>} */
function acr_supervisor__supStart(parent, strategy, childSpecs, maxRestarts, maxSeconds) {
  return spawn(
    (() => {
      return acr_supervisor__supEntry(parent, strategy, childSpecs, maxRestarts, maxSeconds);
    }),
    null
  );
}

/**
 * Verify that a dynamically supplied typed child spec is a ChildSpec built by acr-child-spec.
 * make-ChildSpec is module-private and acr-child-spec guards its start thunk as a function.
 */
// local
/** @template A @param {A} spec0 @returns {boolean} */
function acr_supervisor__supTypedSpecP(spec0) {
  const spec = ((0n === 1n) ? sym("spec") : spec0);
  return acr_supervisor__childspecP(spec);
}

/** Walk a typed child-spec list dynamically so malformed elements or dotted tails fail synchronously. */
// local
/** @template A @param {A} specs0 @returns {boolean} */
function acr_supervisor__supCheckTypedSpecsLoop(specs0) {
  const specs = ((0n === 1n) ? sym("specs") : specs0);
  if ((specs === null)) {
    return true;
  } else if ((!pairp(specs))) {
    throw new Error("supervisor: typed child specs must be a proper list");
  } else if (al_truthy(acr_supervisor__supTypedSpecP(head(specs)))) {
    return acr_supervisor__supCheckTypedSpecsLoop(tail(specs));
  } else {
    throw new Error("supervisor: typed child spec must be a ChildSpec created by acr-child-spec");
  }
}

/** Reject a malformed typed child-spec list in the caller before spawning the supervisor or children. */
// local
/** @template I, R @param {readonly AcrSupervisor__ChildSpec<I, R>[]} specs @caps !e @returns {boolean} */
function acr_supervisor__supCheckTypedSpecs(specs) {
  return acr_supervisor__supCheckTypedSpecsLoop(specs);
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
  acr_supervisor__supCheckIntensity(maxRestarts, maxSeconds);
  acr_supervisor__supCheckTypedSpecs(childSpecs);
  acr_supervisor__supCheckTypedIds(childSpecs, null);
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

/**
 * Validate restart limits and the complete legacy child list in the caller, then start the supervisor on
 * typed specs.
 */
// local
/** @template E @param {Pid<AcrSupervisor__SupNotice>} parent @param {AcrSupervisor__SupStrategy} strategy @param {readonly E[]} childSpecs @param {bigint} maxRestarts @param {bigint} maxSeconds @caps (!io !actors !dyn) @returns {Pid<AcrSupervisor__SupCtl>} */
function acr_supervisor__supStartLegacy(parent, strategy, childSpecs, maxRestarts, maxSeconds) {
  acr_supervisor__supCheckIntensity(maxRestarts, maxSeconds);
  acr_supervisor__supValidateSpecs(childSpecs, null);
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
    return acr_supervisor__supStartLegacy(self(), acr_supervisor__supCheckStrategy(stringToSymbol(al_str(strategyOrParent))), childSpecs, maxRestarts, 60n);
  } else {
    throw new Error(("supervisor: expected strategy symbol or parent pid, got: " + al_str(strategyOrParent)));
  }
}

