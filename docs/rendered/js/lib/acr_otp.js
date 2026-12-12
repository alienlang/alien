// [Alien pure view (js) | 66 fns, 14 structs | 53 effectful]
// effects: spawn=8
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
function al_div(a, b) { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

// module acr_otp

// export: genmsg, genreply, gen-start, gen-call, gen-cast, gen-stop, dynsupcmd, dynsupreply, dyn-sup-start, dyn-sup-start-child, dyn-sup-terminate-child, dyn-sup-which-children, dyn-sup-stop, taskpoolcmd, taskpoolreply, tpworkercmd, tpdone, task-pool-start, task-pool-start-opts, task-pool-submit, task-pool-stop, pubsubcmd, pubsubreply, pubsubsubmsg, psevent, psctrl, pubsub-start, pubsub-subscribe, pubsub-unsubscribe, pubsub-publish, pubsub-stop, acr-otp-self-check

// import acr_supervisor as sup

// import acr_ref as ref

/** Non-inlinable hook stub rewritten by acr-pass to (call.rt (sym rt_acr_demonitor) ref). */
// local
/** @param {bigint} ref @caps !actors @returns {boolean} */
function acr_otp____acr_rt_demonitor(ref) {
  const _s = self();
  if (al_truthy(pidp(_s))) {
    return al_bool((ref >= 0n));
  } else {
    return null;
  }
}

/** Non-inlinable hook stub rewritten by acr-pass to (call.rt (sym rt_acr_pid_alive) p). */
// local
/** @template M @param {Pid<M>} p @caps !actors @returns {boolean} */
function acr_otp____acr_rt_pid_alive(p) {
  const _s = self();
  if (al_eq(p, _s)) {
    return true;
  } else {
    return pidp(p);
  }
}

/** Cancel an active remote monitor by reference to avoid stale down messages. */
// local
/** @param {bigint} ref @caps !actors @returns {boolean} */
function acr_otp__otpDemonitor(ref) {
  return acr_otp____acr_rt_demonitor(ref);
}

/** Allocate a process-wide unique correlation reference (falling back to clock only on stock runtime). */
// local
/** @caps (!io !actors) @returns {bigint} */
function acr_otp__otpFreshRef() {
  const r = ref.acrMakeRef();
  if ((r === null)) {
    return sysTimeNs();
  } else {
    return r;
  }
}

/** Clamp a non-negative millisecond duration to 1_000_000_000 ms so ns scaling and grace additions never wrap i64. */
// local
/** @param {bigint} ms @returns {bigint} */
function acr_otp__otpClampMs(ms) {
  if ((ms <= 0n)) {
    return 0n;
  } else if ((ms > 1000000000n)) {
    return 1000000000n;
  } else {
    return ms;
  }
}

/** Emit a recv-match blocking forever when neg-expr < 0 or timing out after after-expr with default-expr. */
// macro
function acr_otp__recvMatchOpt(negExpr, afterExpr, defaultExpr, ...clauses) {
  return [
    sym("if"),
    [sym("fx<"), negExpr, 0n],
    cons(sym("recv-match"), clauses),
    cons(sym("recv-match"), append(clauses, [[[sym(":after"), afterExpr], defaultExpr]]))
  ];
}

/** Reply messages sent by a gen-server (or a call proxy) back to a synchronous caller. */
/** @template R @typedef {{ tag: "AcrOtp__GenCallReply", ref: bigint, val: R } | { tag: "AcrOtp__GenCallFailed", ref: bigint } | { tag: "AcrOtp__GenStopped", ref: bigint }} AcrOtp__GenReply */
/** @param {bigint} ref @param {R} val @template R @returns {AcrOtp__GenReply<R>} */
function AcrOtp__GenCallReply(ref, val) { return { tag: "AcrOtp__GenCallReply", ref, val }; }
/** @param {bigint} ref @template R @returns {AcrOtp__GenReply<R>} */
function AcrOtp__GenCallFailed(ref) { return { tag: "AcrOtp__GenCallFailed", ref }; }
/** @param {bigint} ref @template R @returns {AcrOtp__GenReply<R>} */
function AcrOtp__GenStopped(ref) { return { tag: "AcrOtp__GenStopped", ref }; }

/** Command messages accepted by a gen-server actor. */
/** @template Q, R, K @typedef {{ tag: "AcrOtp__GenCall", ref: bigint, replyTo: Pid<AcrOtp__GenReply<R>>, req: Q } | { tag: "AcrOtp__GenCast", msg: K } | { tag: "AcrOtp__GenStop", ref: bigint, replyTo: Pid<AcrOtp__GenReply<R>> }} AcrOtp__GenMsg */
/** @param {bigint} ref @param {Pid<AcrOtp__GenReply<R>>} replyTo @param {Q} req @template Q, R, K @returns {AcrOtp__GenMsg<Q, R, K>} */
function AcrOtp__GenCall(ref, replyTo, req) { return { tag: "AcrOtp__GenCall", ref, replyTo, req }; }
/** @param {K} msg @template Q, R, K @returns {AcrOtp__GenMsg<Q, R, K>} */
function AcrOtp__GenCast(msg) { return { tag: "AcrOtp__GenCast", msg }; }
/** @param {bigint} ref @param {Pid<AcrOtp__GenReply<R>>} replyTo @template Q, R, K @returns {AcrOtp__GenMsg<Q, R, K>} */
function AcrOtp__GenStop(ref, replyTo) { return { tag: "AcrOtp__GenStop", ref, replyTo }; }

/** Main gen-server recv-match TCO loop dispatching calls, casts, and stop requests. */
// local
/** @template S, Q, R, K @param {S} state @param {((a0: S, a1: Q) => [S, R])} handleCall @param {((a0: S, a1: K) => S)} handleCast @caps (!actors !ec !ek) @returns {string} */
function acr_otp__genSrvLoop(state, handleCall, handleCast) {
  const __xar_msg = recv(); // recv-match
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrOtp__GenCall")) {
    const ref_2 = __xar_msg.ref;
    const from = __xar_msg.replyTo;
    const req = __xar_msg.req;
    const result = handleCall(state, req);
    const newState = head(result);
    const reply = tail(result);
    send(from, AcrOtp__GenCallReply(ref_2, reply));
    return acr_otp__genSrvLoop(newState, handleCall, handleCast);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrOtp__GenCast")) {
    const msg = __xar_msg.msg;
    const newState = handleCast(state, msg);
    return acr_otp__genSrvLoop(newState, handleCall, handleCast);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrOtp__GenStop")) {
    const ref_2 = __xar_msg.ref;
    const from = __xar_msg.replyTo;
    send(from, AcrOtp__GenStopped(ref_2));
    return sym("stopped");
  }
  return acr_otp__genSrvLoop(state, handleCall, handleCast);
}

/** Spawn a typed gen-server actor with initial state and synchronous call / async cast handlers. */
/** @template S, Q, R, K @param {S} initState @param {((a0: S, a1: Q) => [S, R])} handleCall @param {((a0: S, a1: K) => S)} handleCast @caps (!actors !ec !ek) @returns {Pid<AcrOtp__GenMsg<Q, R, K>>} */
function acr_otp__genStart(initState, handleCall, handleCast) {
  return spawn(
    (() => {
      return acr_otp__genSrvLoop(initState, handleCall, handleCast);
    }),
    null
  );
}

/** Discard gen-server replies left over from earlier timed-out calls (calls are synchronous). */
// local
/** @template R @caps !actors @returns {boolean} */
function acr_otp__genFlushStale() {
  const __xar_msg = recvTimeout(0n); // recv-match
  if (__xar_msg === null) {
    return true;
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrOtp__GenCallReply")) {
      return acr_otp__genFlushStale();
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrOtp__GenCallFailed")) {
      return acr_otp__genFlushStale();
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrOtp__GenStopped")) {
      return acr_otp__genFlushStale();
    }
    return null;
  }
}

/** Consume a one-shot proxy's terminal DOWN so completed calls leave zero stale mail. */
// local
/** @template M @param {Pid<M>} p @caps !actors @returns {boolean} */
function acr_otp__otpAwaitDown(p) {
  const __xar_msg = recvTimeout(1000n); // recv-match
  if (__xar_msg === null) {
    return null;
  } else {
    const __xar_m = __xar_msg[1];
    if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
      const from = head(tail(__xar_m));
      if (al_equal(from, p)) {
        return true;
      }
    }
    return null;
  }
}

/** Wait in a call proxy for the reply, the server's exit (link or remote monitor), or the timeout. */
// local
/** @template Q, R, K @param {Pid<AcrOtp__GenMsg<Q, R, K>>} srv @param {bigint} ref @param {bigint} mref @param {bigint} timeoutMs @caps (!io !actors) @returns {([boolean, R] | null)} */
function acr_otp__genProxyWait(srv, ref, mref, timeoutMs) {
  return acr_otp__recvMatchOpt(timeoutMs, timeoutMs, null, (AcrOtp__GenCallReply(r2, reply))(_when, al_bool((r2 === ref)), cons(true, reply)), [sym("exit"), p, _](_when, al_equal(p, srv), null), [sym(":down"), mr, _, _](_when, (al_bool((mref > 0n)) && al_equal(mr, mref)), null));
}

/**
 * One-shot call proxy: sends the request before linking srv (so a send failure such as full
 * mailbox or unserializable payload can never propagate an abnormal exit signal into srv),
 * then watches srv through a removable link (or cancellable remote monitor) and forwards one outcome.
 */
// local
/** @template Q, R, K @param {Pid<AcrOtp__GenMsg<Q, R, K>>} srv @param {Q} req @param {bigint} ref @param {Pid<AcrOtp__GenReply<R>>} caller @param {bigint} timeoutMs @caps (!io !actors) @returns {string} */
function acr_otp__genCallProxy(srv, req, ref, caller, timeoutMs) {
  sup.trapExit(true);
  const me = self();
  if ((!al_truthy(acr_otp____acr_rt_pid_alive(srv)))) {
    send(caller, AcrOtp__GenCallFailed(ref));
    return sym("noproc");
  } else {
    send(srv, AcrOtp__GenCall(ref, me, req));
    sup.link(srv);
    const early = (() => {
      const __xar_msg = recvTimeout(0n); // recv-match
      if (__xar_msg === null) {
        return null;
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrOtp__GenCallReply")) {
          const r2 = __xar_m.ref;
          const reply = __xar_m.val;
          if ((r2 === ref)) {
            return cons(true, reply);
          }
        }
        return null;
      }
    })();
    if ((!(early === null))) {
      sup.unlink(srv);
      send(caller, AcrOtp__GenCallReply(ref, tail(early)));
      return sym("done");
    } else {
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
        const late = (() => {
          const __xar_msg = recvTimeout(0n); // recv-match
          if (__xar_msg === null) {
            return null;
          } else {
            const __xar_m = __xar_msg[1];
            if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrOtp__GenCallReply")) {
              const r2 = __xar_m.ref;
              const reply = __xar_m.val;
              if ((r2 === ref)) {
                return cons(true, reply);
              }
            }
            return null;
          }
        })();
        if ((late === null)) {
          send(caller, AcrOtp__GenCallFailed(ref));
        } else {
          send(caller, AcrOtp__GenCallReply(ref, tail(late)));
        }
        return sym("noproc");
      } else {
        const got = acr_otp__genProxyWait(srv, ref, mref, timeoutMs);
        if ((mref > 0n)) {
          acr_otp__otpDemonitor(mref);
        } else {
          sup.unlink(srv);
        }
        if ((got === null)) {
          send(caller, AcrOtp__GenCallFailed(ref));
        } else {
          send(caller, AcrOtp__GenCallReply(ref, tail(got)));
        }
        return sym("done");
      }
    }
  }
}

/**
 * Synchronous call with crash fast-fail and timeout; a monitored one-shot proxy keeps the server's
 * monitor list bounded, absorbs late replies, and fast-fails if sending the request fails.
 */
/** @template Q, R, K @param {Pid<AcrOtp__GenMsg<Q, R, K>>} srv @param {Q} req @param {bigint} timeoutMs @caps (!io !actors) @returns {(R | null)} */
function acr_otp__genCall(srv, req, timeoutMs) {
  if ((!al_truthy(acr_otp____acr_rt_pid_alive(srv)))) {
    return null;
  } else {
    acr_otp__genFlushStale();
    const me = self();
    const ref_2 = acr_otp__otpFreshRef();
    const tms = ((timeoutMs < 0n) ? -1n : acr_otp__otpClampMs(timeoutMs));
    const proxy = spawn(
      (() => {
        return acr_otp__genCallProxy(srv, req, ref_2, me, tms);
      }),
      null
    );
    monitor(proxy);
    return acr_otp__recvMatchOpt(tms, al_wrap((tms + 2000n)), null, (AcrOtp__GenCallReply(r2, reply))(
      _when,
      al_bool((r2 === ref_2)),
      acr_otp__otpAwaitDown(proxy),
      reply
    ), AcrOtp__GenCallFailed(r2)(_when, al_bool((r2 === ref_2)), acr_otp__otpAwaitDown(proxy), null), [sym("down"), p, _](_when, al_equal(p, proxy), null));
  }
}

/** Asynchronous fire-and-forget cast to a gen-server. */
/** @template Q, R, K @param {Pid<AcrOtp__GenMsg<Q, R, K>>} srv @param {K} msg @caps !actors @returns {boolean} */
function acr_otp__genCast(srv, msg) {
  return send(srv, AcrOtp__GenCast(msg));
}

/**
 * Cleanly stop a gen-server, returning t on stop or already-down and nil on timeout.
 * The single monitor it installs is released when the server exits.
 */
/** @template Q, R, K @param {Pid<AcrOtp__GenMsg<Q, R, K>>} srv @param {bigint} timeoutMs @caps (!io !actors) @returns {boolean} */
function acr_otp__genStop(srv, timeoutMs) {
  acr_otp__genFlushStale();
  const me = self();
  const ref_2 = acr_otp__otpFreshRef();
  const tms = acr_otp__otpClampMs(timeoutMs);
  const mref = monitor(srv);
  send(srv, AcrOtp__GenStop(ref_2, me));
  const how = (() => {
    const __xar_msg = recvTimeout(tms); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrOtp__GenStopped")) {
        const r2 = __xar_m.ref;
        if ((r2 === ref_2)) {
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
    acr_otp__otpDemonitor(al_wrap((mref + 0n)));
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
/** @template M @typedef {{ tag: "AcrOtp__DynSupStarted", ref: bigint, cpid: (Pid<M> | null) } | { tag: "AcrOtp__DynSupTermed", ref: bigint, ok: boolean } | { tag: "AcrOtp__DynSupChildren", ref: bigint, items: readonly [string, Pid<M>][] } | { tag: "AcrOtp__DynSupStopped", ref: bigint }} AcrOtp__DynSupReply */
/** @param {bigint} ref @param {(Pid<M> | null)} cpid @template M @returns {AcrOtp__DynSupReply<M>} */
function AcrOtp__DynSupStarted(ref, cpid) { return { tag: "AcrOtp__DynSupStarted", ref, cpid }; }
/** @param {bigint} ref @param {boolean} ok @template M @returns {AcrOtp__DynSupReply<M>} */
function AcrOtp__DynSupTermed(ref, ok) { return { tag: "AcrOtp__DynSupTermed", ref, ok }; }
/** @param {bigint} ref @param {readonly [string, Pid<M>][]} items @template M @returns {AcrOtp__DynSupReply<M>} */
function AcrOtp__DynSupChildren(ref, items) { return { tag: "AcrOtp__DynSupChildren", ref, items }; }
/** @param {bigint} ref @template M @returns {AcrOtp__DynSupReply<M>} */
function AcrOtp__DynSupStopped(ref) { return { tag: "AcrOtp__DynSupStopped", ref }; }

/** Command messages accepted by a dynamic supervisor actor. */
/** @template M @typedef {{ tag: "AcrOtp__DynSupStartChild", ref: bigint, replyTo: Pid<AcrOtp__DynSupReply<M>>, id: string } | { tag: "AcrOtp__DynSupTermChild", ref: bigint, replyTo: Pid<AcrOtp__DynSupReply<M>>, id: string } | { tag: "AcrOtp__DynSupWhichChildren", ref: bigint, replyTo: Pid<AcrOtp__DynSupReply<M>> } | { tag: "AcrOtp__DynSupStop", ref: bigint, replyTo: Pid<AcrOtp__DynSupReply<M>> } | { tag: "AcrOtp__DynSupChildLinked", cpid: Pid<M> }} AcrOtp__DynSupCmd */
/** @param {bigint} ref @param {Pid<AcrOtp__DynSupReply<M>>} replyTo @param {string} id @template M @returns {AcrOtp__DynSupCmd<M>} */
function AcrOtp__DynSupStartChild(ref, replyTo, id) { return { tag: "AcrOtp__DynSupStartChild", ref, replyTo, id }; }
/** @param {bigint} ref @param {Pid<AcrOtp__DynSupReply<M>>} replyTo @param {string} id @template M @returns {AcrOtp__DynSupCmd<M>} */
function AcrOtp__DynSupTermChild(ref, replyTo, id) { return { tag: "AcrOtp__DynSupTermChild", ref, replyTo, id }; }
/** @param {bigint} ref @param {Pid<AcrOtp__DynSupReply<M>>} replyTo @template M @returns {AcrOtp__DynSupCmd<M>} */
function AcrOtp__DynSupWhichChildren(ref, replyTo) { return { tag: "AcrOtp__DynSupWhichChildren", ref, replyTo }; }
/** @param {bigint} ref @param {Pid<AcrOtp__DynSupReply<M>>} replyTo @template M @returns {AcrOtp__DynSupCmd<M>} */
function AcrOtp__DynSupStop(ref, replyTo) { return { tag: "AcrOtp__DynSupStop", ref, replyTo }; }
/** @param {Pid<M>} cpid @template M @returns {AcrOtp__DynSupCmd<M>} */
function AcrOtp__DynSupChildLinked(cpid) { return { tag: "AcrOtp__DynSupChildLinked", cpid }; }

/**
 * Supervisor bookkeeping: live children by id, children whose kill was not yet confirmed, and
 * the restart timestamps inside the sliding intensity window.
 */
/** @template M */
class AcrOtp__DsupState {
  constructor(children, zombies, restartTs, maxRestarts, maxSeconds) {
    this.children = children;
    this.zombies = zombies;
    this.restartTs = restartTs;
    this.maxRestarts = maxRestarts;
    this.maxSeconds = maxSeconds;
    Object.freeze(this);
  }
}

/** Prune restart timestamps strictly older than window-ns relative to now (overflow-proof age check). */
// local
/** @param {readonly bigint[]} ts @param {bigint} now @param {bigint} windowNs @param {readonly bigint[]} acc @returns {readonly bigint[]} */
function acr_otp__dsupPruneTs(ts, now, windowNs, acc) {
  if ((ts === null)) {
    return reverse(acc);
  } else if ((al_wrap((now - head(ts))) <= windowNs)) {
    return acr_otp__dsupPruneTs(tail(ts), now, windowNs, cons(head(ts), acc));
  } else {
    return acr_otp__dsupPruneTs(tail(ts), now, windowNs, acc);
  }
}

/**
 * Spawn a child that links itself to the supervisor and confirms the link before running its body,
 * preventing both spurious noproc reports on fast normal exit and unlinked ghost children if killed
 * immediately after dyn-sup-start-child returns.
 */
// local
/** @template M, R @param {Pid<AcrOtp__DynSupCmd<M>>} supSelf @param {((a0: string) => R)} body @param {string} cid @caps (!actors !ef) @returns {Pid<M>} */
function acr_otp__dsupSpawnChild(supSelf, body, cid) {
  const c = spawn(
    (() => {
      sup.link(supSelf);
      {
        const me = self();
        send(supSelf, AcrOtp__DynSupChildLinked(me));
      }
      return body(cid);
    }),
    null
  );
  const __xar_msg = recvTimeout(5000n); // recv-match
  if (__xar_msg === null) {
    return c;
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrOtp__DynSupChildLinked")) {
      const p = __xar_m.cpid;
      if (al_equal(p, c)) {
        return c;
      }
    }
    return null;
  }
}

/** Await 'down for every pid in the map until the shared deadline; returns the pids still alive. */
// local
/** @template M @param {ReadonlyMap<Pid<M>, boolean>} waiting @param {bigint} deadlineNs @caps (!io !actors) @returns {ReadonlyMap<Pid<M>, boolean>} */
function acr_otp__dsupAwaitDowns(waiting, deadlineNs) {
  if ((al_len(waiting) === 0n)) {
    return waiting;
  } else {
    const rem = al_wrap((deadlineNs - sysTimeNs()));
    if ((rem <= 0n)) {
      return waiting;
    } else {
      const remMs = al_wrap((1n + al_wrap(al_div(al_wrap((rem - 1n)), 1000000n))));
      const __xar_msg = recvTimeout(remMs); // recv-match
      if (__xar_msg === null) {
        return waiting;
      } else {
        const __xar_m = __xar_msg[1];
        if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
          const p = head(tail(__xar_m));
          if ((al_truthy(pidp(p)) && waiting.has(p))) {
            return acr_otp__dsupAwaitDowns(mapDel(waiting, p), deadlineNs);
          }
        }
        return null;
      }
    }
  }
}

/** Monitor and kill every child pid without waiting, collecting the pids that owe a 'down. */
// local
/** @template M @param {readonly Pid<M>[]} pids @param {ReadonlyMap<Pid<M>, boolean>} acc @caps !actors @returns {ReadonlyMap<Pid<M>, boolean>} */
function acr_otp__dsupKillPids(pids, acc) {
  if ((pids === null)) {
    return acc;
  } else {
    const p = head(pids);
    monitor(p);
    sup.exitActor(p, sym("kill"));
    return acr_otp__dsupKillPids(tail(pids), mapPut(acc, p, true));
  }
}

/** Collect the pid values of a children map. */
// local
/** @template M @param {readonly string[]} ks @param {ReadonlyMap<string, Pid<M>>} ch @param {readonly Pid<M>[]} acc @returns {readonly Pid<M>[]} */
function acr_otp__dsupPidsOf(ks, ch, acc) {
  if ((ks === null)) {
    return acc;
  } else {
    return acr_otp__dsupPidsOf(tail(ks), ch, cons((ch.get(head(ks)) ?? null), acc));
  }
}

/** Kill all children concurrently and wait for them under one shared deadline; t when all died. */
// local
/** @template M @param {ReadonlyMap<string, Pid<M>>} ch @param {bigint} timeoutMs @caps (!io !actors) @returns {boolean} */
function acr_otp__dsupKillAll(ch, timeoutMs) {
  const tms = acr_otp__otpClampMs(timeoutMs);
  const waiting = acr_otp__dsupKillPids(acr_otp__dsupPidsOf(mapKeys(ch), ch, null), new Map());
  const left = acr_otp__dsupAwaitDowns(waiting, al_wrap((sysTimeNs() + al_wrap((tms * 1000000n)))));
  return al_bool((al_len(left) === 0n));
}

/** Kill both live children and unreaped zombies concurrently under one shared deadline. */
// local
/** @template M @param {ReadonlyMap<string, Pid<M>>} ch @param {ReadonlyMap<string, Pid<M>>} zs @param {bigint} timeoutMs @caps (!io !actors) @returns {boolean} */
function acr_otp__dsupKillBoth(ch, zs, timeoutMs) {
  const tms = acr_otp__otpClampMs(timeoutMs);
  const allPids = acr_otp__dsupPidsOf(mapKeys(zs), zs, acr_otp__dsupPidsOf(mapKeys(ch), ch, null));
  const waiting = acr_otp__dsupKillPids(allPids, new Map());
  const left = acr_otp__dsupAwaitDowns(waiting, al_wrap((sysTimeNs() + al_wrap((tms * 1000000n)))));
  return al_bool((al_len(left) === 0n));
}

/** Collect (pair id pid) entries from the children map tail-recursively. */
// local
/** @template M @param {readonly string[]} ks @param {ReadonlyMap<string, Pid<M>>} ch @param {readonly [string, Pid<M>][]} acc @returns {readonly [string, Pid<M>][]} */
function acr_otp__dsupChildrenList(ks, ch, acc) {
  if ((ks === null)) {
    return reverse(acc);
  } else {
    const k = head(ks);
    return acr_otp__dsupChildrenList(tail(ks), ch, cons(cons(k, (ch.get(k) ?? null)), acc));
  }
}

/** Find the child id whose pid matches dead-pid, or nil. */
// local
/** @template M @param {readonly string[]} ks @param {ReadonlyMap<string, Pid<M>>} ch @param {Pid<M>} deadPid @returns {(string | null)} */
function acr_otp__dsupFindIdByPid(ks, ch, deadPid) {
  if ((ks === null)) {
    return null;
  } else if (al_equal((ch.get(head(ks)) ?? null), deadPid)) {
    return head(ks);
  } else {
    return acr_otp__dsupFindIdByPid(tail(ks), ch, deadPid);
  }
}

/** Copy a supervisor state with new children and zombie maps. */
// local
/** @template M @param {AcrOtp__DsupState<M>} st @param {ReadonlyMap<string, Pid<M>>} ch @param {ReadonlyMap<string, Pid<M>>} zs @returns {AcrOtp__DsupState<M>} */
function acr_otp__dsupWith(st, ch, zs) {
  return acr_otp__makeDsupstate(
    ch,
    zs,
    acr_otp__dsupstateRestartTs(st),
    acr_otp__dsupstateMaxRestarts(st),
    acr_otp__dsupstateMaxSeconds(st)
  );
}

/** Forget a zombie child once its exit or down notice proves it is gone. */
// local
/** @template M @param {AcrOtp__DsupState<M>} st @param {Pid<M>} dead @returns {AcrOtp__DsupState<M>} */
function acr_otp__dsupReapZombie(st, dead) {
  const zs = acr_otp__dsupstateZombies(st);
  const zid = acr_otp__dsupFindIdByPid(mapKeys(zs), zs, dead);
  if ((zid === null)) {
    return st;
  } else {
    return acr_otp__dsupWith(st, acr_otp__dsupstateChildren(st), mapDel(zs, zid));
  }
}

/** Dynamic supervisor loop with captured child body closure for child (re)spawning. */
// local
/** @template M, R @param {((a0: string) => R)} body @param {AcrOtp__DsupState<M>} st @caps (!io !actors !ef) @returns {string} */
function acr_otp__dsupLoop(body, st) {
  const me = self();
  const children = acr_otp__dsupstateChildren(st);
  const zombies = acr_otp__dsupstateZombies(st);
  const __xar_msg = recv(); // recv-match
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrOtp__DynSupStartChild")) {
    const ref_2 = __xar_msg.ref;
    const from = __xar_msg.replyTo;
    const cid = __xar_msg.id;
    if ((children.has(cid) || zombies.has(cid))) {
      send(from, AcrOtp__DynSupStarted(ref_2, null));
      return acr_otp__dsupLoop(body, st);
    } else {
      const cpid = acr_otp__dsupSpawnChild(me, body, cid);
      send(from, AcrOtp__DynSupStarted(ref_2, cpid));
      return acr_otp__dsupLoop(body, acr_otp__dsupWith(st, mapPut(children, cid, cpid), zombies));
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrOtp__DynSupTermChild")) {
    const ref_2 = __xar_msg.ref;
    const from = __xar_msg.replyTo;
    const cid = __xar_msg.id;
    if ((!children.has(cid))) {
      send(from, AcrOtp__DynSupTermed(ref_2, null));
      return acr_otp__dsupLoop(body, st);
    } else {
      const cpid = (children.get(cid) ?? null);
      const dead = acr_otp__dsupKillAll(mapPut(new Map(), cid, cpid), 5000n);
      send(from, AcrOtp__DynSupTermed(ref_2, dead));
      return acr_otp__dsupLoop(body, acr_otp__dsupWith(st, mapDel(children, cid), (al_truthy(dead) ? zombies : mapPut(zombies, cid, cpid))));
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrOtp__DynSupWhichChildren")) {
    const ref_2 = __xar_msg.ref;
    const from = __xar_msg.replyTo;
    send(
      from,
      AcrOtp__DynSupChildren(ref_2, acr_otp__dsupChildrenList(mapKeys(children), children, null))
    );
    return acr_otp__dsupLoop(body, st);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrOtp__DynSupStop")) {
    const ref_2 = __xar_msg.ref;
    const from = __xar_msg.replyTo;
    acr_otp__dsupKillBoth(children, zombies, 5000n);
    send(from, AcrOtp__DynSupStopped(ref_2));
    return sym("stopped");
  }
  if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
    const deadPid = head(tail(__xar_msg));
    return acr_otp__dsupLoop(body, (al_truthy(pidp(deadPid)) ? acr_otp__dsupReapZombie(st, deadPid) : st));
  }
  if ((isPair(__xar_msg) && (head(__xar_msg) === sym("exit")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
    const deadPid = head(tail(__xar_msg));
    const reason = head(tail(tail(__xar_msg)));
    const cid = (
      al_truthy(pidp(deadPid))
        ? acr_otp__dsupFindIdByPid(mapKeys(children), children, deadPid)
        : null
    );
    if ((cid === null)) {
      return acr_otp__dsupLoop(body, (al_truthy(pidp(deadPid)) ? acr_otp__dsupReapZombie(st, deadPid) : st));
    } else if (al_eq(reason, sym("normal"))) {
      return acr_otp__dsupLoop(body, acr_otp__dsupWith(st, mapDel(children, cid), zombies));
    } else {
      const now = sysTimeNs();
      const winSec = (() => {
        const s0 = acr_otp__dsupstateMaxSeconds(st);
        if ((s0 < 1n)) {
          return 1n;
        } else if ((s0 > 1000000000n)) {
          return 1000000000n;
        } else {
          return s0;
        }
      })();
      const windowNs = al_wrap((winSec * 1000000000n));
      const recent = cons(now, acr_otp__dsupPruneTs(acr_otp__dsupstateRestartTs(st), now, windowNs, null));
      if ((al_len(recent) > acr_otp__dsupstateMaxRestarts(st))) {
        acr_otp__dsupKillBoth(mapDel(children, cid), zombies, 5000n);
        return sym("max-restarts");
      } else {
        const newPid = acr_otp__dsupSpawnChild(me, body, cid);
        return acr_otp__dsupLoop(body, acr_otp__makeDsupstate(
          mapPut(children, cid, newPid),
          zombies,
          recent,
          acr_otp__dsupstateMaxRestarts(st),
          acr_otp__dsupstateMaxSeconds(st)
        ));
      }
    }
  }
  return acr_otp__dsupLoop(body, st);
}

/**
 * Spawn a dynamic supervisor whose children run child-body (given the child id) under a sliding
 * restart-intensity window; each child is linked to the supervisor before its body starts.
 */
/** @template M, R @param {bigint} maxRestarts @param {bigint} maxSeconds @param {((a0: string) => R)} childBody @caps (!io !actors !ef) @returns {Pid<AcrOtp__DynSupCmd<M>>} */
function acr_otp__dynSupStart(maxRestarts, maxSeconds, childBody) {
  if ((maxRestarts < 0n)) {
    throw new Error(("dyn-sup: max-restarts must be >= 0, got: " + al_str(maxRestarts)));
  } else if ((maxSeconds < 1n)) {
    throw new Error(("dyn-sup: max-seconds must be >= 1, got: " + al_str(maxSeconds)));
  } else {
    const wsec = ((maxSeconds > 1000000000n) ? 1000000000n : maxSeconds);
    return spawn(
      (() => {
        sup.trapExit(true);
        return acr_otp__dsupLoop(childBody, acr_otp__makeDsupstate(new Map(), new Map(), null, maxRestarts, wsec));
      }),
      null
    );
  }
}

/** Discard dynamic-supervisor replies left over from earlier timed-out calls. */
// local
/** @template M @caps !actors @returns {boolean} */
function acr_otp__dsupFlushStale() {
  const __xar_msg = recvTimeout(0n); // recv-match
  if (__xar_msg === null) {
    return true;
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrOtp__DynSupStarted")) {
      return acr_otp__dsupFlushStale();
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrOtp__DynSupTermed")) {
      return acr_otp__dsupFlushStale();
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrOtp__DynSupChildren")) {
      return acr_otp__dsupFlushStale();
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrOtp__DynSupStopped")) {
      return acr_otp__dsupFlushStale();
    }
    return null;
  }
}

/** Emit a synchronous dynamic-supervisor RPC: fast-fail if dead, flush stale replies, match on fresh ref. */
// macro
function acr_otp__dsupRpc(supPid, msgCtor, msgArgs, replyCtor, hasVal) {
  const replyPat = (al_truthy(hasVal) ? [replyCtor, sym("r2"), sym("val")] : [replyCtor, sym("r2")]);
  const replyRes = (al_truthy(hasVal) ? sym("val") : true);
  return [
    sym("if"),
    [sym("not"), [sym("__acr_rt_pid_alive"), supPid]],
    null,
    [
      sym("progn"),
      [sym("dsup-flush-stale")],
      [
        sym("let*"),
        [
          [[sym("me"), [sym("pid"), [sym("dynsupreply"), sym("m")]]], [sym("self")]],
          [sym("ref"), [sym("otp-fresh-ref")]]
        ],
        [sym("send"), supPid, cons(msgCtor, cons(sym("ref"), cons(sym("me"), msgArgs)))],
        [
          sym("recv-match"),
          [replyPat, sym(":when"), [sym("fx="), sym("r2"), sym("ref")], replyRes],
          [[sym(":after"), 10000n], null]
        ]
      ]
    ]
  ];
}

/** Request the dynamic supervisor to start a new child by id; nil if the id is taken or still dying. */
/** @template M @param {Pid<AcrOtp__DynSupCmd<M>>} supPid @param {string} id @caps (!io !actors) @returns {(Pid<M> | null)} */
function acr_otp__dynSupStartChild(supPid, id) {
  return acr_otp__dsupRpc(supPid, acr_otp__dynsupstartchild, id(), acr_otp__dynsupstarted, true);
}

/** Terminate a child by id; t only when its death was confirmed, nil if unknown or not yet dead. */
/** @template M @param {Pid<AcrOtp__DynSupCmd<M>>} supPid @param {string} id @caps (!io !actors) @returns {boolean} */
function acr_otp__dynSupTerminateChild(supPid, id) {
  return acr_otp__dsupRpc(supPid, acr_otp__dynsuptermchild, id(), acr_otp__dynsuptermed, true);
}

/** Query the dynamic supervisor for the current list of children as (list (pair sym pid)). */
/** @template M @param {Pid<AcrOtp__DynSupCmd<M>>} supPid @caps (!io !actors) @returns {readonly [string, Pid<M>][]} */
function acr_otp__dynSupWhichChildren(supPid) {
  return acr_otp__dsupRpc(supPid, acr_otp__dynsupwhichchildren, null, acr_otp__dynsupchildren, true);
}

/** Cleanly stop the dynamic supervisor, killing all children concurrently (5 s shared deadline). */
/** @template M @param {Pid<AcrOtp__DynSupCmd<M>>} supPid @caps (!io !actors) @returns {boolean} */
function acr_otp__dynSupStop(supPid) {
  return acr_otp__dsupRpc(supPid, acr_otp__dynsupstop, null, acr_otp__dynsupstopped, null);
}

/** Reply messages sent from a task pool back to a submitter (TpFull: queue at max-pending). */
/** @template R @typedef {{ tag: "AcrOtp__TpResult", ref: bigint, val: R } | { tag: "AcrOtp__TpError", ref: bigint } | { tag: "AcrOtp__TpFull", ref: bigint }} AcrOtp__TaskPoolReply */
/** @param {bigint} ref @param {R} val @template R @returns {AcrOtp__TaskPoolReply<R>} */
function AcrOtp__TpResult(ref, val) { return { tag: "AcrOtp__TpResult", ref, val }; }
/** @param {bigint} ref @template R @returns {AcrOtp__TaskPoolReply<R>} */
function AcrOtp__TpError(ref) { return { tag: "AcrOtp__TpError", ref }; }
/** @param {bigint} ref @template R @returns {AcrOtp__TaskPoolReply<R>} */
function AcrOtp__TpFull(ref) { return { tag: "AcrOtp__TpFull", ref }; }

/** Pending task entry waiting in the pool queue; deadline is absolute sys-time-ns (0 = none). */
/** @template A, R */
class AcrOtp__TpPending {
  constructor(ref, caller, arg, deadline) {
    this.ref = ref;
    this.caller = caller;
    this.arg = arg;
    this.deadline = deadline;
    Object.freeze(this);
  }
}

/** In-flight task metadata tracked per busy worker for crash fast-fail and completion checks. */
/** @template R */
class AcrOtp__TpInFlight {
  constructor(ref, caller) {
    this.ref = ref;
    this.caller = caller;
    Object.freeze(this);
  }
}

/** Command messages accepted by a task-pool worker actor. */
/** @template A, R @typedef {{ tag: "AcrOtp__TpRunTask", ref: bigint, caller: Pid<AcrOtp__TaskPoolReply<R>>, arg: A } | { tag: "AcrOtp__TpWorkerStop" }} AcrOtp__TpWorkerCmd */
/** @param {bigint} ref @param {Pid<AcrOtp__TaskPoolReply<R>>} caller @param {A} arg @template A, R @returns {AcrOtp__TpWorkerCmd<A, R>} */
function AcrOtp__TpRunTask(ref, caller, arg) { return { tag: "AcrOtp__TpRunTask", ref, caller, arg }; }
/** @template A, R @returns {AcrOtp__TpWorkerCmd<A, R>} */
function AcrOtp__TpWorkerStop() { return { tag: "AcrOtp__TpWorkerStop" }; }

/** Command messages accepted by a task-pool dispatcher actor. */
/** @template A, R @typedef {{ tag: "AcrOtp__TpSubmit", ref: bigint, caller: Pid<AcrOtp__TaskPoolReply<R>>, arg: A, deadline: bigint } | { tag: "AcrOtp__TpDone", ref: bigint, caller: Pid<AcrOtp__TaskPoolReply<R>>, val: R, worker: Pid<AcrOtp__TpWorkerCmd<A, R>> } | { tag: "AcrOtp__TpPoolStop" }} AcrOtp__TaskPoolCmd */
/** @param {bigint} ref @param {Pid<AcrOtp__TaskPoolReply<R>>} caller @param {A} arg @param {bigint} deadline @template A, R @returns {AcrOtp__TaskPoolCmd<A, R>} */
function AcrOtp__TpSubmit(ref, caller, arg, deadline) { return { tag: "AcrOtp__TpSubmit", ref, caller, arg, deadline }; }
/** @param {bigint} ref @param {Pid<AcrOtp__TaskPoolReply<R>>} caller @param {R} val @param {Pid<AcrOtp__TpWorkerCmd<A, R>>} worker @template A, R @returns {AcrOtp__TaskPoolCmd<A, R>} */
function AcrOtp__TpDone(ref, caller, val, worker) { return { tag: "AcrOtp__TpDone", ref, caller, val, worker }; }
/** @template A, R @returns {AcrOtp__TaskPoolCmd<A, R>} */
function AcrOtp__TpPoolStop() { return { tag: "AcrOtp__TpPoolStop" }; }

/** Dispatcher state: idle and all workers, busy assignments, and a bounded two-list FIFO queue. */
/** @template A, R */
class AcrOtp__TpState {
  constructor(idle, all, busy, front, back, npend, maxPend) {
    this.idle = idle;
    this.all = all;
    this.busy = busy;
    this.front = front;
    this.back = back;
    this.npend = npend;
    this.maxPend = maxPend;
    Object.freeze(this);
  }
}

/** Emit a make-tpstate expression replacing only the specified (:field expr) pairs on st. */
// macro
function acr_otp__updTpstate(st, ...updates) {
  const sv = (symbolp(st) ? st : sym("__tp_st"));
  const fields = [
    cons(sym(":idle"), sym("tpstate-idle")),
    cons(sym(":all"), sym("tpstate-all")),
    cons(sym(":busy"), sym("tpstate-busy")),
    cons(sym(":front"), sym("tpstate-front")),
    cons(sym(":back"), sym("tpstate-back")),
    cons(sym(":npend"), sym("tpstate-npend")),
    cons(sym(":max-pend"), sym("tpstate-max-pend"))
  ];
  const findUpd = ((self, f, accFn, us) => {
    if ((us === null)) {
      return [accFn, sv];
    } else if (al_eq(head(head(us)), f)) {
      return head(tail(head(us)));
    } else {
      return self(self, f, accFn, tail(us));
    }
  });
  const args = ((self, fs, acc) => {
    if ((fs === null)) {
      return reverse(acc);
    } else {
      return self(self, tail(fs), cons(findUpd(findUpd, head(head(fs)), tail(head(fs)), updates), acc));
    }
  });
  const form = cons(sym("make-tpstate"), args(args, fields, null));
  if (symbolp(st)) {
    return form;
  } else {
    return [sym("let"), [[sv, st]], form];
  }
}

/** Worker actor loop: executes captured worker-fn on submitted args and reports results to the pool. */
// local
/** @template A, R @param {Pid<AcrOtp__TaskPoolCmd<A, R>>} pool @param {((a0: A) => R)} workerFn @caps (!actors !e) @returns {string} */
function acr_otp__tpWorkerLoop(pool, workerFn) {
  const me = self();
  const __xar_msg = recv(); // recv-match
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrOtp__TpRunTask")) {
    const ref_2 = __xar_msg.ref;
    const caller = __xar_msg.caller;
    const arg = __xar_msg.arg;
    {
      const result = workerFn(arg);
      send(pool, AcrOtp__TpDone(ref_2, caller, result, me));
    }
    return acr_otp__tpWorkerLoop(pool, workerFn);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrOtp__TpWorkerStop")) {
    return sym("stopped");
  }
  return acr_otp__tpWorkerLoop(pool, workerFn);
}

/** Send stop signal to all workers. */
// local
/** @template A, R @param {readonly Pid<AcrOtp__TpWorkerCmd<A, R>>[]} ws @caps !actors @returns {boolean} */
function acr_otp__tpStopWorkers(ws) {
  if ((ws === null)) {
    return true;
  } else {
    send(head(ws), AcrOtp__TpWorkerStop());
    return acr_otp__tpStopWorkers(tail(ws));
  }
}

/** Remove a specific worker pid from a worker list. */
// local
/** @template A, R @param {readonly Pid<AcrOtp__TpWorkerCmd<A, R>>[]} ws @param {Pid<AcrOtp__TpWorkerCmd<A, R>>} target @param {readonly Pid<AcrOtp__TpWorkerCmd<A, R>>[]} acc @returns {readonly Pid<AcrOtp__TpWorkerCmd<A, R>>[]} */
function acr_otp__tpRemoveWorker(ws, target, acc) {
  if ((ws === null)) {
    return reverse(acc);
  } else if (al_equal(head(ws), target)) {
    return acr_otp__tpRemoveWorker(tail(ws), target, acc);
  } else {
    return acr_otp__tpRemoveWorker(tail(ws), target, cons(head(ws), acc));
  }
}

/** True when pid is a member of the worker list. */
// local
/** @template A, R @param {readonly Pid<AcrOtp__TpWorkerCmd<A, R>>[]} ws @param {Pid<AcrOtp__TpWorkerCmd<A, R>>} target @returns {boolean} */
function acr_otp__tpMember(ws, target) {
  if ((ws === null)) {
    return null;
  } else if (al_equal(head(ws), target)) {
    return true;
  } else {
    return acr_otp__tpMember(tail(ws), target);
  }
}

/**
 * Spawn one worker linked to the (exit-trapping) pool, so worker death reaches the pool as an
 * exit message and pool death takes its workers down; links leave no residue on the pool.
 */
// local
/** @template A, R @param {Pid<AcrOtp__TaskPoolCmd<A, R>>} pool @param {((a0: A) => R)} workerFn @caps (!actors !e) @returns {Pid<AcrOtp__TpWorkerCmd<A, R>>} */
function acr_otp__tpSpawnWorker(pool, workerFn) {
  const w = spawn(
    (() => {
      return acr_otp__tpWorkerLoop(pool, workerFn);
    }),
    null
  );
  sup.link(w);
  return w;
}

/** Spawn n linked worker actors, collecting their typed pids. */
// local
/** @template A, R @param {Pid<AcrOtp__TaskPoolCmd<A, R>>} pool @param {((a0: A) => R)} workerFn @param {bigint} n @param {readonly Pid<AcrOtp__TpWorkerCmd<A, R>>[]} acc @caps (!actors !e) @returns {readonly Pid<AcrOtp__TpWorkerCmd<A, R>>[]} */
function acr_otp__tpSpawnWorkers(pool, workerFn, n, acc) {
  if ((n <= 0n)) {
    return acc;
  } else {
    return acr_otp__tpSpawnWorkers(pool, workerFn, al_wrap((n - 1n)), cons(acr_otp__tpSpawnWorker(pool, workerFn), acc));
  }
}

/** Keep only non-expired pending tasks in FIFO order, counting how many survive. */
// local
/** @template A, R @param {readonly AcrOtp__TpPending<A, R>[]} xs @param {bigint} now @param {readonly AcrOtp__TpPending<A, R>[]} acc @param {bigint} n @returns {[readonly AcrOtp__TpPending<A, R>[], bigint]} */
function acr_otp__tpFilterLive(xs, now, acc, n) {
  if ((xs === null)) {
    return cons(reverse(acc), n);
  } else {
    const task = head(xs);
    const dl = acr_otp__tppendingDeadline(task);
    if (((dl > 0n) && (now > dl))) {
      return acr_otp__tpFilterLive(tail(xs), now, acc, n);
    } else {
      return acr_otp__tpFilterLive(tail(xs), now, cons(task, acc), al_wrap((n + 1n)));
    }
  }
}

/** Purge expired entries from both pending lists before enforcing max-pend so dead tasks cannot cause TpFull. */
// local
/** @template A, R @param {AcrOtp__TpState<A, R>} st @param {bigint} now @returns {AcrOtp__TpState<A, R>} */
function acr_otp__tpPurgeExpired(st, now) {
  const all = append(acr_otp__tpstateFront(st), reverse(acr_otp__tpstateBack(st)));
  const kept = acr_otp__tpFilterLive(all, now, null, 0n);
  return acr_otp__updTpstate(st, _front(head(kept)), _back(null), _npend(tail(kept)));
}

/**
 * Pop the next pending task whose caller has not given up, dropping expired ones; returns
 * (pair task-or-nil state).
 */
// local
/** @template A, R @param {AcrOtp__TpState<A, R>} st @caps !io @returns {[(AcrOtp__TpPending<A, R> | null), AcrOtp__TpState<A, R>]} */
function acr_otp__tpPopLive(st) {
  const front = acr_otp__tpstateFront(st);
  const back = acr_otp__tpstateBack(st);
  if (((front === null) && (back === null))) {
    return cons(null, st);
  } else if ((front === null)) {
    return acr_otp__tpPopLive(acr_otp__updTpstate(st, _front(reverse(back)), _back(null)));
  } else {
    const task = head(front);
    const dl = acr_otp__tppendingDeadline(task);
    const st1 = acr_otp__updTpstate(st, _front(tail(front)), _npend(al_wrap((acr_otp__tpstateNpend(st) - 1n))));
    if (((dl > 0n) && (sysTimeNs() > dl))) {
      return acr_otp__tpPopLive(st1);
    } else {
      return cons(task, st1);
    }
  }
}

/** Give worker w the next live pending task, or return it to the idle list when the queue is empty. */
// local
/** @template A, R @param {AcrOtp__TpState<A, R>} st @param {Pid<AcrOtp__TpWorkerCmd<A, R>>} w @caps (!io !actors) @returns {AcrOtp__TpState<A, R>} */
function acr_otp__tpAssign(st, w) {
  const popped = acr_otp__tpPopLive(st);
  const task = head(popped);
  const st1 = tail(popped);
  if ((task === null)) {
    return acr_otp__updTpstate(st1, _idle(cons(w, acr_otp__tpstateIdle(st1))));
  } else {
    send(
      w,
      AcrOtp__TpRunTask(
        acr_otp__tppendingRef(task),
        acr_otp__tppendingCaller(task),
        acr_otp__tppendingArg(task)
      )
    );
    return acr_otp__updTpstate(st1, _busy(mapPut(acr_otp__tpstateBusy(st1), w, acr_otp__makeTpinflight(acr_otp__tppendingRef(task), acr_otp__tppendingCaller(task)))));
  }
}

/** Reply TpError to every queued caller. */
// local
/** @template A, R @param {readonly AcrOtp__TpPending<A, R>[]} ps @caps !actors @returns {boolean} */
function acr_otp__tpFailPending(ps) {
  if ((ps === null)) {
    return true;
  } else {
    send(acr_otp__tppendingCaller(head(ps)), AcrOtp__TpError(acr_otp__tppendingRef(head(ps))));
    return acr_otp__tpFailPending(tail(ps));
  }
}

/** Reply TpError to every caller with a task in flight. */
// local
/** @template A, R @param {readonly Pid<AcrOtp__TpWorkerCmd<A, R>>[]} ks @param {ReadonlyMap<Pid<AcrOtp__TpWorkerCmd<A, R>>, AcrOtp__TpInFlight<R>>} busy @caps !actors @returns {boolean} */
function acr_otp__tpFailBusy(ks, busy) {
  if ((ks === null)) {
    return true;
  } else {
    const inf = (busy.get(head(ks)) ?? null);
    send(acr_otp__tpinflightCaller(inf), AcrOtp__TpError(acr_otp__tpinflightRef(inf)));
    return acr_otp__tpFailBusy(tail(ks), busy);
  }
}

/**
 * Pool dispatcher recv-match TCO loop: bounded admission, validated completions, and replacement
 * of any dead worker (busy or idle) so capacity is never lost.
 */
// local
/** @template A, R @param {Pid<AcrOtp__TaskPoolCmd<A, R>>} poolSelf @param {((a0: A) => R)} workerFn @param {AcrOtp__TpState<A, R>} st @caps (!io !actors !e) @returns {string} */
function acr_otp__tpPoolLoop(poolSelf, workerFn, st) {
  const idle = acr_otp__tpstateIdle(st);
  const busy = acr_otp__tpstateBusy(st);
  const __xar_msg = recv(); // recv-match
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrOtp__TpSubmit")) {
    const ref_2 = __xar_msg.ref;
    const caller = __xar_msg.caller;
    const arg = __xar_msg.arg;
    const dl = __xar_msg.deadline;
    const now = sysTimeNs();
    if (((dl > 0n) && (now > dl))) {
      return acr_otp__tpPoolLoop(poolSelf, workerFn, st);
    } else if ((!(idle === null))) {
      const w = head(idle);
      send(w, AcrOtp__TpRunTask(ref_2, caller, arg));
      return acr_otp__tpPoolLoop(poolSelf, workerFn, acr_otp__updTpstate(st, _idle(tail(idle)), _busy(mapPut(busy, w, acr_otp__makeTpinflight(ref_2, caller)))));
    } else {
      const st1 = (
        (acr_otp__tpstateNpend(st) >= acr_otp__tpstateMaxPend(st))
          ? acr_otp__tpPurgeExpired(st, now)
          : st
      );
      if ((acr_otp__tpstateNpend(st1) >= acr_otp__tpstateMaxPend(st1))) {
        send(caller, AcrOtp__TpFull(ref_2));
        return acr_otp__tpPoolLoop(poolSelf, workerFn, st1);
      } else {
        return acr_otp__tpPoolLoop(poolSelf, workerFn, acr_otp__updTpstate(st1, _back(cons(acr_otp__makeTppending(ref_2, caller, arg, dl), acr_otp__tpstateBack(st1))), _npend(al_wrap((acr_otp__tpstateNpend(st1) + 1n)))));
      }
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrOtp__TpDone")) {
    const ref_2 = __xar_msg.ref;
    const caller = __xar_msg.caller;
    const result = __xar_msg.val;
    const workerPid = __xar_msg.worker;
    if ((busy.has(workerPid) &&
      (acr_otp__tpinflightRef((busy.get(workerPid) ?? null)) === ref_2) &&
      al_equal(acr_otp__tpinflightCaller((busy.get(workerPid) ?? null)), caller))) {
      send(caller, AcrOtp__TpResult(ref_2, result));
      return acr_otp__tpPoolLoop(poolSelf, workerFn, acr_otp__tpAssign(acr_otp__updTpstate(st, _busy(mapDel(busy, workerPid))), workerPid));
    } else {
      return acr_otp__tpPoolLoop(poolSelf, workerFn, st);
    }
  }
  if ((isPair(__xar_msg) && (head(__xar_msg) === sym("exit")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
    const deadW = head(tail(__xar_msg));
    if ((al_truthy(pidp(deadW)) && al_truthy(acr_otp__tpMember(acr_otp__tpstateAll(st), deadW)))) {
      const busy1 = (
        busy.has(deadW)
          ? (() => {
            const inf = (busy.get(deadW) ?? null);
            send(acr_otp__tpinflightCaller(inf), AcrOtp__TpError(acr_otp__tpinflightRef(inf)));
            return mapDel(busy, deadW);
          })()
          : busy
      );
      const idle1 = acr_otp__tpRemoveWorker(idle, deadW, null);
      const all1 = acr_otp__tpRemoveWorker(acr_otp__tpstateAll(st), deadW, null);
      const newW = acr_otp__tpSpawnWorker(poolSelf, workerFn);
      return acr_otp__tpPoolLoop(poolSelf, workerFn, acr_otp__tpAssign(acr_otp__updTpstate(st, _idle(idle1), _all(cons(newW, all1)), _busy(busy1)), newW));
    } else {
      return acr_otp__tpPoolLoop(poolSelf, workerFn, st);
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrOtp__TpPoolStop")) {
    acr_otp__tpFailBusy(mapKeys(busy), busy);
    acr_otp__tpFailPending(acr_otp__tpstateFront(st));
    acr_otp__tpFailPending(reverse(acr_otp__tpstateBack(st)));
    acr_otp__tpStopWorkers(acr_otp__tpstateAll(st));
    return sym("stopped");
  }
  return acr_otp__tpPoolLoop(poolSelf, workerFn, st);
}

/**
 * Start a task pool with at least 1 worker and at most max-pending queued tasks (>= 1);
 * submissions beyond the bound are rejected immediately instead of growing the queue.
 */
/** @template A, R @param {bigint} workers @param {bigint} maxPending @param {((a0: A) => R)} workerFn @caps (!io !actors !e) @returns {Pid<AcrOtp__TaskPoolCmd<A, R>>} */
function acr_otp__taskPoolStartOpts(workers, maxPending, workerFn) {
  const n = ((workers < 1n) ? 1n : workers);
  const cap = ((maxPending < 1n) ? 1n : maxPending);
  return spawn(
    (() => {
      sup.trapExit(true);
      const me = self();
      const ws = acr_otp__tpSpawnWorkers(me, workerFn, n, null);
      return acr_otp__tpPoolLoop(me, workerFn, acr_otp__makeTpstate(ws, ws, new Map(), null, null, 0n, cap));
    }),
    null
  );
}

/** Start a task pool with at least 1 worker green actor and the default 1024-task queue bound. */
/** @template A, R @param {bigint} workers @param {((a0: A) => R)} workerFn @caps (!io !actors !e) @returns {Pid<AcrOtp__TaskPoolCmd<A, R>>} */
function acr_otp__taskPoolStart(workers, workerFn) {
  return acr_otp__taskPoolStartOpts(workers, 1024n, workerFn);
}

/** Discard task-pool replies left over from earlier timed-out submissions (submits are synchronous). */
// local
/** @template R @caps !actors @returns {boolean} */
function acr_otp__tpFlushStale() {
  const __xar_msg = recvTimeout(0n); // recv-match
  if (__xar_msg === null) {
    return true;
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrOtp__TpResult")) {
      return acr_otp__tpFlushStale();
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrOtp__TpError")) {
      return acr_otp__tpFlushStale();
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrOtp__TpFull")) {
      return acr_otp__tpFlushStale();
    }
    return null;
  }
}

/** Wait in a task-pool submit proxy for the pool reply, pool exit (link/monitor), or timeout. */
// local
/** @template A, R @param {Pid<AcrOtp__TaskPoolCmd<A, R>>} pool @param {bigint} ref @param {bigint} mref @param {bigint} timeoutMs @caps (!io !actors) @returns {AcrOtp__TaskPoolReply<R>} */
function acr_otp__tpProxyWait(pool, ref, mref, timeoutMs) {
  return acr_otp__recvMatchOpt(timeoutMs, timeoutMs, AcrOtp__TpError(ref), (AcrOtp__TpResult(r2, result))(_when, al_bool((r2 === ref)), AcrOtp__TpResult(ref, result)), AcrOtp__TpError(r2)(_when, al_bool((r2 === ref)), AcrOtp__TpError(ref)), AcrOtp__TpFull(r2)(_when, al_bool((r2 === ref)), AcrOtp__TpFull(ref)), [sym("exit"), p, _](_when, al_equal(p, pool), AcrOtp__TpError(ref)), [sym(":down"), mr, _, _](_when, (al_bool((mref > 0n)) && al_equal(mr, mref)), AcrOtp__TpError(ref)));
}

/**
 * One-shot submit proxy: sends TpSubmit before linking pool (so a send failure cannot propagate an
 * abnormal exit into pool), then watches pool via a removable link or remote monitor.
 */
// local
/** @template A, R @param {Pid<AcrOtp__TaskPoolCmd<A, R>>} pool @param {A} arg @param {bigint} ref @param {bigint} dl @param {Pid<AcrOtp__TaskPoolReply<R>>} caller @param {bigint} timeoutMs @caps (!io !actors) @returns {string} */
function acr_otp__tpSubmitProxy(pool, arg, ref, dl, caller, timeoutMs) {
  sup.trapExit(true);
  const me = self();
  if ((!al_truthy(acr_otp____acr_rt_pid_alive(pool)))) {
    send(caller, AcrOtp__TpError(ref));
    return sym("noproc");
  } else {
    send(pool, AcrOtp__TpSubmit(ref, me, arg, dl));
    sup.link(pool);
    const early = (() => {
      const __xar_msg = recvTimeout(0n); // recv-match
      if (__xar_msg === null) {
        return null;
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrOtp__TpResult")) {
          const r2 = __xar_m.ref;
          const result = __xar_m.val;
          if ((r2 === ref)) {
            return AcrOtp__TpResult(ref, result);
          }
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrOtp__TpError")) {
          const r2 = __xar_m.ref;
          if ((r2 === ref)) {
            return AcrOtp__TpError(ref);
          }
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrOtp__TpFull")) {
          const r2 = __xar_m.ref;
          if ((r2 === ref)) {
            return AcrOtp__TpFull(ref);
          }
        }
        return null;
      }
    })();
    if ((!(early === null))) {
      sup.unlink(pool);
      send(caller, early);
      return sym("done");
    } else {
      const mref = (() => {
        const __xar_msg = recvTimeout(0n); // recv-match
        if (__xar_msg === null) {
          return 0n;
        } else {
          const __xar_m = __xar_msg[1];
          if ((isPair(__xar_m) && (head(__xar_m) === sym("exit")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
            const p = head(tail(__xar_m));
            const why = head(tail(tail(__xar_m)));
            if ((al_equal(p, pool) && al_eq(why, sym("noproc")))) {
              const m = monitor(pool);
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
        const late = (() => {
          const __xar_msg = recvTimeout(0n); // recv-match
          if (__xar_msg === null) {
            return AcrOtp__TpError(ref);
          } else {
            const __xar_m = __xar_msg[1];
            if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrOtp__TpResult")) {
              const r2 = __xar_m.ref;
              const result = __xar_m.val;
              if ((r2 === ref)) {
                return AcrOtp__TpResult(ref, result);
              }
            }
            if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrOtp__TpError")) {
              const r2 = __xar_m.ref;
              if ((r2 === ref)) {
                return AcrOtp__TpError(ref);
              }
            }
            if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrOtp__TpFull")) {
              const r2 = __xar_m.ref;
              if ((r2 === ref)) {
                return AcrOtp__TpFull(ref);
              }
            }
            return null;
          }
        })();
        send(caller, late);
        return sym("noproc");
      } else {
        const rep = acr_otp__tpProxyWait(pool, ref, mref, timeoutMs);
        if ((mref > 0n)) {
          acr_otp__otpDemonitor(mref);
        } else {
          sup.unlink(pool);
        }
        send(caller, rep);
        return sym("done");
      }
    }
  }
}

/**
 * Submit a serializable argument and block until result, worker/pool crash, full queue, or timeout
 * (nil for all failures); a task still queued at its deadline is dropped unexecuted.
 */
/** @template A, R @param {Pid<AcrOtp__TaskPoolCmd<A, R>>} pool @param {A} arg @param {bigint} timeoutMs @caps (!io !actors) @returns {(R | null)} */
function acr_otp__taskPoolSubmit(pool, arg, timeoutMs) {
  if ((!al_truthy(acr_otp____acr_rt_pid_alive(pool)))) {
    return null;
  } else {
    acr_otp__tpFlushStale();
    const me = self();
    const ref_2 = acr_otp__otpFreshRef();
    const tms = ((timeoutMs < 0n) ? -1n : acr_otp__otpClampMs(timeoutMs));
    const dl = ((tms < 0n) ? 0n : al_wrap((sysTimeNs() + al_wrap((tms * 1000000n)))));
    const proxy = spawn(
      (() => {
        return acr_otp__tpSubmitProxy(pool, arg, ref_2, dl, me, tms);
      }),
      null
    );
    monitor(proxy);
    return acr_otp__recvMatchOpt(tms, al_wrap((tms + 2000n)), null, (AcrOtp__TpResult(r2, result))(_when, al_bool((r2 === ref_2)), acr_otp__otpAwaitDown(proxy), result), AcrOtp__TpError(r2)(_when, al_bool((r2 === ref_2)), acr_otp__otpAwaitDown(proxy), null), AcrOtp__TpFull(r2)(_when, al_bool((r2 === ref_2)), acr_otp__otpAwaitDown(proxy), null), [sym("down"), p, _](_when, al_equal(p, proxy), null));
  }
}

/** Stop the task pool: queued and in-flight callers get TpError, then all workers stop. */
/** @template A, R @param {Pid<AcrOtp__TaskPoolCmd<A, R>>} pool @caps !actors @returns {boolean} */
function acr_otp__taskPoolStop(pool) {
  return send(pool, AcrOtp__TpPoolStop());
}

/** Message protocol accepted by pub-sub subscribers: published events or control tags. */
/** @template Q @typedef {{ _tag: "AcrOtp__PsEvent", topic: string, payload: Q } | { _tag: "AcrOtp__PsCtrl", tag: string }} AcrOtp__PubSubSubMsg */
/** @param {string} topic @param {Q} payload @template Q @returns {AcrOtp__PubSubSubMsg<Q>} */
function AcrOtp__PsEvent(topic, payload) { return { _tag: "AcrOtp__PsEvent", topic, payload }; }
/** @param {string} tag @template Q @returns {AcrOtp__PubSubSubMsg<Q>} */
function AcrOtp__PsCtrl(tag) { return { _tag: "AcrOtp__PsCtrl", tag }; }

/** Reply messages sent by a pub-sub actor back to callers. */
/** @typedef {{ tag: "AcrOtp__PubSubStopped", ref: bigint }} AcrOtp__PubSubReply */
/** @param {bigint} ref @returns {AcrOtp__PubSubReply} */
function AcrOtp__PubSubStopped(ref) { return { tag: "AcrOtp__PubSubStopped", ref }; }

/** Command messages accepted by a pub-sub actor. */
/** @template Q @typedef {{ tag: "AcrOtp__PsSubscribe", topic: string, sub: Pid<AcrOtp__PubSubSubMsg<Q>> } | { tag: "AcrOtp__PsUnsubscribe", topic: string, sub: Pid<AcrOtp__PubSubSubMsg<Q>> } | { tag: "AcrOtp__PsPublish", topic: string, payload: Q } | { tag: "AcrOtp__PsStop", ref: bigint, replyTo: Pid<AcrOtp__PubSubReply> }} AcrOtp__PubSubCmd */
/** @param {string} topic @param {Pid<AcrOtp__PubSubSubMsg<Q>>} sub @template Q @returns {AcrOtp__PubSubCmd<Q>} */
function AcrOtp__PsSubscribe(topic, sub) { return { tag: "AcrOtp__PsSubscribe", topic, sub }; }
/** @param {string} topic @param {Pid<AcrOtp__PubSubSubMsg<Q>>} sub @template Q @returns {AcrOtp__PubSubCmd<Q>} */
function AcrOtp__PsUnsubscribe(topic, sub) { return { tag: "AcrOtp__PsUnsubscribe", topic, sub }; }
/** @param {string} topic @param {Q} payload @template Q @returns {AcrOtp__PubSubCmd<Q>} */
function AcrOtp__PsPublish(topic, payload) { return { tag: "AcrOtp__PsPublish", topic, payload }; }
/** @param {bigint} ref @param {Pid<AcrOtp__PubSubReply>} replyTo @template Q @returns {AcrOtp__PubSubCmd<Q>} */
function AcrOtp__PsStop(ref, replyTo) { return { tag: "AcrOtp__PsStop", ref, replyTo }; }

/** Remove a subscriber pid from all topics in the topic map. */
// local
/** @template P @param {ReadonlyMap<string, ReadonlyMap<P, boolean>>} topics @param {readonly string[]} ks @param {P} dead @returns {ReadonlyMap<string, ReadonlyMap<P, boolean>>} */
function acr_otp__psEvictFromAll(topics, ks, dead) {
  if ((ks === null)) {
    return topics;
  } else {
    const k = head(ks);
    const subs = (topics.get(k) ?? null);
    const subs1 = (subs.has(dead) ? mapDel(subs, dead) : subs);
    const topics1 = ((al_len(subs1) === 0n) ? mapDel(topics, k) : mapPut(topics, k, subs1));
    return acr_otp__psEvictFromAll(topics1, tail(ks), dead);
  }
}

/** True when pid is still subscribed to any topic. */
// local
/** @template P @param {ReadonlyMap<string, ReadonlyMap<P, boolean>>} topics @param {readonly string[]} ks @param {P} who @returns {boolean} */
function acr_otp__psSubscribedP(topics, ks, who) {
  if ((ks === null)) {
    return null;
  } else if ((topics.get(head(ks)) ?? null).has(who)) {
    return true;
  } else {
    return acr_otp__psSubscribedP(topics, tail(ks), who);
  }
}

/**
 * Deliver one event, dropping it for a subscriber whose mailbox is full: a send that raises
 * (ALIEN_ACR_MAX_MBOX back-pressure) must never crash the broker shared by every subscriber.
 */
// local
/** @template Q @param {Pid<AcrOtp__PubSubSubMsg<Q>>} sub @param {AcrOtp__PubSubSubMsg<Q>} msg @caps (!actors !try) @returns {boolean} */
function acr_otp__psTrySend(sub, msg) {
  const r = xaTry(
    (() => {
      send(sub, msg);
      return true;
    })
  );
  return (vecp(r) && al_eq(al_at(r, 0n), sym("ok")));
}

/** Send a message to each subscriber pid for a topic (lossy only for overloaded subscribers). */
// local
/** @template Q @param {readonly Pid<AcrOtp__PubSubSubMsg<Q>>[]} ks @param {string} topic @param {Q} payload @caps (!actors !try) @returns {boolean} */
function acr_otp__psFanout(ks, topic, payload) {
  if ((ks === null)) {
    return true;
  } else {
    acr_otp__psTrySend(head(ks), AcrOtp__PsEvent(topic, payload));
    return acr_otp__psFanout(tail(ks), topic, payload);
  }
}

/**
 * Cancel and forget the remote monitor of a subscriber that left its last topic. A local monitor (ref 0)
 * cannot be cancelled, so its entry stays until the subscriber's 'down and a re-subscribe reuses it
 * instead of stacking one more uncancellable monitor per subscribe/unsubscribe cycle.
 */
// local
/** @template Q @param {ReadonlyMap<string, ReadonlyMap<Pid<AcrOtp__PubSubSubMsg<Q>>, boolean>>} topics @param {ReadonlyMap<Pid<AcrOtp__PubSubSubMsg<Q>>, bigint>} monitored @param {Pid<AcrOtp__PubSubSubMsg<Q>>} who @caps !actors @returns {ReadonlyMap<Pid<AcrOtp__PubSubSubMsg<Q>>, bigint>} */
function acr_otp__psPrune(topics, monitored, who) {
  if ((monitored.has(who) &&
    ((monitored.get(who) ?? null) > 0n) &&
    (!(al_truthy(acr_otp__psSubscribedP(topics, mapKeys(topics), who)))))) {
    acr_otp__otpDemonitor((monitored.get(who) ?? null));
    return mapDel(monitored, who);
  } else {
    return monitored;
  }
}

/** Give a stopping caller time to drain its mailbox before dropping an undeliverable acknowledgment. */
// local
/** @param {Pid<AcrOtp__PubSubReply>} to_2 @param {AcrOtp__PubSubReply} reply @param {bigint} retries @caps (!actors !try) @returns {boolean} */
function acr_otp__psAckStop(to_2, reply, retries) {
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
      return acr_otp__psAckStop(to_2, reply, al_wrap((retries - 1n)));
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
/** @caps !actors @returns {boolean} */
function acr_otp__acrOtpSelfCheck() {
  const who = self();
  const topics = mapPut(new Map(), sym("other"), mapPut(new Map(), who, true));
  const local = mapPut(new Map(), who, 0n);
  const remote = mapPut(new Map(), who, 7n);
  return (
    al_bool((acr_otp__psPrune(new Map(), local, who)).has(who)) &&
    (
      al_bool((acr_otp__psPrune(topics, local, who)).has(who)) &&
      al_bool((acr_otp__psPrune(topics, remote, who)).has(who))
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
/** @template Q @param {ReadonlyMap<string, ReadonlyMap<Pid<AcrOtp__PubSubSubMsg<Q>>, boolean>>} topics @param {ReadonlyMap<Pid<AcrOtp__PubSubSubMsg<Q>>, bigint>} monitored @caps (!actors !try) @returns {string} */
function acr_otp__psLoop(topics, monitored) {
  const __xar_msg = recv(); // recv-match
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrOtp__PsSubscribe")) {
    const topic = __xar_msg.topic;
    const subscriber = __xar_msg.sub;
    const subs = (topics.has(topic) ? (topics.get(topic) ?? null) : new Map());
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
    return acr_otp__psLoop(topics1, monitored1);
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrOtp__PsUnsubscribe")) {
    const topic = __xar_msg.topic;
    const subscriber = __xar_msg.sub;
    if (topics.has(topic)) {
      const subs = (topics.get(topic) ?? null);
      const subs1 = (subs.has(subscriber) ? mapDel(subs, subscriber) : subs);
      const topics1 = ((al_len(subs1) === 0n) ? mapDel(topics, topic) : mapPut(topics, topic, subs1));
      return acr_otp__psLoop(topics1, acr_otp__psPrune(topics1, monitored, subscriber));
    } else {
      return acr_otp__psLoop(topics, monitored);
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrOtp__PsPublish")) {
    const topic = __xar_msg.topic;
    const payload = __xar_msg.payload;
    if (topics.has(topic)) {
      const subs = (topics.get(topic) ?? null);
      acr_otp__psFanout(mapKeys(subs), topic, payload);
      return acr_otp__psLoop(topics, monitored);
    } else {
      return acr_otp__psLoop(topics, monitored);
    }
  }
  if ((isPair(__xar_msg) && (head(__xar_msg) === sym("down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (tail(tail(tail(__xar_msg))) === null))))) {
    const deadPid = head(tail(__xar_msg));
    if ((al_truthy(pidp(deadPid)) && monitored.has(deadPid))) {
      return acr_otp__psLoop(acr_otp__psEvictFromAll(topics, mapKeys(topics), deadPid), mapDel(monitored, deadPid));
    } else {
      return acr_otp__psLoop(topics, monitored);
    }
  }
  if ((isPair(__xar_msg) && (head(__xar_msg) === sym(":down")) && (isPair(tail(__xar_msg)) && true && (isPair(tail(tail(__xar_msg))) && true && (isPair(tail(tail(tail(__xar_msg)))) && true && (tail(tail(tail(tail(__xar_msg)))) === null)))))) {
    const mr = head(tail(__xar_msg));
    const deadPid = head(tail(tail(__xar_msg)));
    if ((al_truthy(pidp(deadPid)) &&
      monitored.has(deadPid) &&
      al_equal((monitored.get(deadPid) ?? null), mr))) {
      return acr_otp__psLoop(acr_otp__psEvictFromAll(topics, mapKeys(topics), deadPid), mapDel(monitored, deadPid));
    } else {
      return acr_otp__psLoop(topics, monitored);
    }
  }
  if ((__xar_msg !== null && typeof __xar_msg === "object" && __xar_msg.tag === "AcrOtp__PsStop")) {
    const ref_2 = __xar_msg.ref;
    const from = __xar_msg.replyTo;
    acr_otp__psAckStop(from, AcrOtp__PubSubStopped(ref_2), 50n);
    return sym("stopped");
  }
  return acr_otp__psLoop(topics, monitored);
}

/**
 * Start a pub-sub actor managing topic subscriptions with automatic dead-subscriber eviction; it needs
 * !try because fanout drops (rather than crashes on) events for subscribers whose mailbox is full.
 */
/** @template Q @caps (!actors !try) @returns {Pid<AcrOtp__PubSubCmd<Q>>} */
function acr_otp__pubsubStart() {
  return spawn(
    (() => {
      return acr_otp__psLoop(new Map(), new Map());
    }),
    null
  );
}

/** Subscribe a pid to a topic on the pub-sub actor. */
/** @template Q @param {Pid<AcrOtp__PubSubCmd<Q>>} ps @param {string} topic @param {Pid<AcrOtp__PubSubSubMsg<Q>>} subscriber @caps !actors @returns {boolean} */
function acr_otp__pubsubSubscribe(ps, topic, subscriber) {
  return send(ps, AcrOtp__PsSubscribe(topic, subscriber));
}

/** Unsubscribe a pid from a topic on the pub-sub actor. */
/** @template Q @param {Pid<AcrOtp__PubSubCmd<Q>>} ps @param {string} topic @param {Pid<AcrOtp__PubSubSubMsg<Q>>} subscriber @caps !actors @returns {boolean} */
function acr_otp__pubsubUnsubscribe(ps, topic, subscriber) {
  return send(ps, AcrOtp__PsUnsubscribe(topic, subscriber));
}

/** Publish a message to all subscribers of a topic. */
/** @template Q @param {Pid<AcrOtp__PubSubCmd<Q>>} ps @param {string} topic @param {Q} msg @caps !actors @returns {boolean} */
function acr_otp__pubsubPublish(ps, topic, msg) {
  return send(ps, AcrOtp__PsPublish(topic, msg));
}

/** Discard pub-sub stop replies left over from earlier timed-out calls. */
// local
/** @caps !actors @returns {boolean} */
function acr_otp__psFlushStale() {
  const __xar_msg = recvTimeout(0n); // recv-match
  if (__xar_msg === null) {
    return true;
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrOtp__PubSubStopped")) {
      return acr_otp__psFlushStale();
    }
    return null;
  }
}

/** Request broker shutdown and wait for its acknowledgment, preserving unrelated caller messages. */
/** @template Q @param {Pid<AcrOtp__PubSubCmd<Q>>} ps @caps (!io !actors) @returns {boolean} */
function acr_otp__pubsubStop(ps) {
  if ((!al_truthy(acr_otp____acr_rt_pid_alive(ps)))) {
    return null;
  } else {
    acr_otp__psFlushStale();
    const me = self();
    const ref_2 = acr_otp__otpFreshRef();
    send(ps, AcrOtp__PsStop(ref_2, me));
    const __xar_msg = recvTimeout(5000n); // recv-match
    if (__xar_msg === null) {
      return null;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrOtp__PubSubStopped")) {
        const r2 = __xar_m.ref;
        if ((r2 === ref_2)) {
          return true;
        }
      }
      return null;
    }
  }
}

