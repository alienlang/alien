# [Alien pure view (python) | 66 fns, 14 structs | 53 effectful]
# effects: spawn=8
from __future__ import annotations
from dataclasses import dataclass
from typing import Generic, TypeVar
A = TypeVar("A")
K = TypeVar("K")
M = TypeVar("M")
Q = TypeVar("Q")
R = TypeVar("R")
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_equal(a, b):  # equal: structural (bool != int, int != float, NaN != NaN, type-exact dict keys); returns True or None
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if type(a) is float: return True if a == b else None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if (a is b or a == b) else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_otp

# export: genmsg, genreply, gen-start, gen-call, gen-cast, gen-stop, dynsupcmd, dynsupreply, dyn-sup-start, dyn-sup-start-child, dyn-sup-terminate-child, dyn-sup-which-children, dyn-sup-stop, taskpoolcmd, taskpoolreply, tpworkercmd, tpdone, task-pool-start, task-pool-start-opts, task-pool-submit, task-pool-stop, pubsubcmd, pubsubreply, pubsubsubmsg, psevent, psctrl, pubsub-start, pubsub-subscribe, pubsub-unsubscribe, pubsub-publish, pubsub-stop, acr-otp-self-check

import acr_supervisor as sup

import acr_ref as ref

# Non-inlinable hook stub rewritten by acr-pass to (call.rt (sym rt_acr_demonitor) ref).
# local
# !caps: !actors
def acr_otp____acr_rt_demonitor(ref: int) -> bool:
    _s = self()
    if al_truthy(pidp(_s)):
        return al_bool((ref >= 0))
    else:
        return None

# Non-inlinable hook stub rewritten by acr-pass to (call.rt (sym rt_acr_pid_alive) p).
# local
# !caps: !actors
def acr_otp____acr_rt_pid_alive[M](p: Pid[M]) -> bool:
    _s = self()
    if al_eq(p, _s):
        return True
    else:
        return pidp(p)

# Cancel an active remote monitor by reference to avoid stale down messages.
# local
# !caps: !actors
def acr_otp__otp_demonitor(ref: int) -> bool:
    return acr_otp____acr_rt_demonitor(ref)

# Allocate a process-wide unique correlation reference (falling back to clock only on stock runtime).
# local
# !caps: (!io !actors)
def acr_otp__otp_fresh_ref() -> int:
    r = ref.acr_make_ref()
    if (r is None):
        return sys_time_ns()
    else:
        return r

# Clamp a non-negative millisecond duration to 1_000_000_000 ms so ns scaling and grace additions never wrap i64.
# local
def acr_otp__otp_clamp_ms(ms: int) -> int:
    if (ms <= 0):
        return 0
    elif (ms > 1000000000):
        return 1000000000
    else:
        return ms

# Emit a recv-match blocking forever when neg-expr < 0 or timing out after after-expr with default-expr.
# macro
def acr_otp__recv_match_opt(neg_expr, after_expr, default_expr, *clauses):
    return [
        sym("if"),
        [sym("fx<"), neg_expr, 0],
        cons(sym("recv-match"), clauses),
        cons(sym("recv-match"), append(clauses, [[[sym(":after"), after_expr], default_expr]]))
    ]

# Reply messages sent by a gen-server (or a call proxy) back to a synchronous caller.
@dataclass(frozen=True)
class AcrOtp__GenCallReply(Generic[R]):
    ref: int
    val: R

@dataclass(frozen=True)
class AcrOtp__GenCallFailed(Generic[R]):
    ref: int

@dataclass(frozen=True)
class AcrOtp__GenStopped(Generic[R]):
    ref: int

AcrOtp__GenReply = AcrOtp__GenCallReply[R] | AcrOtp__GenCallFailed[R] | AcrOtp__GenStopped[R]

# Command messages accepted by a gen-server actor.
@dataclass(frozen=True)
class AcrOtp__GenCall(Generic[Q, R, K]):
    ref: int
    reply_to: Pid[AcrOtp__GenReply[R]]
    req: Q

@dataclass(frozen=True)
class AcrOtp__GenCast(Generic[Q, R, K]):
    msg: K

@dataclass(frozen=True)
class AcrOtp__GenStop(Generic[Q, R, K]):
    ref: int
    reply_to: Pid[AcrOtp__GenReply[R]]

AcrOtp__GenMsg = AcrOtp__GenCall[Q, R, K] | AcrOtp__GenCast[Q, R, K] | AcrOtp__GenStop[Q, R, K]

# Main gen-server recv-match TCO loop dispatching calls, casts, and stop requests.
# local
# !caps: (!actors !ec !ek)
def acr_otp__gen_srv_loop[S, Q, R, K](state: S, handle_call: Callable[[S, Q], tuple[S, R]], handle_cast: Callable[[S, K], S]) -> str:
    __xar_msg = recv()  # recv-match
    match __xar_msg:
        case AcrOtp__GenCall(ref_2, from_, req):
            result = handle_call(state, req)
            new_state = head(result)
            reply = tail(result)
            send(from_, AcrOtp__GenCallReply(ref_2, reply))
            return acr_otp__gen_srv_loop(new_state, handle_call, handle_cast)
        case AcrOtp__GenCast(msg):
            new_state = handle_cast(state, msg)
            return acr_otp__gen_srv_loop(new_state, handle_call, handle_cast)
        case AcrOtp__GenStop(ref_2, from_):
            send(from_, AcrOtp__GenStopped(ref_2))
            return sym("stopped")
        case _:
            return acr_otp__gen_srv_loop(state, handle_call, handle_cast)

# Spawn a typed gen-server actor with initial state and synchronous call / async cast handlers.
# !caps: (!actors !ec !ek)
def acr_otp__gen_start[S, Q, R, K](init_state: S, handle_call: Callable[[S, Q], tuple[S, R]], handle_cast: Callable[[S, K], S]) -> Pid[AcrOtp__GenMsg[Q, R, K]]:
    return spawn((lambda : acr_otp__gen_srv_loop(init_state, handle_call, handle_cast)), None)

# Discard gen-server replies left over from earlier timed-out calls (calls are synchronous).
# local
# !caps: !actors
def acr_otp__gen_flush_stale[R]() -> bool:
    __xar_msg = recv_timeout(0)  # recv-match
    if __xar_msg is None:
        return True
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrOtp__GenCallReply(_, _):
                return acr_otp__gen_flush_stale()
            case AcrOtp__GenCallFailed(_):
                return acr_otp__gen_flush_stale()
            case AcrOtp__GenStopped(_):
                return acr_otp__gen_flush_stale()

# Consume a one-shot proxy's terminal DOWN so completed calls leave zero stale mail.
# local
# !caps: !actors
def acr_otp__otp_await_down[M](p: Pid[M]) -> bool:
    __xar_msg = recv_timeout(1000)  # recv-match
    if __xar_msg is None:
        return None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case [_xa_m0, from_, _] if (_xa_m0 == sym("down") and al_equal(from_, p)):
                return True

# Wait in a call proxy for the reply, the server's exit (link or remote monitor), or the timeout.
# local
# !caps: (!io !actors)
def acr_otp__gen_proxy_wait[Q, R, K](srv: Pid[AcrOtp__GenMsg[Q, R, K]], ref: int, mref: int, timeout_ms: int) -> tuple[bool, R] | None:
    return acr_otp__recv_match_opt(timeout_ms, timeout_ms, None, (AcrOtp__GenCallReply(r2, reply))(_when, al_bool(al_num_eq(r2, ref)), cons(True, reply)), [sym("exit"), p, _](_when, al_equal(p, srv), None), [sym(":down"), mr, _, _](_when, (al_bool((mref > 0)) and al_equal(mr, mref)), None))

# One-shot call proxy: sends the request before linking srv (so a send failure such as full
# mailbox or unserializable payload can never propagate an abnormal exit signal into srv),
# then watches srv through a removable link (or cancellable remote monitor) and forwards one outcome.
# local
# !caps: (!io !actors)
def acr_otp__gen_call_proxy[Q, R, K](srv: Pid[AcrOtp__GenMsg[Q, R, K]], req: Q, ref: int, caller: Pid[AcrOtp__GenReply[R]], timeout_ms: int) -> str:
    sup.trap_exit(True)
    me: Pid[AcrOtp__GenReply[R]] = self()
    if (not al_truthy(acr_otp____acr_rt_pid_alive(srv))):
        send(caller, AcrOtp__GenCallFailed(ref))
        return sym("noproc")
    else:
        send(srv, AcrOtp__GenCall(ref, me, req))
        sup.link(srv)
        early = (
            lambda __xar_msg:
                (
                    None
                    if (__xar_msg is None)
                    else (
                        lambda __xar_m:
                            (
                                (lambda r2, reply: cons(True, reply))(__xar_m.ref, __xar_m.val)
                                if (isinstance(__xar_m, AcrOtp__GenCallReply) and (lambda r2, reply: al_num_eq(r2, ref))(__xar_m.ref, __xar_m.val))
                                else None
                            )
                    )(__xar_msg[1])
                )
        )(recv_timeout(0))
        if (not (early is None)):
            sup.unlink(srv)
            send(caller, AcrOtp__GenCallReply(ref, tail(early)))
            return sym("done")
        else:
            mref = (
                lambda __xar_msg:
                    (
                        0
                        if (__xar_msg is None)
                        else (
                            lambda __xar_m:
                                (
                                    (lambda p, why: (lambda m: (al_wrap((m + 0)) if numberp(m) else -1))(monitor(srv)))(head(tail(__xar_m)), head(tail(tail(__xar_m))))
                                    if ((is_pair(__xar_m) and al_equal(head(__xar_m), sym("exit")) and (is_pair(tail(__xar_m)) and True and (is_pair(tail(tail(__xar_m))) and True and (tail(tail(tail(__xar_m))) is None)))) and (lambda p, why: (al_equal(p, srv) and al_eq(why, sym("noproc"))))(head(tail(__xar_m)), head(tail(tail(__xar_m)))))
                                    else None
                                )
                        )(__xar_msg[1])
                    )
            )(recv_timeout(0))
            if (mref < 0):
                late = (
                    lambda __xar_msg:
                        (
                            None
                            if (__xar_msg is None)
                            else (
                                lambda __xar_m:
                                    (
                                        (lambda r2, reply: cons(True, reply))(__xar_m.ref, __xar_m.val)
                                        if (isinstance(__xar_m, AcrOtp__GenCallReply) and (lambda r2, reply: al_num_eq(r2, ref))(__xar_m.ref, __xar_m.val))
                                        else None
                                    )
                            )(__xar_msg[1])
                        )
                )(recv_timeout(0))
                if (late is None):
                    send(caller, AcrOtp__GenCallFailed(ref))
                else:
                    send(caller, AcrOtp__GenCallReply(ref, tail(late)))
                return sym("noproc")
            else:
                got = acr_otp__gen_proxy_wait(srv, ref, mref, timeout_ms)
                if (mref > 0):
                    acr_otp__otp_demonitor(mref)
                else:
                    sup.unlink(srv)
                if (got is None):
                    send(caller, AcrOtp__GenCallFailed(ref))
                else:
                    send(caller, AcrOtp__GenCallReply(ref, tail(got)))
                return sym("done")

# Synchronous call with crash fast-fail and timeout; a monitored one-shot proxy keeps the server's
# monitor list bounded, absorbs late replies, and fast-fails if sending the request fails.
# !caps: (!io !actors)
def acr_otp__gen_call[Q, R, K](srv: Pid[AcrOtp__GenMsg[Q, R, K]], req: Q, timeout_ms: int) -> R | None:
    if (not al_truthy(acr_otp____acr_rt_pid_alive(srv))):
        return None
    else:
        acr_otp__gen_flush_stale()
        me: Pid[AcrOtp__GenReply[R]] = self()
        ref_2 = acr_otp__otp_fresh_ref()
        tms = (-1 if (timeout_ms < 0) else acr_otp__otp_clamp_ms(timeout_ms))
        proxy = spawn((lambda : acr_otp__gen_call_proxy(srv, req, ref_2, me, tms)), None)
        monitor(proxy)
        return acr_otp__recv_match_opt(tms, al_wrap((tms + 2000)), None, (AcrOtp__GenCallReply(r2, reply))(
            _when,
            al_bool(al_num_eq(r2, ref_2)),
            acr_otp__otp_await_down(proxy),
            reply
        ), AcrOtp__GenCallFailed(r2)(
            _when,
            al_bool(al_num_eq(r2, ref_2)),
            acr_otp__otp_await_down(proxy),
            None
        ), [sym("down"), p, _](_when, al_equal(p, proxy), None))

# Asynchronous fire-and-forget cast to a gen-server.
# !caps: !actors
def acr_otp__gen_cast[Q, R, K](srv: Pid[AcrOtp__GenMsg[Q, R, K]], msg: K) -> bool:
    return send(srv, AcrOtp__GenCast(msg))

# Cleanly stop a gen-server, returning t on stop or already-down and nil on timeout.
# The single monitor it installs is released when the server exits.
# !caps: (!io !actors)
def acr_otp__gen_stop[Q, R, K](srv: Pid[AcrOtp__GenMsg[Q, R, K]], timeout_ms: int) -> bool:
    acr_otp__gen_flush_stale()
    me: Pid[AcrOtp__GenReply[R]] = self()
    ref_2 = acr_otp__otp_fresh_ref()
    tms = acr_otp__otp_clamp_ms(timeout_ms)
    mref = monitor(srv)
    send(srv, AcrOtp__GenStop(ref_2, me))
    how = (
        lambda __xar_msg:
            (
                None
                if (__xar_msg is None)
                else (
                    lambda __xar_m:
                        (
                            (lambda r2: sym("stopped"))(__xar_m.ref)
                            if (isinstance(__xar_m, AcrOtp__GenStopped) and (lambda r2: al_num_eq(r2, ref_2))(__xar_m.ref))
                            else (
                                (lambda p: sym("down"))(head(tail(__xar_m)))
                                if ((is_pair(__xar_m) and al_equal(head(__xar_m), sym("down")) and (is_pair(tail(__xar_m)) and True and (is_pair(tail(tail(__xar_m))) and True and (tail(tail(tail(__xar_m))) is None)))) and (lambda p: (al_truthy(pidp(p)) and al_equal(p, srv)))(head(tail(__xar_m))))
                                else (
                                    (lambda mr: sym("down"))(head(tail(__xar_m)))
                                    if ((is_pair(__xar_m) and al_equal(head(__xar_m), sym(":down")) and (is_pair(tail(__xar_m)) and True and (is_pair(tail(tail(__xar_m))) and True and (is_pair(tail(tail(tail(__xar_m)))) and True and (tail(tail(tail(tail(__xar_m)))) is None))))) and (lambda mr: (numberp(mref) and al_equal(mr, mref)))(head(tail(__xar_m))))
                                    else None
                                )
                            )
                        )
                )(__xar_msg[1])
            )
    )(recv_timeout(tms))
    if numberp(mref):
        acr_otp__otp_demonitor(al_wrap((mref + 0)))
    if (how is None):
        return None
    elif (al_eq(how, sym("stopped")) and (not numberp(mref))):
        __xar_msg = recv_timeout(1000)  # recv-match
        if __xar_msg is None:
            return True
        else:
            __xar_m = __xar_msg[1]
            match __xar_m:
                case [_xa_m0, p, _] if (_xa_m0 == sym("down") and (al_truthy(pidp(p)) and al_equal(p, srv))):
                    return True
    else:
        return True

# Reply messages sent by a dynamic supervisor back to callers.
@dataclass(frozen=True)
class AcrOtp__DynSupStarted(Generic[M]):
    ref: int
    cpid: Pid[M] | None

@dataclass(frozen=True)
class AcrOtp__DynSupTermed(Generic[M]):
    ref: int
    ok: bool

@dataclass(frozen=True)
class AcrOtp__DynSupChildren(Generic[M]):
    ref: int
    items: list[tuple[str, Pid[M]]]

@dataclass(frozen=True)
class AcrOtp__DynSupStopped(Generic[M]):
    ref: int

AcrOtp__DynSupReply = AcrOtp__DynSupStarted[M] | AcrOtp__DynSupTermed[M] | AcrOtp__DynSupChildren[M] | AcrOtp__DynSupStopped[M]

# Command messages accepted by a dynamic supervisor actor.
@dataclass(frozen=True)
class AcrOtp__DynSupStartChild(Generic[M]):
    ref: int
    reply_to: Pid[AcrOtp__DynSupReply[M]]
    id: str

@dataclass(frozen=True)
class AcrOtp__DynSupTermChild(Generic[M]):
    ref: int
    reply_to: Pid[AcrOtp__DynSupReply[M]]
    id: str

@dataclass(frozen=True)
class AcrOtp__DynSupWhichChildren(Generic[M]):
    ref: int
    reply_to: Pid[AcrOtp__DynSupReply[M]]

@dataclass(frozen=True)
class AcrOtp__DynSupStop(Generic[M]):
    ref: int
    reply_to: Pid[AcrOtp__DynSupReply[M]]

@dataclass(frozen=True)
class AcrOtp__DynSupChildLinked(Generic[M]):
    cpid: Pid[M]

AcrOtp__DynSupCmd = AcrOtp__DynSupStartChild[M] | AcrOtp__DynSupTermChild[M] | AcrOtp__DynSupWhichChildren[M] | AcrOtp__DynSupStop[M] | AcrOtp__DynSupChildLinked[M]

# Supervisor bookkeeping: live children by id, children whose kill was not yet confirmed, and
# the restart timestamps inside the sliding intensity window.
@dataclass(frozen=True)
class AcrOtp__DsupState(Generic[M]):
    children: dict[str, Pid[M]]
    zombies: dict[str, Pid[M]]
    restart_ts: list[int]
    max_restarts: int
    max_seconds: int

# Prune restart timestamps strictly older than window-ns relative to now (overflow-proof age check).
# local
def acr_otp__dsup_prune_ts(ts: list[int], now: int, window_ns: int, acc: list[int]) -> list[int]:
    if (ts is None):
        return reverse(acc)
    elif (al_wrap((now - head(ts))) <= window_ns):
        return acr_otp__dsup_prune_ts(tail(ts), now, window_ns, cons(head(ts), acc))
    else:
        return acr_otp__dsup_prune_ts(tail(ts), now, window_ns, acc)

# Spawn a child that links itself to the supervisor and confirms the link before running its body,
# preventing both spurious noproc reports on fast normal exit and unlinked ghost children if killed
# immediately after dyn-sup-start-child returns.
# local
# !caps: (!actors !ef)
def acr_otp__dsup_spawn_child[M, R](sup_self: Pid[AcrOtp__DynSupCmd[M]], body: Callable[[str], R], cid: str) -> Pid[M]:
    c: Pid[M] = spawn(
        (lambda : (sup.link(sup_self), (lambda me: send(sup_self, AcrOtp__DynSupChildLinked(me)))(self()), body(cid))[-1]),
        None
    )
    __xar_msg = recv_timeout(5000)  # recv-match
    if __xar_msg is None:
        return c
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrOtp__DynSupChildLinked(p) if al_equal(p, c):
                return c

# Await 'down for every pid in the map until the shared deadline; returns the pids still alive.
# local
# !caps: (!io !actors)
def acr_otp__dsup_await_downs[M](waiting: dict[Pid[M], bool], deadline_ns: int) -> dict[Pid[M], bool]:
    if al_num_eq(al_len(waiting), 0):
        return waiting
    else:
        rem = al_wrap((deadline_ns - sys_time_ns()))
        if (rem <= 0):
            return waiting
        else:
            rem_ms = al_wrap((1 + al_wrap((al_wrap((rem - 1)) // 1000000))))
            __xar_msg = recv_timeout(rem_ms)  # recv-match
            if __xar_msg is None:
                return waiting
            else:
                __xar_m = __xar_msg[1]
                match __xar_m:
                    case [_xa_m0, p, _] if (_xa_m0 == sym("down") and (al_truthy(pidp(p)) and (p in waiting))):
                        return acr_otp__dsup_await_downs(map_del(waiting, p), deadline_ns)

# Monitor and kill every child pid without waiting, collecting the pids that owe a 'down.
# local
# !caps: !actors
def acr_otp__dsup_kill_pids[M](pids: list[Pid[M]], acc: dict[Pid[M], bool]) -> dict[Pid[M], bool]:
    if (pids is None):
        return acc
    else:
        p = head(pids)
        monitor(p)
        sup.exit_actor(p, sym("kill"))
        return acr_otp__dsup_kill_pids(tail(pids), map_put(acc, p, True))

# Collect the pid values of a children map.
# local
def acr_otp__dsup_pids_of[M](ks: list[str], ch: dict[str, Pid[M]], acc: list[Pid[M]]) -> list[Pid[M]]:
    if (ks is None):
        return acc
    else:
        return acr_otp__dsup_pids_of(tail(ks), ch, cons(ch.get(head(ks)), acc))

# Kill all children concurrently and wait for them under one shared deadline; t when all died.
# local
# !caps: (!io !actors)
def acr_otp__dsup_kill_all[M](ch: dict[str, Pid[M]], timeout_ms: int) -> bool:
    tms = acr_otp__otp_clamp_ms(timeout_ms)
    waiting = acr_otp__dsup_kill_pids(acr_otp__dsup_pids_of(map_keys(ch), ch, None), {})
    left = acr_otp__dsup_await_downs(waiting, al_wrap((sys_time_ns() + al_wrap((tms * 1000000)))))
    return al_bool(al_num_eq(al_len(left), 0))

# Kill both live children and unreaped zombies concurrently under one shared deadline.
# local
# !caps: (!io !actors)
def acr_otp__dsup_kill_both[M](ch: dict[str, Pid[M]], zs: dict[str, Pid[M]], timeout_ms: int) -> bool:
    tms = acr_otp__otp_clamp_ms(timeout_ms)
    all_pids = acr_otp__dsup_pids_of(map_keys(zs), zs, acr_otp__dsup_pids_of(map_keys(ch), ch, None))
    waiting = acr_otp__dsup_kill_pids(all_pids, {})
    left = acr_otp__dsup_await_downs(waiting, al_wrap((sys_time_ns() + al_wrap((tms * 1000000)))))
    return al_bool(al_num_eq(al_len(left), 0))

# Collect (pair id pid) entries from the children map tail-recursively.
# local
def acr_otp__dsup_children_list[M](ks: list[str], ch: dict[str, Pid[M]], acc: list[tuple[str, Pid[M]]]) -> list[tuple[str, Pid[M]]]:
    if (ks is None):
        return reverse(acc)
    else:
        k = head(ks)
        return acr_otp__dsup_children_list(tail(ks), ch, cons(cons(k, ch.get(k)), acc))

# Find the child id whose pid matches dead-pid, or nil.
# local
def acr_otp__dsup_find_id_by_pid[M](ks: list[str], ch: dict[str, Pid[M]], dead_pid: Pid[M]) -> str | None:
    if (ks is None):
        return None
    elif al_equal(ch.get(head(ks)), dead_pid):
        return head(ks)
    else:
        return acr_otp__dsup_find_id_by_pid(tail(ks), ch, dead_pid)

# Copy a supervisor state with new children and zombie maps.
# local
def acr_otp__dsup_with[M](st: AcrOtp__DsupState[M], ch: dict[str, Pid[M]], zs: dict[str, Pid[M]]) -> AcrOtp__DsupState[M]:
    return acr_otp__make_dsupstate(
        ch,
        zs,
        acr_otp__dsupstate_restart_ts(st),
        acr_otp__dsupstate_max_restarts(st),
        acr_otp__dsupstate_max_seconds(st)
    )

# Forget a zombie child once its exit or down notice proves it is gone.
# local
def acr_otp__dsup_reap_zombie[M](st: AcrOtp__DsupState[M], dead: Pid[M]) -> AcrOtp__DsupState[M]:
    zs = acr_otp__dsupstate_zombies(st)
    zid = acr_otp__dsup_find_id_by_pid(map_keys(zs), zs, dead)
    if (zid is None):
        return st
    else:
        return acr_otp__dsup_with(st, acr_otp__dsupstate_children(st), map_del(zs, zid))

# Dynamic supervisor loop with captured child body closure for child (re)spawning.
# local
# !caps: (!io !actors !ef)
def acr_otp__dsup_loop[M, R](body: Callable[[str], R], st: AcrOtp__DsupState[M]) -> str:
    me: Pid[AcrOtp__DynSupCmd[M]] = self()
    children = acr_otp__dsupstate_children(st)
    zombies = acr_otp__dsupstate_zombies(st)
    __xar_msg = recv()  # recv-match
    match __xar_msg:
        case AcrOtp__DynSupStartChild(ref_2, from_, cid):
            if ((cid in children) or (cid in zombies)):
                send(from_, AcrOtp__DynSupStarted(ref_2, None))
                return acr_otp__dsup_loop(body, st)
            else:
                cpid = acr_otp__dsup_spawn_child(me, body, cid)
                send(from_, AcrOtp__DynSupStarted(ref_2, cpid))
                return acr_otp__dsup_loop(body, acr_otp__dsup_with(st, map_put(children, cid, cpid), zombies))
        case AcrOtp__DynSupTermChild(ref_2, from_, cid):
            if (not (cid in children)):
                send(from_, AcrOtp__DynSupTermed(ref_2, None))
                return acr_otp__dsup_loop(body, st)
            else:
                cpid = children.get(cid)
                dead = acr_otp__dsup_kill_all(map_put({}, cid, cpid), 5000)
                send(from_, AcrOtp__DynSupTermed(ref_2, dead))
                return acr_otp__dsup_loop(body, acr_otp__dsup_with(st, map_del(children, cid), (zombies if al_truthy(dead) else map_put(zombies, cid, cpid))))
        case AcrOtp__DynSupWhichChildren(ref_2, from_):
            send(
                from_,
                AcrOtp__DynSupChildren(ref_2, acr_otp__dsup_children_list(map_keys(children), children, None))
            )
            return acr_otp__dsup_loop(body, st)
        case AcrOtp__DynSupStop(ref_2, from_):
            acr_otp__dsup_kill_both(children, zombies, 5000)
            send(from_, AcrOtp__DynSupStopped(ref_2))
            return sym("stopped")
        case [_xa_m0, dead_pid, _] if _xa_m0 == sym("down"):
            return acr_otp__dsup_loop(body, (acr_otp__dsup_reap_zombie(st, dead_pid) if al_truthy(pidp(dead_pid)) else st))
        case [_xa_m0, dead_pid, reason] if _xa_m0 == sym("exit"):
            cid = (
                acr_otp__dsup_find_id_by_pid(map_keys(children), children, dead_pid)
                if al_truthy(pidp(dead_pid))
                else None
            )
            if (cid is None):
                return acr_otp__dsup_loop(body, (acr_otp__dsup_reap_zombie(st, dead_pid) if al_truthy(pidp(dead_pid)) else st))
            elif al_eq(reason, sym("normal")):
                return acr_otp__dsup_loop(body, acr_otp__dsup_with(st, map_del(children, cid), zombies))
            else:
                now = sys_time_ns()
                win_sec = (
                    lambda s0:
                        (1 if (s0 < 1) else (1000000000 if (s0 > 1000000000) else s0))
                )(acr_otp__dsupstate_max_seconds(st))
                window_ns = al_wrap((win_sec * 1000000000))
                recent = cons(now, acr_otp__dsup_prune_ts(acr_otp__dsupstate_restart_ts(st), now, window_ns, None))
                if (al_len(recent) > acr_otp__dsupstate_max_restarts(st)):
                    acr_otp__dsup_kill_both(map_del(children, cid), zombies, 5000)
                    return sym("max-restarts")
                else:
                    new_pid = acr_otp__dsup_spawn_child(me, body, cid)
                    return acr_otp__dsup_loop(body, acr_otp__make_dsupstate(
                        map_put(children, cid, new_pid),
                        zombies,
                        recent,
                        acr_otp__dsupstate_max_restarts(st),
                        acr_otp__dsupstate_max_seconds(st)
                    ))
        case _:
            return acr_otp__dsup_loop(body, st)

# Spawn a dynamic supervisor whose children run child-body (given the child id) under a sliding
# restart-intensity window; each child is linked to the supervisor before its body starts.
# !caps: (!io !actors !ef)
def acr_otp__dyn_sup_start[M, R](max_restarts: int, max_seconds: int, child_body: Callable[[str], R]) -> Pid[AcrOtp__DynSupCmd[M]]:
    if (max_restarts < 0):
        raise RuntimeError(("dyn-sup: max-restarts must be >= 0, got: " + str(max_restarts)))
    elif (max_seconds < 1):
        raise RuntimeError(("dyn-sup: max-seconds must be >= 1, got: " + str(max_seconds)))
    else:
        wsec = (1000000000 if (max_seconds > 1000000000) else max_seconds)
        return spawn(
            (lambda : (sup.trap_exit(True), acr_otp__dsup_loop(child_body, acr_otp__make_dsupstate({}, {}, None, max_restarts, wsec)))[-1]),
            None
        )

# Discard dynamic-supervisor replies left over from earlier timed-out calls.
# local
# !caps: !actors
def acr_otp__dsup_flush_stale[M]() -> bool:
    __xar_msg = recv_timeout(0)  # recv-match
    if __xar_msg is None:
        return True
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrOtp__DynSupStarted(_, _):
                return acr_otp__dsup_flush_stale()
            case AcrOtp__DynSupTermed(_, _):
                return acr_otp__dsup_flush_stale()
            case AcrOtp__DynSupChildren(_, _):
                return acr_otp__dsup_flush_stale()
            case AcrOtp__DynSupStopped(_):
                return acr_otp__dsup_flush_stale()

# Emit a synchronous dynamic-supervisor RPC: fast-fail if dead, flush stale replies, match on fresh ref.
# macro
def acr_otp__dsup_rpc(sup_pid, msg_ctor, msg_args, reply_ctor, has_val):
    reply_pat = ([reply_ctor, sym("r2"), sym("val")] if al_truthy(has_val) else [reply_ctor, sym("r2")])
    reply_res = (sym("val") if al_truthy(has_val) else True)
    return [
        sym("if"),
        [sym("not"), [sym("__acr_rt_pid_alive"), sup_pid]],
        None,
        [
            sym("progn"),
            [sym("dsup-flush-stale")],
            [
                sym("let*"),
                [
                    [[sym("me"), [sym("pid"), [sym("dynsupreply"), sym("m")]]], [sym("self")]],
                    [sym("ref"), [sym("otp-fresh-ref")]]
                ],
                [sym("send"), sup_pid, cons(msg_ctor, cons(sym("ref"), cons(sym("me"), msg_args)))],
                [
                    sym("recv-match"),
                    [reply_pat, sym(":when"), [sym("fx="), sym("r2"), sym("ref")], reply_res],
                    [[sym(":after"), 10000], None]
                ]
            ]
        ]
    ]

# Request the dynamic supervisor to start a new child by id; nil if the id is taken or still dying.
# !caps: (!io !actors)
def acr_otp__dyn_sup_start_child[M](sup_pid: Pid[AcrOtp__DynSupCmd[M]], id: str) -> Pid[M] | None:
    return acr_otp__dsup_rpc(sup_pid, acr_otp__dynsupstartchild, id(), acr_otp__dynsupstarted, True)

# Terminate a child by id; t only when its death was confirmed, nil if unknown or not yet dead.
# !caps: (!io !actors)
def acr_otp__dyn_sup_terminate_child[M](sup_pid: Pid[AcrOtp__DynSupCmd[M]], id: str) -> bool:
    return acr_otp__dsup_rpc(sup_pid, acr_otp__dynsuptermchild, id(), acr_otp__dynsuptermed, True)

# Query the dynamic supervisor for the current list of children as (list (pair sym pid)).
# !caps: (!io !actors)
def acr_otp__dyn_sup_which_children[M](sup_pid: Pid[AcrOtp__DynSupCmd[M]]) -> list[tuple[str, Pid[M]]]:
    return acr_otp__dsup_rpc(sup_pid, acr_otp__dynsupwhichchildren, None, acr_otp__dynsupchildren, True)

# Cleanly stop the dynamic supervisor, killing all children concurrently (5 s shared deadline).
# !caps: (!io !actors)
def acr_otp__dyn_sup_stop[M](sup_pid: Pid[AcrOtp__DynSupCmd[M]]) -> bool:
    return acr_otp__dsup_rpc(sup_pid, acr_otp__dynsupstop, None, acr_otp__dynsupstopped, None)

# Reply messages sent from a task pool back to a submitter (TpFull: queue at max-pending).
@dataclass(frozen=True)
class AcrOtp__TpResult(Generic[R]):
    ref: int
    val: R

@dataclass(frozen=True)
class AcrOtp__TpError(Generic[R]):
    ref: int

@dataclass(frozen=True)
class AcrOtp__TpFull(Generic[R]):
    ref: int

AcrOtp__TaskPoolReply = AcrOtp__TpResult[R] | AcrOtp__TpError[R] | AcrOtp__TpFull[R]

# Pending task entry waiting in the pool queue; deadline is absolute sys-time-ns (0 = none).
@dataclass(frozen=True)
class AcrOtp__TpPending(Generic[A, R]):
    ref: int
    caller: Pid[AcrOtp__TaskPoolReply[R]]
    arg: A
    deadline: int

# In-flight task metadata tracked per busy worker for crash fast-fail and completion checks.
@dataclass(frozen=True)
class AcrOtp__TpInFlight(Generic[R]):
    ref: int
    caller: Pid[AcrOtp__TaskPoolReply[R]]

# Command messages accepted by a task-pool worker actor.
@dataclass(frozen=True)
class AcrOtp__TpRunTask(Generic[A, R]):
    ref: int
    caller: Pid[AcrOtp__TaskPoolReply[R]]
    arg: A

@dataclass(frozen=True)
class AcrOtp__TpWorkerStop(Generic[A, R]):
    pass

AcrOtp__TpWorkerCmd = AcrOtp__TpRunTask[A, R] | AcrOtp__TpWorkerStop[A, R]

# Command messages accepted by a task-pool dispatcher actor.
@dataclass(frozen=True)
class AcrOtp__TpSubmit(Generic[A, R]):
    ref: int
    caller: Pid[AcrOtp__TaskPoolReply[R]]
    arg: A
    deadline: int

@dataclass(frozen=True)
class AcrOtp__TpDone(Generic[A, R]):
    ref: int
    caller: Pid[AcrOtp__TaskPoolReply[R]]
    val: R
    worker: Pid[AcrOtp__TpWorkerCmd[A, R]]

@dataclass(frozen=True)
class AcrOtp__TpPoolStop(Generic[A, R]):
    pass

AcrOtp__TaskPoolCmd = AcrOtp__TpSubmit[A, R] | AcrOtp__TpDone[A, R] | AcrOtp__TpPoolStop[A, R]

# Dispatcher state: idle and all workers, busy assignments, and a bounded two-list FIFO queue.
@dataclass(frozen=True)
class AcrOtp__TpState(Generic[A, R]):
    idle: list[Pid[AcrOtp__TpWorkerCmd[A, R]]]
    all: list[Pid[AcrOtp__TpWorkerCmd[A, R]]]
    busy: dict[Pid[AcrOtp__TpWorkerCmd[A, R]], AcrOtp__TpInFlight[R]]
    front: list[AcrOtp__TpPending[A, R]]
    back: list[AcrOtp__TpPending[A, R]]
    npend: int
    max_pend: int

# Emit a make-tpstate expression replacing only the specified (:field expr) pairs on st.
# macro
def acr_otp__upd_tpstate(st, *updates):
    sv = (st if symbolp(st) else sym("__tp_st"))
    fields = [
        cons(sym(":idle"), sym("tpstate-idle")),
        cons(sym(":all"), sym("tpstate-all")),
        cons(sym(":busy"), sym("tpstate-busy")),
        cons(sym(":front"), sym("tpstate-front")),
        cons(sym(":back"), sym("tpstate-back")),
        cons(sym(":npend"), sym("tpstate-npend")),
        cons(sym(":max-pend"), sym("tpstate-max-pend"))
    ]
    find_upd = (lambda self, f, acc_fn, us: ([acc_fn, sv] if (us is None) else (head(tail(head(us))) if al_eq(head(head(us)), f) else self(self, f, acc_fn, tail(us)))))
    args = (lambda self, fs, acc: (
        reverse(acc)
        if (fs is None)
        else self(self, tail(fs), cons(find_upd(find_upd, head(head(fs)), tail(head(fs)), updates), acc))
    ))
    form = cons(sym("make-tpstate"), args(args, fields, None))
    if symbolp(st):
        return form
    else:
        return [sym("let"), [[sv, st]], form]

# Worker actor loop: executes captured worker-fn on submitted args and reports results to the pool.
# local
# !caps: (!actors !e)
def acr_otp__tp_worker_loop[A, R](pool: Pid[AcrOtp__TaskPoolCmd[A, R]], worker_fn: Callable[[A], R]) -> str:
    me: Pid[AcrOtp__TpWorkerCmd[A, R]] = self()
    __xar_msg = recv()  # recv-match
    match __xar_msg:
        case AcrOtp__TpRunTask(ref_2, caller, arg):
            result = worker_fn(arg)
            send(pool, AcrOtp__TpDone(ref_2, caller, result, me))
            return acr_otp__tp_worker_loop(pool, worker_fn)
        case AcrOtp__TpWorkerStop():
            return sym("stopped")
        case _:
            return acr_otp__tp_worker_loop(pool, worker_fn)

# Send stop signal to all workers.
# local
# !caps: !actors
def acr_otp__tp_stop_workers[A, R](ws: list[Pid[AcrOtp__TpWorkerCmd[A, R]]]) -> bool:
    if (ws is None):
        return True
    else:
        send(head(ws), AcrOtp__TpWorkerStop())
        return acr_otp__tp_stop_workers(tail(ws))

# Remove a specific worker pid from a worker list.
# local
def acr_otp__tp_remove_worker[A, R](ws: list[Pid[AcrOtp__TpWorkerCmd[A, R]]], target: Pid[AcrOtp__TpWorkerCmd[A, R]], acc: list[Pid[AcrOtp__TpWorkerCmd[A, R]]]) -> list[Pid[AcrOtp__TpWorkerCmd[A, R]]]:
    if (ws is None):
        return reverse(acc)
    elif al_equal(head(ws), target):
        return acr_otp__tp_remove_worker(tail(ws), target, acc)
    else:
        return acr_otp__tp_remove_worker(tail(ws), target, cons(head(ws), acc))

# True when pid is a member of the worker list.
# local
def acr_otp__tp_member[A, R](ws: list[Pid[AcrOtp__TpWorkerCmd[A, R]]], target: Pid[AcrOtp__TpWorkerCmd[A, R]]) -> bool:
    if (ws is None):
        return None
    elif al_equal(head(ws), target):
        return True
    else:
        return acr_otp__tp_member(tail(ws), target)

# Spawn one worker linked to the (exit-trapping) pool, so worker death reaches the pool as an
# exit message and pool death takes its workers down; links leave no residue on the pool.
# local
# !caps: (!actors !e)
def acr_otp__tp_spawn_worker[A, R](pool: Pid[AcrOtp__TaskPoolCmd[A, R]], worker_fn: Callable[[A], R]) -> Pid[AcrOtp__TpWorkerCmd[A, R]]:
    w: Pid[AcrOtp__TpWorkerCmd[A, R]] = spawn((lambda : acr_otp__tp_worker_loop(pool, worker_fn)), None)
    sup.link(w)
    return w

# Spawn n linked worker actors, collecting their typed pids.
# local
# !caps: (!actors !e)
def acr_otp__tp_spawn_workers[A, R](pool: Pid[AcrOtp__TaskPoolCmd[A, R]], worker_fn: Callable[[A], R], n: int, acc: list[Pid[AcrOtp__TpWorkerCmd[A, R]]]) -> list[Pid[AcrOtp__TpWorkerCmd[A, R]]]:
    if (n <= 0):
        return acc
    else:
        return acr_otp__tp_spawn_workers(pool, worker_fn, al_wrap((n - 1)), cons(acr_otp__tp_spawn_worker(pool, worker_fn), acc))

# Keep only non-expired pending tasks in FIFO order, counting how many survive.
# local
def acr_otp__tp_filter_live[A, R](xs: list[AcrOtp__TpPending[A, R]], now: int, acc: list[AcrOtp__TpPending[A, R]], n: int) -> tuple[list[AcrOtp__TpPending[A, R]], int]:
    if (xs is None):
        return cons(reverse(acc), n)
    else:
        task = head(xs)
        dl = acr_otp__tppending_deadline(task)
        if ((dl > 0) and (now > dl)):
            return acr_otp__tp_filter_live(tail(xs), now, acc, n)
        else:
            return acr_otp__tp_filter_live(tail(xs), now, cons(task, acc), al_wrap((n + 1)))

# Purge expired entries from both pending lists before enforcing max-pend so dead tasks cannot cause TpFull.
# local
def acr_otp__tp_purge_expired[A, R](st: AcrOtp__TpState[A, R], now: int) -> AcrOtp__TpState[A, R]:
    all = append(acr_otp__tpstate_front(st), reverse(acr_otp__tpstate_back(st)))
    kept = acr_otp__tp_filter_live(all, now, None, 0)
    return acr_otp__upd_tpstate(st, _front(head(kept)), _back(None), _npend(tail(kept)))

# Pop the next pending task whose caller has not given up, dropping expired ones; returns
# (pair task-or-nil state).
# local
# !caps: !io
def acr_otp__tp_pop_live[A, R](st: AcrOtp__TpState[A, R]) -> tuple[AcrOtp__TpPending[A, R] | None, AcrOtp__TpState[A, R]]:
    front = acr_otp__tpstate_front(st)
    back = acr_otp__tpstate_back(st)
    if ((front is None) and (back is None)):
        return cons(None, st)
    elif (front is None):
        return acr_otp__tp_pop_live(acr_otp__upd_tpstate(st, _front(reverse(back)), _back(None)))
    else:
        task = head(front)
        dl = acr_otp__tppending_deadline(task)
        st1 = acr_otp__upd_tpstate(st, _front(tail(front)), _npend(al_wrap((acr_otp__tpstate_npend(st) - 1))))
        if ((dl > 0) and (sys_time_ns() > dl)):
            return acr_otp__tp_pop_live(st1)
        else:
            return cons(task, st1)

# Give worker w the next live pending task, or return it to the idle list when the queue is empty.
# local
# !caps: (!io !actors)
def acr_otp__tp_assign[A, R](st: AcrOtp__TpState[A, R], w: Pid[AcrOtp__TpWorkerCmd[A, R]]) -> AcrOtp__TpState[A, R]:
    popped = acr_otp__tp_pop_live(st)
    task = head(popped)
    st1 = tail(popped)
    if (task is None):
        return acr_otp__upd_tpstate(st1, _idle(cons(w, acr_otp__tpstate_idle(st1))))
    else:
        send(
            w,
            AcrOtp__TpRunTask(
                acr_otp__tppending_ref(task),
                acr_otp__tppending_caller(task),
                acr_otp__tppending_arg(task)
            )
        )
        return acr_otp__upd_tpstate(st1, _busy(map_put(acr_otp__tpstate_busy(st1), w, acr_otp__make_tpinflight(acr_otp__tppending_ref(task), acr_otp__tppending_caller(task)))))

# Reply TpError to every queued caller.
# local
# !caps: !actors
def acr_otp__tp_fail_pending[A, R](ps: list[AcrOtp__TpPending[A, R]]) -> bool:
    if (ps is None):
        return True
    else:
        send(acr_otp__tppending_caller(head(ps)), AcrOtp__TpError(acr_otp__tppending_ref(head(ps))))
        return acr_otp__tp_fail_pending(tail(ps))

# Reply TpError to every caller with a task in flight.
# local
# !caps: !actors
def acr_otp__tp_fail_busy[A, R](ks: list[Pid[AcrOtp__TpWorkerCmd[A, R]]], busy: dict[Pid[AcrOtp__TpWorkerCmd[A, R]], AcrOtp__TpInFlight[R]]) -> bool:
    if (ks is None):
        return True
    else:
        inf = busy.get(head(ks))
        send(acr_otp__tpinflight_caller(inf), AcrOtp__TpError(acr_otp__tpinflight_ref(inf)))
        return acr_otp__tp_fail_busy(tail(ks), busy)

# Pool dispatcher recv-match TCO loop: bounded admission, validated completions, and replacement
# of any dead worker (busy or idle) so capacity is never lost.
# local
# !caps: (!io !actors !e)
def acr_otp__tp_pool_loop[A, R](pool_self: Pid[AcrOtp__TaskPoolCmd[A, R]], worker_fn: Callable[[A], R], st: AcrOtp__TpState[A, R]) -> str:
    idle = acr_otp__tpstate_idle(st)
    busy = acr_otp__tpstate_busy(st)
    __xar_msg = recv()  # recv-match
    match __xar_msg:
        case AcrOtp__TpSubmit(ref_2, caller, arg, dl):
            now = sys_time_ns()
            if ((dl > 0) and (now > dl)):
                return acr_otp__tp_pool_loop(pool_self, worker_fn, st)
            elif (not (idle is None)):
                w = head(idle)
                send(w, AcrOtp__TpRunTask(ref_2, caller, arg))
                return acr_otp__tp_pool_loop(pool_self, worker_fn, acr_otp__upd_tpstate(st, _idle(tail(idle)), _busy(map_put(busy, w, acr_otp__make_tpinflight(ref_2, caller)))))
            else:
                st1 = (
                    acr_otp__tp_purge_expired(st, now)
                    if (acr_otp__tpstate_npend(st) >= acr_otp__tpstate_max_pend(st))
                    else st
                )
                if (acr_otp__tpstate_npend(st1) >= acr_otp__tpstate_max_pend(st1)):
                    send(caller, AcrOtp__TpFull(ref_2))
                    return acr_otp__tp_pool_loop(pool_self, worker_fn, st1)
                else:
                    return acr_otp__tp_pool_loop(pool_self, worker_fn, acr_otp__upd_tpstate(st1, _back(cons(acr_otp__make_tppending(ref_2, caller, arg, dl), acr_otp__tpstate_back(st1))), _npend(al_wrap((acr_otp__tpstate_npend(st1) + 1)))))
        case AcrOtp__TpDone(ref_2, caller, result, worker_pid):
            if ((worker_pid in busy) and
                al_num_eq(acr_otp__tpinflight_ref(busy.get(worker_pid)), ref_2) and
                al_equal(acr_otp__tpinflight_caller(busy.get(worker_pid)), caller)):
                send(caller, AcrOtp__TpResult(ref_2, result))
                return acr_otp__tp_pool_loop(pool_self, worker_fn, acr_otp__tp_assign(acr_otp__upd_tpstate(st, _busy(map_del(busy, worker_pid))), worker_pid))
            else:
                return acr_otp__tp_pool_loop(pool_self, worker_fn, st)
        case [_xa_m0, dead_w, _] if _xa_m0 == sym("exit"):
            if (al_truthy(pidp(dead_w)) and al_truthy(acr_otp__tp_member(acr_otp__tpstate_all(st), dead_w))):
                busy1 = (
                    (
                        lambda inf:
                            (send(acr_otp__tpinflight_caller(inf), AcrOtp__TpError(acr_otp__tpinflight_ref(inf))), map_del(busy, dead_w))[-1]
                    )(busy.get(dead_w))
                    if (dead_w in busy)
                    else busy
                )
                idle1 = acr_otp__tp_remove_worker(idle, dead_w, None)
                all1 = acr_otp__tp_remove_worker(acr_otp__tpstate_all(st), dead_w, None)
                new_w = acr_otp__tp_spawn_worker(pool_self, worker_fn)
                return acr_otp__tp_pool_loop(pool_self, worker_fn, acr_otp__tp_assign(acr_otp__upd_tpstate(st, _idle(idle1), _all(cons(new_w, all1)), _busy(busy1)), new_w))
            else:
                return acr_otp__tp_pool_loop(pool_self, worker_fn, st)
        case AcrOtp__TpPoolStop():
            acr_otp__tp_fail_busy(map_keys(busy), busy)
            acr_otp__tp_fail_pending(acr_otp__tpstate_front(st))
            acr_otp__tp_fail_pending(reverse(acr_otp__tpstate_back(st)))
            acr_otp__tp_stop_workers(acr_otp__tpstate_all(st))
            return sym("stopped")
        case _:
            return acr_otp__tp_pool_loop(pool_self, worker_fn, st)

# Start a task pool with at least 1 worker and at most max-pending queued tasks (>= 1);
# submissions beyond the bound are rejected immediately instead of growing the queue.
# !caps: (!io !actors !e)
def acr_otp__task_pool_start_opts[A, R](workers: int, max_pending: int, worker_fn: Callable[[A], R]) -> Pid[AcrOtp__TaskPoolCmd[A, R]]:
    n = (1 if (workers < 1) else workers)
    cap = (1 if (max_pending < 1) else max_pending)
    return spawn(
        (lambda : (sup.trap_exit(True), (
            lambda me:
                (
                    lambda ws:
                        acr_otp__tp_pool_loop(me, worker_fn, acr_otp__make_tpstate(ws, ws, {}, None, None, 0, cap))
                )(acr_otp__tp_spawn_workers(me, worker_fn, n, None))
        )(self()))[-1]),
        None
    )

# Start a task pool with at least 1 worker green actor and the default 1024-task queue bound.
# !caps: (!io !actors !e)
def acr_otp__task_pool_start[A, R](workers: int, worker_fn: Callable[[A], R]) -> Pid[AcrOtp__TaskPoolCmd[A, R]]:
    return acr_otp__task_pool_start_opts(workers, 1024, worker_fn)

# Discard task-pool replies left over from earlier timed-out submissions (submits are synchronous).
# local
# !caps: !actors
def acr_otp__tp_flush_stale[R]() -> bool:
    __xar_msg = recv_timeout(0)  # recv-match
    if __xar_msg is None:
        return True
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrOtp__TpResult(_, _):
                return acr_otp__tp_flush_stale()
            case AcrOtp__TpError(_):
                return acr_otp__tp_flush_stale()
            case AcrOtp__TpFull(_):
                return acr_otp__tp_flush_stale()

# Wait in a task-pool submit proxy for the pool reply, pool exit (link/monitor), or timeout.
# local
# !caps: (!io !actors)
def acr_otp__tp_proxy_wait[A, R](pool: Pid[AcrOtp__TaskPoolCmd[A, R]], ref: int, mref: int, timeout_ms: int) -> AcrOtp__TaskPoolReply[R]:
    return acr_otp__recv_match_opt(timeout_ms, timeout_ms, AcrOtp__TpError(ref), (AcrOtp__TpResult(r2, result))(_when, al_bool(al_num_eq(r2, ref)), AcrOtp__TpResult(ref, result)), AcrOtp__TpError(r2)(_when, al_bool(al_num_eq(r2, ref)), AcrOtp__TpError(ref)), AcrOtp__TpFull(r2)(_when, al_bool(al_num_eq(r2, ref)), AcrOtp__TpFull(ref)), [sym("exit"), p, _](_when, al_equal(p, pool), AcrOtp__TpError(ref)), [sym(":down"), mr, _, _](_when, (al_bool((mref > 0)) and al_equal(mr, mref)), AcrOtp__TpError(ref)))

# One-shot submit proxy: sends TpSubmit before linking pool (so a send failure cannot propagate an
# abnormal exit into pool), then watches pool via a removable link or remote monitor.
# local
# !caps: (!io !actors)
def acr_otp__tp_submit_proxy[A, R](pool: Pid[AcrOtp__TaskPoolCmd[A, R]], arg: A, ref: int, dl: int, caller: Pid[AcrOtp__TaskPoolReply[R]], timeout_ms: int) -> str:
    sup.trap_exit(True)
    me: Pid[AcrOtp__TaskPoolReply[R]] = self()
    if (not al_truthy(acr_otp____acr_rt_pid_alive(pool))):
        send(caller, AcrOtp__TpError(ref))
        return sym("noproc")
    else:
        send(pool, AcrOtp__TpSubmit(ref, me, arg, dl))
        sup.link(pool)
        early = (
            lambda __xar_msg:
                (
                    None
                    if (__xar_msg is None)
                    else (
                        lambda __xar_m:
                            (
                                (lambda r2, result: AcrOtp__TpResult(ref, result))(__xar_m.ref, __xar_m.val)
                                if (isinstance(__xar_m, AcrOtp__TpResult) and (lambda r2, result: al_num_eq(r2, ref))(__xar_m.ref, __xar_m.val))
                                else (
                                    (lambda r2: AcrOtp__TpError(ref))(__xar_m.ref)
                                    if (isinstance(__xar_m, AcrOtp__TpError) and (lambda r2: al_num_eq(r2, ref))(__xar_m.ref))
                                    else (
                                        (lambda r2: AcrOtp__TpFull(ref))(__xar_m.ref)
                                        if (isinstance(__xar_m, AcrOtp__TpFull) and (lambda r2: al_num_eq(r2, ref))(__xar_m.ref))
                                        else None
                                    )
                                )
                            )
                    )(__xar_msg[1])
                )
        )(recv_timeout(0))
        if (not (early is None)):
            sup.unlink(pool)
            send(caller, early)
            return sym("done")
        else:
            mref = (
                lambda __xar_msg:
                    (
                        0
                        if (__xar_msg is None)
                        else (
                            lambda __xar_m:
                                (
                                    (lambda p, why: (lambda m: (al_wrap((m + 0)) if numberp(m) else -1))(monitor(pool)))(head(tail(__xar_m)), head(tail(tail(__xar_m))))
                                    if ((is_pair(__xar_m) and al_equal(head(__xar_m), sym("exit")) and (is_pair(tail(__xar_m)) and True and (is_pair(tail(tail(__xar_m))) and True and (tail(tail(tail(__xar_m))) is None)))) and (lambda p, why: (al_equal(p, pool) and al_eq(why, sym("noproc"))))(head(tail(__xar_m)), head(tail(tail(__xar_m)))))
                                    else None
                                )
                        )(__xar_msg[1])
                    )
            )(recv_timeout(0))
            if (mref < 0):
                late = (
                    lambda __xar_msg:
                        (
                            AcrOtp__TpError(ref)
                            if (__xar_msg is None)
                            else (
                                lambda __xar_m:
                                    (
                                        (lambda r2, result: AcrOtp__TpResult(ref, result))(__xar_m.ref, __xar_m.val)
                                        if (isinstance(__xar_m, AcrOtp__TpResult) and (lambda r2, result: al_num_eq(r2, ref))(__xar_m.ref, __xar_m.val))
                                        else (
                                            (lambda r2: AcrOtp__TpError(ref))(__xar_m.ref)
                                            if (isinstance(__xar_m, AcrOtp__TpError) and (lambda r2: al_num_eq(r2, ref))(__xar_m.ref))
                                            else (
                                                (lambda r2: AcrOtp__TpFull(ref))(__xar_m.ref)
                                                if (isinstance(__xar_m, AcrOtp__TpFull) and (lambda r2: al_num_eq(r2, ref))(__xar_m.ref))
                                                else None
                                            )
                                        )
                                    )
                            )(__xar_msg[1])
                        )
                )(recv_timeout(0))
                send(caller, late)
                return sym("noproc")
            else:
                rep = acr_otp__tp_proxy_wait(pool, ref, mref, timeout_ms)
                if (mref > 0):
                    acr_otp__otp_demonitor(mref)
                else:
                    sup.unlink(pool)
                send(caller, rep)
                return sym("done")

# Submit a serializable argument and block until result, worker/pool crash, full queue, or timeout
# (nil for all failures); a task still queued at its deadline is dropped unexecuted.
# !caps: (!io !actors)
def acr_otp__task_pool_submit[A, R](pool: Pid[AcrOtp__TaskPoolCmd[A, R]], arg: A, timeout_ms: int) -> R | None:
    if (not al_truthy(acr_otp____acr_rt_pid_alive(pool))):
        return None
    else:
        acr_otp__tp_flush_stale()
        me: Pid[AcrOtp__TaskPoolReply[R]] = self()
        ref_2 = acr_otp__otp_fresh_ref()
        tms = (-1 if (timeout_ms < 0) else acr_otp__otp_clamp_ms(timeout_ms))
        dl = (0 if (tms < 0) else al_wrap((sys_time_ns() + al_wrap((tms * 1000000)))))
        proxy = spawn((lambda : acr_otp__tp_submit_proxy(pool, arg, ref_2, dl, me, tms)), None)
        monitor(proxy)
        return acr_otp__recv_match_opt(tms, al_wrap((tms + 2000)), None, (AcrOtp__TpResult(r2, result))(
            _when,
            al_bool(al_num_eq(r2, ref_2)),
            acr_otp__otp_await_down(proxy),
            result
        ), AcrOtp__TpError(r2)(_when, al_bool(al_num_eq(r2, ref_2)), acr_otp__otp_await_down(proxy), None), AcrOtp__TpFull(r2)(_when, al_bool(al_num_eq(r2, ref_2)), acr_otp__otp_await_down(proxy), None), [sym("down"), p, _](_when, al_equal(p, proxy), None))

# Stop the task pool: queued and in-flight callers get TpError, then all workers stop.
# !caps: !actors
def acr_otp__task_pool_stop[A, R](pool: Pid[AcrOtp__TaskPoolCmd[A, R]]) -> bool:
    return send(pool, AcrOtp__TpPoolStop())

# Message protocol accepted by pub-sub subscribers: published events or control tags.
@dataclass(frozen=True)
class AcrOtp__PsEvent(Generic[Q]):
    topic: str
    payload: Q

@dataclass(frozen=True)
class AcrOtp__PsCtrl(Generic[Q]):
    tag: str

AcrOtp__PubSubSubMsg = AcrOtp__PsEvent[Q] | AcrOtp__PsCtrl[Q]

# Reply messages sent by a pub-sub actor back to callers.
@dataclass(frozen=True)
class AcrOtp__PubSubStopped:
    ref: int

AcrOtp__PubSubReply = AcrOtp__PubSubStopped

# Command messages accepted by a pub-sub actor.
@dataclass(frozen=True)
class AcrOtp__PsSubscribe(Generic[Q]):
    topic: str
    sub: Pid[AcrOtp__PubSubSubMsg[Q]]

@dataclass(frozen=True)
class AcrOtp__PsUnsubscribe(Generic[Q]):
    topic: str
    sub: Pid[AcrOtp__PubSubSubMsg[Q]]

@dataclass(frozen=True)
class AcrOtp__PsPublish(Generic[Q]):
    topic: str
    payload: Q

@dataclass(frozen=True)
class AcrOtp__PsStop(Generic[Q]):
    ref: int
    reply_to: Pid[AcrOtp__PubSubReply]

AcrOtp__PubSubCmd = AcrOtp__PsSubscribe[Q] | AcrOtp__PsUnsubscribe[Q] | AcrOtp__PsPublish[Q] | AcrOtp__PsStop[Q]

# Remove a subscriber pid from all topics in the topic map.
# local
def acr_otp__ps_evict_from_all[P](topics: dict[str, dict[P, bool]], ks: list[str], dead: P) -> dict[str, dict[P, bool]]:
    if (ks is None):
        return topics
    else:
        k = head(ks)
        subs = topics.get(k)
        subs1 = (map_del(subs, dead) if (dead in subs) else subs)
        topics1 = (map_del(topics, k) if al_num_eq(al_len(subs1), 0) else map_put(topics, k, subs1))
        return acr_otp__ps_evict_from_all(topics1, tail(ks), dead)

# True when pid is still subscribed to any topic.
# local
def acr_otp__ps_subscribed_p[P](topics: dict[str, dict[P, bool]], ks: list[str], who: P) -> bool:
    if (ks is None):
        return None
    elif (who in topics.get(head(ks))):
        return True
    else:
        return acr_otp__ps_subscribed_p(topics, tail(ks), who)

# Deliver one event, dropping it for a subscriber whose mailbox is full: a send that raises
# (ALIEN_ACR_MAX_MBOX back-pressure) must never crash the broker shared by every subscriber.
# local
# !caps: (!actors !try)
def acr_otp__ps_try_send[Q](sub: Pid[AcrOtp__PubSubSubMsg[Q]], msg: AcrOtp__PubSubSubMsg[Q]) -> bool:
    r = xa_try((lambda : (send(sub, msg), True)[-1]))
    return (vecp(r) and al_eq(al_at(r, 0), sym("ok")))

# Send a message to each subscriber pid for a topic (lossy only for overloaded subscribers).
# local
# !caps: (!actors !try)
def acr_otp__ps_fanout[Q](ks: list[Pid[AcrOtp__PubSubSubMsg[Q]]], topic: str, payload: Q) -> bool:
    if (ks is None):
        return True
    else:
        acr_otp__ps_try_send(head(ks), AcrOtp__PsEvent(topic, payload))
        return acr_otp__ps_fanout(tail(ks), topic, payload)

# Cancel and forget the remote monitor of a subscriber that left its last topic. A local monitor (ref 0)
# cannot be cancelled, so its entry stays until the subscriber's 'down and a re-subscribe reuses it
# instead of stacking one more uncancellable monitor per subscribe/unsubscribe cycle.
# local
# !caps: !actors
def acr_otp__ps_prune[Q](topics: dict[str, dict[Pid[AcrOtp__PubSubSubMsg[Q]], bool]], monitored: dict[Pid[AcrOtp__PubSubSubMsg[Q]], int], who: Pid[AcrOtp__PubSubSubMsg[Q]]) -> dict[Pid[AcrOtp__PubSubSubMsg[Q]], int]:
    if ((who in monitored) and
        (monitored.get(who) > 0) and
        (not al_truthy(acr_otp__ps_subscribed_p(topics, map_keys(topics), who)))):
        acr_otp__otp_demonitor(monitored.get(who))
        return map_del(monitored, who)
    else:
        return monitored

# Give a stopping caller time to drain its mailbox before dropping an undeliverable acknowledgment.
# local
# !caps: (!actors !try)
def acr_otp__ps_ack_stop(to: Pid[AcrOtp__PubSubReply], reply: AcrOtp__PubSubReply, retries: int) -> bool:
    r = xa_try((lambda : send(to, reply)))
    if al_eq(al_at(r, 0), sym("ok")):
        return True
    elif (retries <= 0):
        return None
    else:
        __xar_msg = recv_timeout(10)  # recv-match
        if __xar_msg is None:
            return acr_otp__ps_ack_stop(to, reply, al_wrap((retries - 1)))
        else:
            return None

# Pub-sub monitor bookkeeping without spawning an actor: a local subscriber (monitor ref 0) stays in the
# monitored set after leaving its last topic, since its runtime monitor cannot be cancelled and a new one
# per re-subscribe would leak, and a subscriber still in another topic keeps its local or remote entry.
# !caps: !actors
def acr_otp__acr_otp_self_check() -> bool:
    who: Pid[AcrOtp__PubSubSubMsg[str]] = self()
    topics = map_put({}, sym("other"), map_put({}, who, True))
    local = map_put({}, who, 0)
    remote = map_put({}, who, 7)
    return (
        al_bool((who in acr_otp__ps_prune({}, local, who))) and
        (
            al_bool((who in acr_otp__ps_prune(topics, local, who))) and
            al_bool((who in acr_otp__ps_prune(topics, remote, who)))
        )
    )

# Pub-sub actor main recv-match TCO loop managing topics, subscribers, and monitors; monitored maps each
# watched subscriber to its remote monitor ref (pruned on its last unsubscribe) or 0 for a local monitor
# (kept until its 'down, since the runtime cannot cancel it).
#   Runtime monitor delivery is best effort when the broker mailbox fills;
#   an explicit unsubscribe does not depend on a monitor notice.
# local
# !caps: (!actors !try)
def acr_otp__ps_loop[Q](topics: dict[str, dict[Pid[AcrOtp__PubSubSubMsg[Q]], bool]], monitored: dict[Pid[AcrOtp__PubSubSubMsg[Q]], int]) -> str:
    __xar_msg = recv()  # recv-match
    match __xar_msg:
        case AcrOtp__PsSubscribe(topic, subscriber):
            subs = (topics.get(topic) if (topic in topics) else {})
            subs1 = map_put(subs, subscriber, True)
            topics1 = map_put(topics, topic, subs1)
            monitored1 = (
                monitored
                if (subscriber in monitored)
                else (
                    lambda mr:
                        map_put(monitored, subscriber, (al_wrap((mr + 0)) if numberp(mr) else 0))
                )(monitor(subscriber))
            )
            return acr_otp__ps_loop(topics1, monitored1)
        case AcrOtp__PsUnsubscribe(topic, subscriber):
            if (topic in topics):
                subs = topics.get(topic)
                subs1 = (map_del(subs, subscriber) if (subscriber in subs) else subs)
                topics1 = (map_del(topics, topic) if al_num_eq(al_len(subs1), 0) else map_put(topics, topic, subs1))
                return acr_otp__ps_loop(topics1, acr_otp__ps_prune(topics1, monitored, subscriber))
            else:
                return acr_otp__ps_loop(topics, monitored)
        case AcrOtp__PsPublish(topic, payload):
            if (topic in topics):
                subs = topics.get(topic)
                acr_otp__ps_fanout(map_keys(subs), topic, payload)
                return acr_otp__ps_loop(topics, monitored)
            else:
                return acr_otp__ps_loop(topics, monitored)
        case [_xa_m0, dead_pid, _] if _xa_m0 == sym("down"):
            if (al_truthy(pidp(dead_pid)) and (dead_pid in monitored)):
                return acr_otp__ps_loop(acr_otp__ps_evict_from_all(topics, map_keys(topics), dead_pid), map_del(monitored, dead_pid))
            else:
                return acr_otp__ps_loop(topics, monitored)
        case [_xa_m0, mr, dead_pid, _] if _xa_m0 == sym(":down"):
            if (al_truthy(pidp(dead_pid)) and
                (dead_pid in monitored) and
                al_equal(monitored.get(dead_pid), mr)):
                return acr_otp__ps_loop(acr_otp__ps_evict_from_all(topics, map_keys(topics), dead_pid), map_del(monitored, dead_pid))
            else:
                return acr_otp__ps_loop(topics, monitored)
        case AcrOtp__PsStop(ref_2, from_):
            acr_otp__ps_ack_stop(from_, AcrOtp__PubSubStopped(ref_2), 50)
            return sym("stopped")
        case _:
            return acr_otp__ps_loop(topics, monitored)

# Start a pub-sub actor managing topic subscriptions with automatic dead-subscriber eviction; it needs
# !try because fanout drops (rather than crashes on) events for subscribers whose mailbox is full.
# !caps: (!actors !try)
def acr_otp__pubsub_start[Q]() -> Pid[AcrOtp__PubSubCmd[Q]]:
    return spawn((lambda : acr_otp__ps_loop({}, {})), None)

# Subscribe a pid to a topic on the pub-sub actor.
# !caps: !actors
def acr_otp__pubsub_subscribe[Q](ps: Pid[AcrOtp__PubSubCmd[Q]], topic: str, subscriber: Pid[AcrOtp__PubSubSubMsg[Q]]) -> bool:
    return send(ps, AcrOtp__PsSubscribe(topic, subscriber))

# Unsubscribe a pid from a topic on the pub-sub actor.
# !caps: !actors
def acr_otp__pubsub_unsubscribe[Q](ps: Pid[AcrOtp__PubSubCmd[Q]], topic: str, subscriber: Pid[AcrOtp__PubSubSubMsg[Q]]) -> bool:
    return send(ps, AcrOtp__PsUnsubscribe(topic, subscriber))

# Publish a message to all subscribers of a topic.
# !caps: !actors
def acr_otp__pubsub_publish[Q](ps: Pid[AcrOtp__PubSubCmd[Q]], topic: str, msg: Q) -> bool:
    return send(ps, AcrOtp__PsPublish(topic, msg))

# Discard pub-sub stop replies left over from earlier timed-out calls.
# local
# !caps: !actors
def acr_otp__ps_flush_stale() -> bool:
    __xar_msg = recv_timeout(0)  # recv-match
    if __xar_msg is None:
        return True
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrOtp__PubSubStopped(_):
                return acr_otp__ps_flush_stale()

# Request broker shutdown and wait for its acknowledgment, preserving unrelated caller messages.
# !caps: (!io !actors)
def acr_otp__pubsub_stop[Q](ps: Pid[AcrOtp__PubSubCmd[Q]]) -> bool:
    if (not al_truthy(acr_otp____acr_rt_pid_alive(ps))):
        return None
    else:
        acr_otp__ps_flush_stale()
        me: Pid[AcrOtp__PubSubReply] = self()
        ref_2 = acr_otp__otp_fresh_ref()
        send(ps, AcrOtp__PsStop(ref_2, me))
        __xar_msg = recv_timeout(5000)  # recv-match
        if __xar_msg is None:
            return None
        else:
            __xar_m = __xar_msg[1]
            match __xar_m:
                case AcrOtp__PubSubStopped(r2) if al_num_eq(r2, ref_2):
                    return True

