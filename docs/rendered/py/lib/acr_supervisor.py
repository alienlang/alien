# [Alien pure view (python) | 36 fns, 1 structs | 26 effectful]
# effects: spawn=2
from __future__ import annotations
from dataclasses import dataclass
from typing import Generic, TypeVar
I = TypeVar("I")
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
def al_equal(a, b):  # equal: structural (bool != int, int != float, type-exact dict keys); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if a == b else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_supervisor

# export: link, unlink, trap-exit, exit-actor, start-supervisor, start-supervisor-opts, acr-child-spec, start-supervisor-typed, start-supervisor-typed-opts, childspec, suppid, supnotice, supctl

# Supervised child handle: the supervisor itself only ever sends the 'start gate symbol to a child
# (links, monitors, and exit signals carry no mailbox message), so children are (pid sym) handles.
type AcrSupervisor__SupPid = Pid[str]

# Child id as carried in specs, notices, and summaries: the symbol of the documented
# (list id fn args) child-spec convention (ids of other types still flow through the gradual lookup).
type AcrSupervisor__ChildId = str

# Statically typed supervised child: an id plus the nullary entry thunk the supervisor starts and
# restarts. The !e parameter publishes that thunk's capabilities, so starting it needs no dynamic call.
@dataclass(frozen=True)
class AcrSupervisor__ChildSpec(Generic[I, R]):
    id: I
    start: Callable[[], R]

# Running supervised child record carrying live pid, child id, and the spec that (re)starts it.
type AcrSupervisor__ChildEntry[I, R] = tuple[AcrSupervisor__SupPid, AcrSupervisor__ChildId, AcrSupervisor__ChildSpec[I, R]]

# Child summary pair (list id pid) sent in sup-ready, children, and children-restarted notices.
type AcrSupervisor__ChildSummaryItem = tuple[AcrSupervisor__ChildId, list[AcrSupervisor__SupPid]]

# Split result around a crashed child: #(prefix-entries crashed-entry suffix-entries).
type AcrSupervisor__ChildSplit[I, R] = tuple[list[AcrSupervisor__ChildEntry[I, R]], AcrSupervisor__ChildEntry[I, R], list[AcrSupervisor__ChildEntry[I, R]]]

# Parent notice protocol: the (list tag ...) notices a supervisor sends to the actor that started it
# (sup-ready, children, child-done, child-restarted, children-restarted, sup-max-restarts, sup-stopped),
# whose elements are tags and ids, pids, restart counts, and child summaries.
type AcrSupervisor__SupNotice = list[str | int | AcrSupervisor__SupPid | list[AcrSupervisor__ChildSummaryItem]]

# Supervisor control protocol: bare 'stop or list-shaped requests ((list 'stop reply-to),
# (list 'which-children reply-to)) carrying a (pid SupNotice) reply handle.
type AcrSupervisor__SupCtl = str | list[str | Pid[AcrSupervisor__SupNotice]]

# Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_link) p).
# Calls (self) so stock -O2 leaf inlining never eliminates the direct call site.
# local
# !caps: !actors
def acr_supervisor____acr_rt_link[M](p: Pid[M]) -> bool:
    _s = self()
    return al_eq(p, _s)

# Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_unlink) p).
# local
# !caps: !actors
def acr_supervisor____acr_rt_unlink[M](p: Pid[M]) -> bool:
    _s = self()
    return al_eq(p, _s)

# Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_trap_exit) flag).
# local
# !caps: !actors
def acr_supervisor____acr_rt_trap_exit(flag: bool) -> bool:
    _s = self()
    if al_truthy(flag):
        return True
    else:
        return None

# Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_exit_signal) p reason).
# local
# !caps: !actors
def acr_supervisor____acr_rt_exit_signal[M, A](p: Pid[M], reason: A) -> bool:
    _s = self()
    if al_eq(p, _s):
        return al_bool((not (reason is None)))
    else:
        return True

# Establish a bidirectional supervision link between the current actor and target pid p,
# whose message protocol m stays opaque to the link.
# !caps: !actors
def acr_supervisor__link[M](p: Pid[M]) -> bool:
    return acr_supervisor____acr_rt_link(p)

# Remove a bidirectional supervision link between the current actor and target pid p.
# !caps: !actors
def acr_supervisor__unlink[M](p: Pid[M]) -> bool:
    return acr_supervisor____acr_rt_unlink(p)

# Enable or disable exit trapping on the current actor, returning the previous boolean state.
# !caps: !actors
def acr_supervisor__trap_exit(flag: bool) -> bool:
    return acr_supervisor____acr_rt_trap_exit(flag)

# Send a supervision exit signal with reason to target pid p (an exit signal is not a mailbox
# message, so p's own protocol m is unconstrained).
# !caps: !actors
def acr_supervisor__exit_actor[M, A](p: Pid[M], reason: A) -> bool:
    return acr_supervisor____acr_rt_exit_signal(p, reason)

# Gate the child until its link is installed, even if its body exits immediately.
# The spec's !e instantiation keeps the entry call statically checked instead of dynamic.
# local
# !caps: (!actors !e)
def acr_supervisor__sup_spawn_child[I, R](spec: AcrSupervisor__ChildSpec[I, R]) -> AcrSupervisor__SupPid:
    p = spawn((lambda : (recv(), acr_supervisor__childspec_start(spec)())[-1]), None)
    acr_supervisor__link(p)
    send(p, sym("start"))
    return p

# Check that apply can consume the argument list before starting any actors.
# local
def acr_supervisor__sup_proper_list_p[A](xs0: A) -> bool:
    xs = (sym("xs") if al_num_eq(0, 1) else xs0)
    if (xs is None):
        return True
    elif pairp(xs):
        return acr_supervisor__sup_proper_list_p(tail(xs))
    else:
        return None

# A child spec is exactly three fields, with a callable and proper argument list.
# local
def acr_supervisor__sup_child_spec_p[A](spec0: A) -> bool:
    spec = (sym("spec") if al_num_eq(0, 1) else spec0)
    match spec:
        case [_, fn, args]:
            return (acr_supervisor__sup_proper_list_p(args) if al_truthy(functionp(fn)) else None)
        case _:
            return None

# Reject a malformed child spec before starting the supervisor or any of its children.
# local
def acr_supervisor__sup_check_child_specs[E](specs: list[E]) -> bool:
    if (specs is None):
        return True
    elif al_truthy(acr_supervisor__sup_child_spec_p(head(specs))):
        return acr_supervisor__sup_check_child_specs(tail(specs))
    else:
        raise RuntimeError("supervisor: child spec must be (list id fn args)")

# Spawn and link every validated child spec, preserving declaration order.
# local
# !caps: (!actors !e)
def acr_supervisor__sup_spawn_all[I, R](specs: list[AcrSupervisor__ChildSpec[I, R]], acc: list[AcrSupervisor__ChildEntry[I, R]]) -> list[AcrSupervisor__ChildEntry[I, R]]:
    if (specs is None):
        return reverse(acc)
    else:
        sp = head(specs)
        cpid = acr_supervisor__sup_spawn_child(sp)
        return acr_supervisor__sup_spawn_all(tail(specs), cons([cpid, nth(0, [acr_supervisor__childspec_id(sp), sym("id")]), sp], acc))

# Respawn and link every child from existing ChildEntry tuples, preserving spec order.
# local
# !caps: (!actors !e)
def acr_supervisor__sup_respawn_all[I, R](entries: list[AcrSupervisor__ChildEntry[I, R]], acc: list[AcrSupervisor__ChildEntry[I, R]]) -> list[AcrSupervisor__ChildEntry[I, R]]:
    if (entries is None):
        return reverse(acc)
    else:
        ent = head(entries)
        sp = al_at(ent, 2)
        cpid = acr_supervisor__sup_spawn_child(sp)
        return acr_supervisor__sup_respawn_all(tail(entries), cons([cpid, al_at(ent, 1), sp], acc))

# Collect (list id pid) pairs for all currently supervised children.
# local
# !caps: !e
def acr_supervisor__sup_child_summary[I, R](children: list[AcrSupervisor__ChildEntry[I, R]], acc: list[AcrSupervisor__ChildSummaryItem]) -> list[AcrSupervisor__ChildSummaryItem]:
    if (children is None):
        return reverse(acc)
    else:
        ent = head(children)
        return acr_supervisor__sup_child_summary(tail(children), cons(cons(al_at(ent, 1), cons(al_at(ent, 0), None)), acc))

# Look up a child entry by pid, or return nil.
# local
# !caps: !e
def acr_supervisor__sup_find_child[I, R](children: list[AcrSupervisor__ChildEntry[I, R]], target_pid: AcrSupervisor__SupPid) -> AcrSupervisor__ChildEntry[I, R] | None:
    if (children is None):
        return None
    elif al_equal(al_at(head(children), 0), target_pid):
        return head(children)
    else:
        return acr_supervisor__sup_find_child(tail(children), target_pid)

# Remove the child entry matching dead-pid from children.
# local
# !caps: !e
def acr_supervisor__sup_remove_child[I, R](children: list[AcrSupervisor__ChildEntry[I, R]], dead_pid: AcrSupervisor__SupPid, acc: list[AcrSupervisor__ChildEntry[I, R]]) -> list[AcrSupervisor__ChildEntry[I, R]]:
    if (children is None):
        return reverse(acc)
    else:
        ent = head(children)
        if al_equal(al_at(ent, 0), dead_pid):
            return acr_supervisor__sup_remove_child(tail(children), dead_pid, acc)
        else:
            return acr_supervisor__sup_remove_child(tail(children), dead_pid, cons(ent, acc))

# Replace the pid of the child entry matching dead-pid with new-pid.
# local
# !caps: !e
def acr_supervisor__sup_replace_child[I, R](children: list[AcrSupervisor__ChildEntry[I, R]], dead_pid: AcrSupervisor__SupPid, new_pid: AcrSupervisor__SupPid, acc: list[AcrSupervisor__ChildEntry[I, R]]) -> list[AcrSupervisor__ChildEntry[I, R]]:
    if (children is None):
        return reverse(acc)
    else:
        ent = head(children)
        if al_equal(al_at(ent, 0), dead_pid):
            return acr_supervisor__sup_replace_child(tail(children), dead_pid, new_pid, cons([new_pid, al_at(ent, 1), al_at(ent, 2)], acc))
        else:
            return acr_supervisor__sup_replace_child(tail(children), dead_pid, new_pid, cons(ent, acc))

# Monitor, unlink, and send untrappable 'kill to every child in children order before awaiting exits.
# local
# !caps: !actors
def acr_supervisor__sup_send_kills[I, R](children: list[AcrSupervisor__ChildEntry[I, R]]) -> bool:
    if (children is None):
        return True
    else:
        cpid = al_at(head(children), 0)
        monitor(cpid)
        acr_supervisor__unlink(cpid)
        acr_supervisor__exit_actor(cpid, sym("kill"))
        return acr_supervisor__sup_send_kills(tail(children))

# Block until a 'down notice arrives for cpid, re-sending 'kill every 5s until it terminates.
# local
# !caps: !actors
def acr_supervisor__sup_await_down(cpid: AcrSupervisor__SupPid) -> bool:
    done = (
        lambda __xar_msg:
            (
                None
                if (__xar_msg is None)
                else (
                    lambda __xar_m:
                        (
                            (lambda p: True)(head(tail(__xar_m)))
                            if ((is_pair(__xar_m) and al_equal(head(__xar_m), sym("down")) and (is_pair(tail(__xar_m)) and True and (is_pair(tail(tail(__xar_m))) and True and (tail(tail(tail(__xar_m))) is None)))) and (lambda p: al_equal(p, cpid))(head(tail(__xar_m))))
                            else None
                        )
                )(__xar_msg[1])
            )
    )(recv_timeout(5000))
    if al_truthy(done):
        return True
    else:
        acr_supervisor__exit_actor(cpid, sym("kill"))
        return acr_supervisor__sup_await_down(cpid)

# Wait for every child in children to deliver its 'down notice.
# local
# !caps: !actors
def acr_supervisor__sup_await_all[I, R](children: list[AcrSupervisor__ChildEntry[I, R]]) -> bool:
    if (children is None):
        return True
    else:
        acr_supervisor__sup_await_down(al_at(head(children), 0))
        return acr_supervisor__sup_await_all(tail(children))

# Monitor, unlink, and send untrappable 'kill to all children first, then await every 'down
# notice so old children are dead before replacements spawn or stop confirmation is sent.
# local
# !caps: !actors
def acr_supervisor__sup_kill_all[I, R](children: list[AcrSupervisor__ChildEntry[I, R]]) -> bool:
    acr_supervisor__sup_send_kills(children)
    return acr_supervisor__sup_await_all(children)

# Split children around target-pid into #(prefix entry suffix) preserving spec order, or nil if absent.
# local
# !caps: !e
def acr_supervisor__sup_split_at[I, R](children: list[AcrSupervisor__ChildEntry[I, R]], target_pid: AcrSupervisor__SupPid, prefix_rev: list[AcrSupervisor__ChildEntry[I, R]]) -> AcrSupervisor__ChildSplit[I, R] | None:
    if (children is None):
        return None
    elif al_equal(al_at(head(children), 0), target_pid):
        return [reverse(prefix_rev), head(children), tail(children)]
    else:
        return acr_supervisor__sup_split_at(tail(children), target_pid, cons(head(children), prefix_rev))

# Prune restart timestamps strictly older than cutoff (now - window_ns).
# local
def acr_supervisor__sup_prune_ts(ts_list: list[int], cutoff: int, acc: list[int]) -> list[int]:
    if (ts_list is None):
        return reverse(acc)
    else:
        t0 = head(ts_list)
        if (t0 >= cutoff):
            return acr_supervisor__sup_prune_ts(tail(ts_list), cutoff, cons(t0, acc))
        else:
            return acr_supervisor__sup_prune_ts(tail(ts_list), cutoff, acc)

# Validate supervision restart strategy symbol, aborting on unsupported strategy names.
# local
def acr_supervisor__sup_check_strategy(strategy: str) -> str:
    if (al_eq(strategy, sym("one-for-one")) or
        al_eq(strategy, sym("one-for-all")) or
        al_eq(strategy, sym("rest-for-one"))):
        return strategy
    else:
        raise RuntimeError(("supervisor: unsupported strategy: " + str(strategy)))

# Main supervisor event loop supporting one-for-one, one-for-all, rest-for-one, and sliding restart intensity.
# Parent notices are consed so every element checks against the typed SupNotice handle protocol.
# local
# !caps: (!io !actors !e)
def acr_supervisor__sup_loop[I, R](parent: Pid[AcrSupervisor__SupNotice], strategy: str, children: list[AcrSupervisor__ChildEntry[I, R]], restart_ts: list[int], max_restarts: int, max_seconds: int) -> str:
    msg = recv()
    if al_eq(msg, sym("stop")):
        acr_supervisor__sup_kill_all(reverse(children))
        send(parent, cons(sym("sup-stopped"), cons(self(), None)))
        return sym("stopped")
    elif (pairp(msg) and al_eq(head(msg), sym("stop")) and pairp(tail(msg))):
        acr_supervisor__sup_kill_all(reverse(children))
        reply_to = nth(1, msg)
        if al_truthy(pidp(reply_to)):
            send(reply_to, [sym("sup-stopped"), self()])
        else:
            send(parent, cons(sym("sup-stopped"), cons(self(), None)))
        return sym("stopped")
    elif (pairp(msg) and al_eq(head(msg), sym("which-children")) and pairp(tail(msg))):
        reply_to = nth(1, msg)
        if al_truthy(pidp(reply_to)):
            send(reply_to, [sym("children"), acr_supervisor__sup_child_summary(children, None)])
        return acr_supervisor__sup_loop(parent, strategy, children, restart_ts, max_restarts, max_seconds)
    elif (pairp(msg) and al_eq(head(msg), sym("exit")) and pairp(tail(msg)) and pairp(tail(tail(msg)))):
        dead_pid = nth(1, msg)
        reason = nth(2, msg)
        entry = (acr_supervisor__sup_find_child(children, dead_pid) if al_truthy(pidp(dead_pid)) else None)
        if (al_truthy(pidp(dead_pid)) and al_equal(dead_pid, parent)):
            acr_supervisor__sup_kill_all(reverse(children))
            if al_eq(reason, sym("normal")):
                return sym("parent-exit")
            else:
                raise RuntimeError(("supervisor: parent exited: " + str(reason)))
        elif ((entry is None) or (not al_truthy(pidp(dead_pid)))):
            return acr_supervisor__sup_loop(parent, strategy, children, restart_ts, max_restarts, max_seconds)
        elif al_eq(reason, sym("normal")):
            send(parent, cons(sym("child-done"), cons(al_at(entry, 1), cons(dead_pid, None))))
            return acr_supervisor__sup_loop(parent, strategy, acr_supervisor__sup_remove_child(children, dead_pid, None), restart_ts, max_restarts, max_seconds)
        else:
            now = sys_time_ns()
            win_sec = (1 if (max_seconds < 1) else (1000000000 if (max_seconds > 1000000000) else max_seconds))
            window_ns = (win_sec * 1000000000)
            cutoff = (now - window_ns)
            recent = cons(now, acr_supervisor__sup_prune_ts(restart_ts, cutoff, None))
            recent_count = al_len(recent)
            cid = al_at(entry, 1)
            if (recent_count > max_restarts):
                acr_supervisor__sup_kill_all(reverse(acr_supervisor__sup_remove_child(children, dead_pid, None)))
                send(
                    parent,
                    cons(sym("sup-max-restarts"), cons(cid, cons(dead_pid, cons(al_wrap((recent_count - 1)), None))))
                )
                return sym("max-restarts")
            elif al_eq(strategy, sym("one-for-all")):
                others = acr_supervisor__sup_remove_child(children, dead_pid, None)
                _kill = acr_supervisor__sup_kill_all(reverse(others))
                next_children = acr_supervisor__sup_respawn_all(children, None)
                send(
                    parent,
                    cons(
                        sym("children-restarted"),
                        cons(
                            strategy,
                            cons(
                                cid,
                                cons(
                                    dead_pid,
                                    cons(acr_supervisor__sup_child_summary(next_children, None), cons(recent_count, None))
                                )
                            )
                        )
                    )
                )
                return acr_supervisor__sup_loop(parent, strategy, next_children, recent, max_restarts, max_seconds)
            elif al_eq(strategy, sym("rest-for-one")):
                sp = acr_supervisor__sup_split_at(children, dead_pid, None)
                if (sp is None):
                    return acr_supervisor__sup_loop(parent, strategy, children, recent, max_restarts, max_seconds)
                else:
                    prefix = al_at(sp, 0)
                    crashed = al_at(sp, 1)
                    suffix = al_at(sp, 2)
                    _kill = acr_supervisor__sup_kill_all(reverse(suffix))
                    restarted = acr_supervisor__sup_respawn_all(cons(crashed, suffix), None)
                    next_children = append(prefix, restarted)
                    send(
                        parent,
                        cons(
                            sym("children-restarted"),
                            cons(
                                strategy,
                                cons(
                                    cid,
                                    cons(
                                        dead_pid,
                                        cons(acr_supervisor__sup_child_summary(next_children, None), cons(recent_count, None))
                                    )
                                )
                            )
                        )
                    )
                    return acr_supervisor__sup_loop(parent, strategy, next_children, recent, max_restarts, max_seconds)
            else:
                sp = al_at(entry, 2)
                new_pid = acr_supervisor__sup_spawn_child(sp)
                next_children = acr_supervisor__sup_replace_child(children, dead_pid, new_pid, None)
                send(
                    parent,
                    cons(sym("child-restarted"), cons(cid, cons(dead_pid, cons(new_pid, cons(recent_count, None)))))
                )
                return acr_supervisor__sup_loop(parent, strategy, next_children, recent, max_restarts, max_seconds)
    else:
        return acr_supervisor__sup_loop(parent, strategy, children, restart_ts, max_restarts, max_seconds)

# Supervisor actor entry: enables trap-exit, spawns/links children, notifies parent, and loops.
# local
# !caps: (!io !actors !e)
def acr_supervisor__sup_entry[I, R](parent: Pid[AcrSupervisor__SupNotice], strategy: str, child_specs: list[AcrSupervisor__ChildSpec[I, R]], max_restarts: int, max_seconds: int) -> str:
    acr_supervisor__trap_exit(True)
    children = acr_supervisor__sup_spawn_all(child_specs, None)
    send(
        parent,
        cons(sym("sup-ready"), cons(self(), cons(acr_supervisor__sup_child_summary(children, None), None)))
    )
    return acr_supervisor__sup_loop(parent, strategy, children, None, max_restarts, max_seconds)

# Spawn the supervisor actor itself, which owns starting and restarting the given specs.
# local
# !caps: (!io !actors !e)
def acr_supervisor__sup_start[I, R](parent: Pid[AcrSupervisor__SupNotice], strategy: str, child_specs: list[AcrSupervisor__ChildSpec[I, R]], max_restarts: int, max_seconds: int) -> Pid[AcrSupervisor__SupCtl]:
    return spawn(
        (lambda : acr_supervisor__sup_entry(parent, strategy, child_specs, max_restarts, max_seconds)),
        None
    )

# Build a typed child spec for start-supervisor-typed from an id and a nullary entry thunk.
# Taking !e here is what stops a pure caller from smuggling in an effectful child.
# !caps: !e
def acr_supervisor__acr_child_spec[I, R](id: I, start: Callable[[], R]) -> AcrSupervisor__ChildSpec[I, R]:
    return acr_supervisor__make_childspec(id, start)

# Start a supervisor over typed child specs with an explicit sliding intensity window
# (max-restarts in max-seconds). Every child start is checked through !e, so nothing here is dynamic.
# !caps: (!io !actors !e)
def acr_supervisor__start_supervisor_typed_opts[I, R](strategy: str, child_specs: list[AcrSupervisor__ChildSpec[I, R]], max_restarts: int, max_seconds: int) -> Pid[AcrSupervisor__SupCtl]:
    return acr_supervisor__sup_start(self(), acr_supervisor__sup_check_strategy(strategy), child_specs, max_restarts, max_seconds)

# Start a supervisor over typed child specs with the default 60-second restart-intensity window.
# !caps: (!io !actors !e)
def acr_supervisor__start_supervisor_typed[I, R](strategy: str, child_specs: list[AcrSupervisor__ChildSpec[I, R]], max_restarts: int) -> Pid[AcrSupervisor__SupCtl]:
    return acr_supervisor__start_supervisor_typed_opts(strategy, child_specs, max_restarts, 60)

# Child spec built from a legacy untyped (list id fn args) entry: its callable publishes no effects,
# so only this adapter is instantiated at !dyn and pays for dynamic application.
type AcrSupervisor__LegacySpec[I, R] = AcrSupervisor__ChildSpec[I, R]

# Convert one validated legacy child spec into a ChildSpec whose thunk applies fn to args.
# local
# !caps: !dyn
def acr_supervisor__legacy_child_spec[E, I, R](spec0: E) -> AcrSupervisor__LegacySpec[I, R]:
    spec = nth(0, [spec0, sym("spec")])
    cfn = nth(1, spec)
    cargs = nth(2, spec)
    return acr_supervisor__make_childspec(nth(0, spec), (lambda : cfn(*cargs)))

# Convert a validated legacy child-spec list into typed specs, preserving declaration order.
# local
# !caps: !dyn
def acr_supervisor__legacy_child_specs[E, I, R](specs: list[E], acc: list[AcrSupervisor__LegacySpec[I, R]]) -> list[AcrSupervisor__LegacySpec[I, R]]:
    if (specs is None):
        return reverse(acc)
    else:
        return acr_supervisor__legacy_child_specs(tail(specs), cons(acr_supervisor__legacy_child_spec(head(specs)), acc))

# Validate the complete legacy child list in the caller, then start the supervisor on typed specs.
# local
# !caps: (!io !actors !dyn)
def acr_supervisor__sup_start_legacy[E](parent: Pid[AcrSupervisor__SupNotice], strategy: str, child_specs: list[E], max_restarts: int, max_seconds: int) -> Pid[AcrSupervisor__SupCtl]:
    acr_supervisor__sup_check_child_specs(child_specs)
    return acr_supervisor__sup_start(parent, strategy, acr_supervisor__legacy_child_specs(child_specs, None), max_restarts, max_seconds)

# Start a supervisor actor with strategy ('one-for-one, 'one-for-all, or 'rest-for-one),
# child-specs (list of (list id fn args)), and sliding intensity window (max-restarts in max-seconds).
# !caps: (!io !actors !dyn)
def acr_supervisor__start_supervisor_opts[E](strategy: str, child_specs: list[E], max_restarts: int, max_seconds: int) -> Pid[AcrSupervisor__SupCtl]:
    return acr_supervisor__sup_start_legacy(self(), acr_supervisor__sup_check_strategy(strategy), child_specs, max_restarts, max_seconds)

# Start a supervisor actor with a default 60-second sliding restart-intensity window.
# Accepts (strategy specs max-restarts) or legacy (parent-pid specs max-restarts) as one-for-one.
# !caps: (!io !actors !dyn)
def acr_supervisor__start_supervisor[S, E](strategy_or_parent: S, child_specs: list[E], max_restarts: int) -> Pid[AcrSupervisor__SupCtl]:
    if al_truthy(pidp(strategy_or_parent)):
        parent = nth(0, [strategy_or_parent, sym("pid")])
        return acr_supervisor__sup_start_legacy(parent, sym("one-for-one"), child_specs, max_restarts, 60)
    elif symbolp(strategy_or_parent):
        return acr_supervisor__sup_start_legacy(self(), acr_supervisor__sup_check_strategy(string_to_symbol(str(strategy_or_parent))), child_specs, max_restarts, 60)
    else:
        raise RuntimeError(("supervisor: expected strategy symbol or parent pid, got: " + str(strategy_or_parent)))

