# [Alien pure view (python) | 23 fns, 0 structs | 15 effectful]
# effects: spawn=3
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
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
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_supervisor

# export: link, unlink, trap-exit, exit-actor, start-supervisor, start-supervisor-opts

# Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_link) p).
# Calls (self) so stock -O2 leaf inlining never eliminates the direct call site.
# local
# !caps: (!actors)
def acr_supervisor____acr_rt_link(p: Pid):
    _s = self()
    return al_eq(p, _s)

# Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_unlink) p).
# local
# !caps: (!actors)
def acr_supervisor____acr_rt_unlink(p: Pid):
    _s = self()
    return al_eq(p, _s)

# Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_trap_exit) flag).
# local
# !caps: (!actors)
def acr_supervisor____acr_rt_trap_exit(flag):
    _s = self()
    if al_truthy(flag):
        return True
    else:
        return None

# Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_exit_signal) p reason).
# local
# !caps: (!actors)
def acr_supervisor____acr_rt_exit_signal(p: Pid, reason):
    _s = self()
    if al_eq(p, _s):
        return al_bool((not (reason is None)))
    else:
        return True

# Establish a bidirectional supervision link between the current actor and target pid p.
# !caps: (!actors)
def acr_supervisor__link(p: Pid):
    return acr_supervisor____acr_rt_link(p)

# Remove a bidirectional supervision link between the current actor and target pid p.
# !caps: (!actors)
def acr_supervisor__unlink(p: Pid):
    return acr_supervisor____acr_rt_unlink(p)

# Enable or disable exit trapping on the current actor, returning the previous boolean state.
# !caps: (!actors)
def acr_supervisor__trap_exit(flag):
    return acr_supervisor____acr_rt_trap_exit(flag)

# Send an supervision exit signal with reason to target pid p.
# !caps: (!actors)
def acr_supervisor__exit_actor(p: Pid, reason):
    return acr_supervisor____acr_rt_exit_signal(p, reason)

# Gate the child until its link is installed, even if its body exits immediately.
# local
# !caps: (!actors !dyn)
def acr_supervisor__sup_spawn_child(fn, args) -> Pid:
    p = spawn((lambda : (recv(), fn(*args))[-1]), None)
    acr_supervisor__link(p)
    send(p, sym("start"))
    return p

# Spawn and link every child spec (list id fn args), returning list of (list pid id fn args).
# local
# !caps: (!actors !dyn)
def acr_supervisor__sup_spawn_all(specs, acc):
    if (specs is None):
        return reverse(acc)
    else:
        sp = head(specs)
        cid = nth(0, sp)
        cfn = nth(1, sp)
        cargs = nth(2, sp)
        cpid = acr_supervisor__sup_spawn_child(cfn, cargs)
        return acr_supervisor__sup_spawn_all(tail(specs), cons([cpid, cid, cfn, cargs], acc))

# Collect (list id pid) pairs for all currently supervised children.
# local
def acr_supervisor__sup_child_summary(children, acc):
    if (children is None):
        return reverse(acc)
    else:
        e = head(children)
        return acr_supervisor__sup_child_summary(tail(children), cons([nth(1, e), nth(0, e)], acc))

# Look up a child entry (list pid id fn args) by pid, or return nil.
# local
def acr_supervisor__sup_find_child(children, target_pid):
    if (children is None):
        return None
    elif al_equal(nth(0, head(children)), target_pid):
        return head(children)
    else:
        return acr_supervisor__sup_find_child(tail(children), target_pid)

# Remove the child entry matching dead-pid from children.
# local
def acr_supervisor__sup_remove_child(children, dead_pid, acc):
    if (children is None):
        return reverse(acc)
    else:
        e = head(children)
        if al_equal(nth(0, e), dead_pid):
            return acr_supervisor__sup_remove_child(tail(children), dead_pid, acc)
        else:
            return acr_supervisor__sup_remove_child(tail(children), dead_pid, cons(e, acc))

# Replace the pid of the child entry matching dead-pid with new-pid.
# local
def acr_supervisor__sup_replace_child(children, dead_pid, new_pid, acc):
    if (children is None):
        return reverse(acc)
    else:
        e = head(children)
        if al_equal(nth(0, e), dead_pid):
            return acr_supervisor__sup_replace_child(tail(children), dead_pid, new_pid, cons([new_pid, nth(1, e), nth(2, e), nth(3, e)], acc))
        else:
            return acr_supervisor__sup_replace_child(tail(children), dead_pid, new_pid, cons(e, acc))

# Unlink and forcefully terminate all remaining supervised children.
# local
# !caps: (!actors)
def acr_supervisor__sup_kill_all(children):
    if (children is None):
        return True
    else:
        cpid = nth(0, head(children))
        acr_supervisor__unlink(cpid)
        acr_supervisor__exit_actor(cpid, sym("kill"))
        return acr_supervisor__sup_kill_all(tail(children))

# Convert a list of running child entries (list pid id fn args) back into child specs (list id fn args).
# local
def acr_supervisor__sup_entries_to_specs(children, acc):
    if (children is None):
        return reverse(acc)
    else:
        e = head(children)
        return acr_supervisor__sup_entries_to_specs(tail(children), cons([nth(1, e), nth(2, e), nth(3, e)], acc))

# Split children around target-pid into (list prefix entry suffix) preserving spec order, or nil if absent.
# local
def acr_supervisor__sup_split_at(children, target_pid, prefix_rev):
    if (children is None):
        return None
    elif al_equal(nth(0, head(children)), target_pid):
        return [reverse(prefix_rev), head(children), tail(children)]
    else:
        return acr_supervisor__sup_split_at(tail(children), target_pid, cons(head(children), prefix_rev))

# Prune restart timestamps strictly older than cutoff (now - window_ns).
# local
def acr_supervisor__sup_prune_ts(ts_list, cutoff, acc):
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
def acr_supervisor__sup_check_strategy(strategy):
    if (al_eq(strategy, sym("one-for-one")) or
        al_eq(strategy, sym("one-for-all")) or
        al_eq(strategy, sym("rest-for-one"))):
        return strategy
    else:
        raise RuntimeError(("supervisor: unsupported strategy: " + str(strategy)))

# Main supervisor event loop supporting one-for-one, one-for-all, rest-for-one, and sliding restart intensity.
# local
# !caps: (!io !actors !dyn)
def acr_supervisor__sup_loop(parent: Pid, strategy, children, restart_ts, max_restarts: int, max_seconds: int):
    msg = recv()
    if al_eq(msg, sym("stop")):
        acr_supervisor__sup_kill_all(reverse(children))
        send(parent, [sym("sup-stopped"), self()])
        return sym("stopped")
    elif (pairp(msg) and al_eq(head(msg), sym("which-children")) and pairp(tail(msg))):
        send(nth(1, msg), [sym("children"), acr_supervisor__sup_child_summary(children, None)])
        return acr_supervisor__sup_loop(parent, strategy, children, restart_ts, max_restarts, max_seconds)
    elif (pairp(msg) and al_eq(head(msg), sym("exit")) and pairp(tail(msg)) and pairp(tail(tail(msg)))):
        dead_pid = nth(1, msg)
        reason = nth(2, msg)
        entry = acr_supervisor__sup_find_child(children, dead_pid)
        if (entry is None):
            return acr_supervisor__sup_loop(parent, strategy, children, restart_ts, max_restarts, max_seconds)
        elif al_eq(reason, sym("normal")):
            send(parent, [sym("child-done"), nth(1, entry), dead_pid])
            return acr_supervisor__sup_loop(parent, strategy, acr_supervisor__sup_remove_child(children, dead_pid, None), restart_ts, max_restarts, max_seconds)
        else:
            now = sys_time_ns()
            win_sec = (1 if (max_seconds < 1) else (1000000000 if (max_seconds > 1000000000) else max_seconds))
            window_ns = (win_sec * 1000000000)
            cutoff = (now - window_ns)
            recent = cons(now, acr_supervisor__sup_prune_ts(restart_ts, cutoff, None))
            recent_count = al_len(recent)
            cid = nth(1, entry)
            if (recent_count > max_restarts):
                acr_supervisor__sup_kill_all(reverse(acr_supervisor__sup_remove_child(children, dead_pid, None)))
                send(parent, [sym("sup-max-restarts"), cid, dead_pid, al_wrap((recent_count - 1))])
                return sym("max-restarts")
            elif al_eq(strategy, sym("one-for-all")):
                others = acr_supervisor__sup_remove_child(children, dead_pid, None)
                _kill = acr_supervisor__sup_kill_all(reverse(others))
                all_specs = acr_supervisor__sup_entries_to_specs(children, None)
                next_children = acr_supervisor__sup_spawn_all(all_specs, None)
                send(
                    parent,
                    [
                        sym("children-restarted"),
                        strategy,
                        cid,
                        dead_pid,
                        acr_supervisor__sup_child_summary(next_children, None),
                        recent_count
                    ]
                )
                return acr_supervisor__sup_loop(parent, strategy, next_children, recent, max_restarts, max_seconds)
            elif al_eq(strategy, sym("rest-for-one")):
                sp = acr_supervisor__sup_split_at(children, dead_pid, None)
                prefix = nth(0, sp)
                crashed = nth(1, sp)
                suffix = nth(2, sp)
                _kill = acr_supervisor__sup_kill_all(reverse(suffix))
                rest_specs = acr_supervisor__sup_entries_to_specs(cons(crashed, suffix), None)
                restarted = acr_supervisor__sup_spawn_all(rest_specs, None)
                next_children = append(prefix, restarted)
                send(
                    parent,
                    [
                        sym("children-restarted"),
                        strategy,
                        cid,
                        dead_pid,
                        acr_supervisor__sup_child_summary(next_children, None),
                        recent_count
                    ]
                )
                return acr_supervisor__sup_loop(parent, strategy, next_children, recent, max_restarts, max_seconds)
            else:
                cfn = nth(2, entry)
                cargs = nth(3, entry)
                new_pid = acr_supervisor__sup_spawn_child(cfn, cargs)
                next_children = acr_supervisor__sup_replace_child(children, dead_pid, new_pid, None)
                send(parent, [sym("child-restarted"), cid, dead_pid, new_pid, recent_count])
                return acr_supervisor__sup_loop(parent, strategy, next_children, recent, max_restarts, max_seconds)
    else:
        return acr_supervisor__sup_loop(parent, strategy, children, restart_ts, max_restarts, max_seconds)

# Supervisor actor entry: enables trap-exit, spawns/links children, notifies parent, and loops.
# local
# !caps: (!io !actors !dyn)
def acr_supervisor__sup_entry(parent: Pid, strategy, child_specs, max_restarts: int, max_seconds: int):
    acr_supervisor__trap_exit(True)
    children = acr_supervisor__sup_spawn_all(child_specs, None)
    send(parent, [sym("sup-ready"), self(), acr_supervisor__sup_child_summary(children, None)])
    return acr_supervisor__sup_loop(parent, strategy, children, None, max_restarts, max_seconds)

# Start a supervisor actor with strategy ('one-for-one, 'one-for-all, or 'rest-for-one),
# child-specs (list of (list id fn args)), and sliding intensity window (max-restarts in max-seconds).
# !caps: (!io !actors !dyn)
def acr_supervisor__start_supervisor_opts(strategy, child_specs, max_restarts: int, max_seconds: int):
    strat = acr_supervisor__sup_check_strategy(strategy)
    parent = self()
    return spawn(
        (lambda : acr_supervisor__sup_entry(parent, strat, child_specs, max_restarts, max_seconds)),
        None
    )

# Start a supervisor actor with a default 60-second sliding restart-intensity window.
# Accepts (strategy specs max-restarts) or legacy (parent-pid specs max-restarts) as one-for-one.
# !caps: (!io !actors !dyn)
def acr_supervisor__start_supervisor(strategy_or_parent, child_specs, max_restarts: int):
    if al_truthy(pidp(strategy_or_parent)):
        return spawn(
            (lambda : acr_supervisor__sup_entry(strategy_or_parent, sym("one-for-one"), child_specs, max_restarts, 60)),
            None
        )
    else:
        return acr_supervisor__start_supervisor_opts(strategy_or_parent, child_specs, max_restarts, 60)

