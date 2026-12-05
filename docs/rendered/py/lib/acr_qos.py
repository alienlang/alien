# [Alien pure view (python) | 178 fns, 22 structs | 96 effectful]
# effects: sys-exec=1, spawn=8
from __future__ import annotations
from dataclasses import dataclass
from typing import Generic, TypeVar
A = TypeVar("A")
M = TypeVar("M")
R = TypeVar("R")
V = TypeVar("V")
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
def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand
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
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_qos

# export: qosconfig, qos-build-flag-p, qos-config, qos-config-from-environ, qos-config-from-file, qos-enabled-p, qos-parse-cpu-list, qos-format-cpu-list, qos-affinity-syscall-nr, qos-get-affinity, qos-thread-affinity, qos-cpu-count, qos-threads, qos-thread-cpu, qos-set-thread-affinity, qos-pin-worker, qos-pin-workers, qos-pin-tool, qostask, qosreply, qosworkercmd, qoscmd, qosstats, qossubmit, qosdone, qosfailed, qossubmitted, qosprioack, qoscancelack, qosstatsack, qoslaneack, qosstopack, qos-sched-start, qos-sched-start-opts, qos-sched-start-capped, qos-submit, qos-await, qos-call, qos-spawn-lane, qos-set-priority, qos-stats, qos-sched-stop, qos-lane-norm, qosmeter, qosguardmsg, qosnotice, qosdown, qoshandle, qoshandoff, qoshandoffmsg, qos-spawn-quota, qos-charge, qos-release, qos-check-quota, qos-quota-stats, qoshandle-id, qoshandle-worker, qoshandle-guard, qosconfig-enabled, qosconfig-source, qosconfig-pin-workers, qosconfig-heap-quota-kb, qosconfig-mbox-watermark, qoschancmd, qoschanreply, qoschanstats, qossendresult, qosrecvresult, qosaccepted, qosfull, qostimedout, qosdeadconsumer, qosclosed, qosgot, qosempty, qosrecvtimedout, qosrecvclosed, qosrecvdenied, qos-chan-new, qos-chan-bind, qos-try-send, qos-send-backpressure, qos-recv, qos-chan-stats, qos-chan-close

import acr_supervisor as sup

import result as res

# Compile-time `--acr-rt-qos` stamp: the driver's rt-qos entries rewrite this exact form to t.
# local
def acr_qos__qos_build_flag_p() -> bool:
    return None

# Effective rt-qos configuration: whether QoS enforcement defaults are on, why, and the knob values.
@dataclass(frozen=True)
class AcrQos__QosConfig:
    enabled: bool
    source: str
    pin_workers: bool
    heap_quota_kb: int
    mbox_watermark: int

# Parse a non-negative decimal integer at [i, n) of s, returning -1 on an empty, non-digit, or
# oversized (> 12 digits) field; the bound is checked before multiplying, so it never wraps.
# local
def acr_qos__qos_parse_uint_loop(s: str, i: int, n: int, acc: int) -> int:
    if (i >= n):
        return acc
    elif ((al_at(s, i) >= 48) and (al_at(s, i) <= 57) and (acc < 100000000000)):
        return acr_qos__qos_parse_uint_loop(s, al_wrap((i + 1)), n, al_wrap((al_wrap(((0 if (acc < 0) else acc) * 10)) + al_wrap((al_at(s, i) - 48)))))
    else:
        return -1

# Parse a whole string as a non-negative decimal integer, or -1 when it is malformed or empty.
# local
def acr_qos__qos_parse_uint(s: str | None) -> int:
    if ((s is None) or al_num_eq(al_len(s), 0)):
        return -1
    else:
        return acr_qos__qos_parse_uint_loop(s, 0, al_len(s), -1)

# Index of the first NUL byte at or after i in s, or n when none remains.
# local
def acr_qos__qos_nul_at(s: str, i: int, n: int) -> int:
    if (i >= n):
        return n
    elif al_num_eq(al_at(s, i), 0):
        return i
    else:
        return acr_qos__qos_nul_at(s, al_wrap((i + 1)), n)

# Scan NUL-separated KEY=VALUE records from i for the exact prefix pfx.
# local
def acr_qos__qos_environ_scan(env: str, pfx: str, i: int, n: int) -> str | None:
    if (i >= n):
        return None
    else:
        e = acr_qos__qos_nul_at(env, i, n)
        if al_truthy(string_eq_at(env, i, pfx)):
            return al_sub(env, al_wrap((i + al_len(pfx))), e)
        else:
            return acr_qos__qos_environ_scan(env, pfx, al_wrap((e + 1)), n)

# Look up one variable in a raw /proc/self/environ image (exact name match), or nil.
# local
def acr_qos__qos_environ_get(env: str, name: str) -> str | None:
    return acr_qos__qos_environ_scan(env, (name + "="), 0, al_len(env))

# Build the effective configuration from a raw environ image and the compile-time stamp; the
# knobs are ignored unless rt-qos is enabled, so stray variables never change a non-QoS build.
def acr_qos__qos_config_from_environ(env: str, build_flag: bool) -> AcrQos__QosConfig:
    on_env = al_equal(acr_qos__qos_environ_get(env, "ALIEN_ACR_RT_QOS"), "1")
    enabled = (build_flag if al_truthy(build_flag) else on_env)
    src = (sym(":flag") if al_truthy(build_flag) else (sym(":env") if al_truthy(on_env) else sym(":off")))
    pin = (
        al_equal(acr_qos__qos_environ_get(env, "ALIEN_ACR_PIN_WORKERS"), "1")
        if al_truthy(enabled)
        else None
    )
    qkb = acr_qos__qos_parse_uint(acr_qos__qos_environ_get(env, "ALIEN_ACR_HEAP_QUOTA_KB"))
    wm = acr_qos__qos_parse_uint(acr_qos__qos_environ_get(env, "ALIEN_ACR_MBOX_WATERMARK"))
    return acr_qos__make_qosconfig(
        enabled,
        src,
        pin,
        (qkb if (al_truthy(enabled) and (qkb > 0)) else 0),
        (wm if (al_truthy(enabled) and (wm > 0)) else 0)
    )

# Configuration from a raw environ image file (as /proc/self/environ); a missing, unreadable or
# non-regular path is trapped and reads as an empty environment instead of raising.
# !caps: (!fs-ro !try)
def acr_qos__qos_config_from_file(path: str, build_flag: bool) -> AcrQos__QosConfig:
    env = acr_qos__qos_read_proc(path)
    return acr_qos__qos_config_from_environ(("" if (env is None) else env), build_flag)

# Effective rt-qos configuration of the running process.
# !caps: (!fs-ro !try)
def acr_qos__qos_config() -> AcrQos__QosConfig:
    return acr_qos__qos_config_from_file("/proc/self/environ", acr_qos__qos_build_flag_p())

# True when rt-qos was requested by `--acr-rt-qos` or ALIEN_ACR_RT_QOS=1.
# !caps: (!fs-ro !try)
def acr_qos__qos_enabled_p() -> bool:
    return acr_qos__qosconfig_enabled(acr_qos__qos_config())

# Largest CPU id and largest CPU count a cpulist may name (Linux NR_CPUS tops out far below).
# local
def acr_qos__qos_cpu_id_max() -> int:
    return 65535

# Push lo..hi (inclusive, ascending) onto a reversed accumulator.
# local
def acr_qos__qos_add_range(lo: int, hi: int, acc: list[int]) -> list[int]:
    if (lo > hi):
        return acc
    else:
        return acr_qos__qos_add_range(al_wrap((lo + 1)), hi, cons(lo, acc))

# Parse one decimal CPU id at [i, n) as (pair value end); value -1 when there is no digit or the id
# exceeds qos-cpu-id-max (checked before each multiply, so accumulation never wraps).
# local
def acr_qos__qos_cpu_num(s: str, i: int, n: int, acc: int, any: bool) -> tuple[int, int]:
    if ((i < n) and (al_at(s, i) >= 48) and (al_at(s, i) <= 57)):
        v = al_wrap((al_wrap((acc * 10)) + al_wrap((al_at(s, i) - 48))))
        if (v > acr_qos__qos_cpu_id_max()):
            return cons(-1, i)
        else:
            return acr_qos__qos_cpu_num(s, al_wrap((i + 1)), n, v, True)
    else:
        return cons((acc if al_truthy(any) else -1), i)

# Parse comma-separated `a` / `a-b` tokens strictly from i; nil on any malformed token (signs,
# stray bytes, empty fields, reversed ranges) or once more than qos-cpu-id-max + 1 ids accumulate.
# local
def acr_qos__qos_cpu_tokens(s: str, i: int, n: int, acc: list[int], cnt: int) -> list[int] | None:
    a = acr_qos__qos_cpu_num(s, i, n, 0, None)
    lo = head(a)
    j = tail(a)
    if (lo < 0):
        return None
    else:
        rng = (al_bool((j < n)) and al_bool(al_num_eq(al_at(s, j), 45)))
        b = (acr_qos__qos_cpu_num(s, al_wrap((j + 1)), n, 0, None) if al_truthy(rng) else cons(lo, j))
        hi = head(b)
        k = tail(b)
        cnt1 = al_wrap((cnt + al_wrap((al_wrap((hi - lo)) + 1))))
        if ((hi < 0) or (lo > hi) or (cnt1 > al_wrap((acr_qos__qos_cpu_id_max() + 1)))):
            return None
        elif al_num_eq(k, n):
            return acr_qos__qos_add_range(lo, hi, acc)
        elif (al_num_eq(al_at(s, k), 44) and (al_wrap((k + 1)) < n)):
            return acr_qos__qos_cpu_tokens(s, al_wrap((k + 1)), n, acr_qos__qos_add_range(lo, hi, acc), cnt1)
        else:
            return None

# End of s with trailing newline, carriage return, space, and tab bytes trimmed.
# local
def acr_qos__qos_trim_end(s: str, n: int) -> int:
    if ((n > 0) and
        (al_num_eq(al_at(s, al_wrap((n - 1))), 10) or
            al_num_eq(al_at(s, al_wrap((n - 1))), 13) or
            al_num_eq(al_at(s, al_wrap((n - 1))), 32) or
            al_num_eq(al_at(s, al_wrap((n - 1))), 9))):
        return acr_qos__qos_trim_end(s, al_wrap((n - 1)))
    else:
        return n

# Merge two ascending id lists.
# local
def acr_qos__qos_merge(a: list[int], b: list[int], acc: list[int]) -> list[int]:
    if (a is None):
        return append(reverse(acc), b)
    elif (b is None):
        return append(reverse(acc), a)
    elif (head(a) <= head(b)):
        return acr_qos__qos_merge(tail(a), b, cons(head(a), acc))
    else:
        return acr_qos__qos_merge(a, tail(b), cons(head(b), acc))

# Deal a list alternately into two halves.
# local
def acr_qos__qos_split(xs: list[int], a: list[int], b: list[int]) -> tuple[list[int], list[int]]:
    if (xs is None):
        return cons(a, b)
    else:
        return acr_qos__qos_split(tail(xs), cons(head(xs), b), a)

# O(n log n) merge sort of an id list (recursion depth is log2 n).
# local
def acr_qos__qos_msort(xs: list[int]) -> list[int]:
    if ((xs is None) or (tail(xs) is None)):
        return xs
    else:
        p = acr_qos__qos_split(xs, None, None)
        return acr_qos__qos_merge(acr_qos__qos_msort(head(p)), acr_qos__qos_msort(tail(p)), None)

# Drop adjacent duplicates of an ascending list.
# local
def acr_qos__qos_dedup(xs: list[int], acc: list[int]) -> list[int]:
    if (xs is None):
        return reverse(acc)
    elif ((not (acc is None)) and al_num_eq(head(xs), head(acc))):
        return acr_qos__qos_dedup(tail(xs), acc)
    else:
        return acr_qos__qos_dedup(tail(xs), cons(head(xs), acc))

# Canonical CPU set: ascending with duplicates removed, so procfs readback compares exactly.
# local
def acr_qos__qos_cpu_set(xs: list[int]) -> list[int]:
    return acr_qos__qos_dedup(acr_qos__qos_msort(xs), None)

# Parse a Linux cpulist (`0-3,8,10-11`, trailing newline allowed) into an ascending, duplicate-free
# CPU id list; a malformed list (`-1`, `2x3`, `1--4`, empty fields, reversed ranges) yields nil.
def acr_qos__qos_parse_cpu_list(s: str) -> list[int]:
    n = acr_qos__qos_trim_end(s, al_len(s))
    if al_num_eq(n, 0):
        return None
    else:
        r = acr_qos__qos_cpu_tokens(s, 0, n, None, 0)
        if (r is None):
            return None
        else:
            return acr_qos__qos_cpu_set(r)

# Render a CPU id list as a comma-separated cpulist accepted by taskset -c.
def acr_qos__qos_format_cpu_list(cpus: list[int]) -> str:
    return string_join(acr_qos__qos_cpu_strs(cpus, None), ",")

# Convert CPU ids to decimal strings, preserving order.
# local
def acr_qos__qos_cpu_strs(cpus: list[int], acc: list[str]) -> list[str]:
    if (cpus is None):
        return reverse(acc)
    else:
        return acr_qos__qos_cpu_strs(tail(cpus), cons(str(head(cpus)), acc))

# Verified Linux syscall numbers for affinity work: x86-64 203/204/309, AArch64 122/123/168
# (asm-generic); -1 for unknown names or targets. Mirrors xa-acr-rt-qos-syscall-nr in the driver.
def acr_qos__qos_affinity_syscall_nr(target: str, name: str) -> int:
    if al_eq(target, sym(":x86-64")):
        if al_eq(name, sym(":sched_setaffinity")):
            return 203
        elif al_eq(name, sym(":sched_getaffinity")):
            return 204
        elif al_eq(name, sym(":getcpu")):
            return 309
        else:
            return -1
    elif al_eq(target, sym(":aarch64")):
        if al_eq(name, sym(":sched_setaffinity")):
            return 122
        elif al_eq(name, sym(":sched_getaffinity")):
            return 123
        elif al_eq(name, sym(":getcpu")):
            return 168
        else:
            return -1
    else:
        return -1

# Verdict sent by a one-shot liveness proxy.
@dataclass(frozen=True)
class AcrQos__QosProbe:
    ref: int
    alive: bool

AcrQos__QosProbeMsg = AcrQos__QosProbe

# Busy-wait until CLOCK_MONOTONIC has moved past t0 (a few nanoseconds).
# local
# !caps: !io
def acr_qos__qos_tick_past(t0: int) -> bool:
    if (sys_time_ns() > t0):
        return True
    else:
        return acr_qos__qos_tick_past(t0)

# Per-actor strictly increasing correlation ref: the CLOCK_MONOTONIC tick, returned only after the
# clock has moved past it, so two calls in one actor never share a ref; requests pair it with the
# requester pid, which makes (pid, ref) unique across actors too.
# local
# !caps: !io
def acr_qos__qos_fresh_ref() -> int:
    t0 = sys_time_ns()
    acr_qos__qos_tick_past(t0)
    return t0

# Liveness proxy body: trap exits and link p (a reaped p reports `exit ... noproc` at once), then
# unlink and report, so the caller's own links, monitors, and trap flag stay untouched.
# local
# !caps: !actors
def acr_qos__qos_probe_body[M](p: Pid[M], to: Pid[AcrQos__QosProbeMsg], ref: int) -> bool:
    sup.trap_exit(True)
    sup.link(p)
    __xar_msg = recv_timeout(0)  # recv-match
    if __xar_msg is None:
        sup.unlink(p)
        send(to, AcrQos__QosProbe(ref, True))
        return True
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case [_xa_m0, q, _] if (_xa_m0 == sym("exit") and al_equal(q, p)):
                send(to, AcrQos__QosProbe(ref, None))
                return True

# True unless p is a reaped local actor; spawns one short-lived proxy, used only on slow paths.
# local
# !caps: (!io !actors)
def acr_qos__qos_alive_p[M](p: Pid[M]) -> bool:
    ref = acr_qos__qos_fresh_ref()
    me: Pid[AcrQos__QosProbeMsg] = self()
    spawn((lambda : acr_qos__qos_probe_body(p, me, ref)), None)
    __xar_msg = recv_timeout(5000)  # recv-match
    if __xar_msg is None:
        return True
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrQos__QosProbe(r2, alive) if al_num_eq(r2, ref):
                return alive

# Exponential liveness-probe backoff in ms: 25, 50, ... capped at 2000.
# local
def acr_qos__qos_next_slice(s: int) -> int:
    if (s >= 1000):
        return 2000
    else:
        return al_wrap((s * 2))

# Whole milliseconds left before deadline (sys-time-ns), rounded UP so a positive sub-millisecond
# remainder still waits 1 ms instead of spinning on `:after 0`; 0 once the deadline has passed.
# local
# !caps: !io
def acr_qos__qos_ms_left(deadline: int) -> int:
    rem = al_wrap((deadline - sys_time_ns()))
    if (rem <= 0):
        return 0
    else:
        return al_wrap((1 + al_wrap((al_wrap((rem - 1)) // 1000000))))

# Quiet-slice wait before the next liveness probe: the slice, capped by the deadline (< 0: none).
# local
# !caps: !io
def acr_qos__qos_slice_wait(slice: int, deadline: int) -> int:
    if (deadline < 0):
        return slice
    else:
        left = acr_qos__qos_ms_left(deadline)
        if (left < slice):
            return left
        else:
            return slice

# Send from a server actor, trapping a raised send failure (a message nested past the wire encoder's
# depth limit, a full mailbox): t when the runtime took the message, nil when the send raised. A send to
# a dead pid is taken and silently dropped, so dead peers are detected through links or probes instead.
# local
# !caps: (!actors !try)
def acr_qos__qos_send[M](p: Pid[M], msg: M) -> bool:
    r = xa_try((lambda : send(p, msg)))
    return (vecp(r) and al_eq(al_at(r, 0), sym("ok")))

# Skip spaces and tabs from i.
# local
def acr_qos__qos_skip_ws(s: str, i: int, n: int) -> int:
    if ((i < n) and (al_num_eq(al_at(s, i), 32) or al_num_eq(al_at(s, i), 9))):
        return acr_qos__qos_skip_ws(s, al_wrap((i + 1)), n)
    else:
        return i

# Value of a `Key:\tvalue` line in a /proc status image, or nil when the key is absent.
# local
def acr_qos__qos_status_field(text: str, key: str) -> str | None:
    pfx = (key + ":")
    p0 = (0 if al_truthy(string_eq_at(text, 0, pfx)) else string_find(text, ("\n" + pfx), 0))
    start = (-1 if (p0 < 0) else (al_len(pfx) if al_num_eq(p0, 0) else al_wrap((p0 + al_wrap((1 + al_len(pfx)))))))
    if (start < 0):
        return None
    else:
        n = al_len(text)
        v0 = acr_qos__qos_skip_ws(text, start, n)
        nl = string_find(text, "\n", v0)
        return al_sub(text, v0, (n if (nl < 0) else nl))

# Read a procfs file, or nil when it is missing or vanishes between lookup and read (a thread that
# exited, a missing mount): the read is trapped, so no I/O error escapes the Result API.
# local
# !caps: (!fs-ro !try)
def acr_qos__qos_read_proc(path: str) -> str | None:
    r = xa_try((lambda : read_file(path)))
    if (vecp(r) and al_eq(al_at(r, 0), sym("ok")) and stringp(al_at(r, 1))):
        return al_at(r, 1)
    else:
        return None

# Parse Cpus_allowed_list from a status image into an Ok CPU list, or Err :affinity_unavailable.
# local
def acr_qos__qos_affinity_of(text: str | None) -> res.Result[list[int], str]:
    v = (None if (text is None) else acr_qos__qos_status_field(text, "Cpus_allowed_list"))
    if (v is None):
        return res.err(sym(":affinity_unavailable"))
    else:
        cpus = acr_qos__qos_parse_cpu_list(v)
        if (cpus is None):
            return res.err(sym(":affinity_unavailable"))
        else:
            return res.ok(cpus)

# CPUs this process may run on (sched_getaffinity view honoring cgroup cpusets).
# !caps: (!fs-ro !try)
def acr_qos__qos_get_affinity() -> res.Result[list[int], str]:
    return acr_qos__qos_affinity_of(acr_qos__qos_read_proc("/proc/self/status"))

# CPUs one OS thread of this process may run on, or Err :no_such_thread.
# !caps: (!fs-ro !try)
def acr_qos__qos_thread_affinity(tid: int) -> res.Result[list[int], str]:
    text = acr_qos__qos_read_proc(("/proc/self/task/" + str(tid) + "/status"))
    if (text is None):
        return res.err(sym(":no_such_thread"))
    else:
        return acr_qos__qos_affinity_of(text)

# Number of CPUs usable by this process (affinity mask, then sysfs online list, then 1).
# !caps: (!fs-ro !try)
def acr_qos__qos_cpu_count() -> int:
    __xar_m = acr_qos__qos_get_affinity()
    if False:
        return al_len(cpus)
    elif False:
        on = acr_qos__qos_read_proc("/sys/devices/system/cpu/online")
        n = (0 if (on is None) else al_len(acr_qos__qos_parse_cpu_list(on)))
        if (n > 0):
            return n
        else:
            return 1
    else:
        return None

# Parse decimal directory names into thread ids, ignoring anything else.
# local
def acr_qos__qos_tids_of(names: list[str], acc: list[int]) -> list[int]:
    if (names is None):
        return acc
    else:
        v = acr_qos__qos_parse_uint(head(names))
        return acr_qos__qos_tids_of(tail(names), (cons(v, acc) if (v > 0) else acc))

# Ascending OS thread ids of this process (main thread, ACR workers, dirty I/O, reactor).
# !caps: (!fs-ro !try)
def acr_qos__qos_threads() -> list[int]:
    r = xa_try((lambda : sys_readdir("/proc/self/task")))
    if (vecp(r) and al_eq(al_at(r, 0), sym("ok"))):
        return acr_qos__qos_cpu_set(acr_qos__qos_tids_of(al_at(r, 1), None))
    else:
        return None

# Index of the last ')' in s (end of the comm field of a stat line), or -1.
# local
def acr_qos__qos_last_paren(s: str, i: int) -> int:
    if (i < 0):
        return -1
    elif al_num_eq(al_at(s, i), 41):
        return i
    else:
        return acr_qos__qos_last_paren(s, al_wrap((i - 1)))

# Return the k-th space-separated field of s starting at i, or nil.
# local
def acr_qos__qos_nth_field(s: str, i: int, n: int, k: int) -> str | None:
    b = acr_qos__qos_skip_ws(s, i, n)
    e = string_find(s, " ", b)
    e1 = (n if (e < 0) else e)
    if (b >= n):
        return None
    elif al_num_eq(k, 0):
        return al_sub(s, b, e1)
    else:
        return acr_qos__qos_nth_field(s, e1, n, al_wrap((k - 1)))

# CPU a thread last ran on (`/proc/self/task/<tid>/stat` field 39, the getcpu view), or -1.
# !caps: (!fs-ro !try)
def acr_qos__qos_thread_cpu(tid: int) -> int:
    st = acr_qos__qos_read_proc(("/proc/self/task/" + str(tid) + "/stat"))
    if (st is None):
        return -1
    else:
        rp = acr_qos__qos_last_paren(st, al_wrap((al_len(st) - 1)))
        if (rp < 0):
            return -1
        else:
            f = acr_qos__qos_nth_field(st, al_wrap((rp + 1)), al_len(st), 36)
            return acr_qos__qos_parse_uint(f)

# True when path is a regular file with at least one execute bit (directories never qualify).
# local
# !caps: (!fs-ro !try)
def acr_qos__qos_exec_file_p(path: str) -> bool:
    r = xa_try((lambda : sys_stat(path)))
    if (vecp(r) and al_eq(al_at(r, 0), sym("ok")) and pairp(al_at(r, 1))):
        mode = nth(2, al_at(r, 1))
        return (
            numberp(mode) and
            (al_bool(al_num_eq((mode & 61440), 32768)) and al_bool((not al_num_eq((mode & 73), 0))))
        )
    else:
        return None

# First executable regular taskset among the trusted system bin directories, or nil.
# !caps: (!fs-ro !try)
def acr_qos__qos_pin_tool() -> str | None:
    if al_truthy(acr_qos__qos_exec_file_p("/usr/bin/taskset")):
        return "/usr/bin/taskset"
    elif al_truthy(acr_qos__qos_exec_file_p("/bin/taskset")):
        return "/bin/taskset"
    elif al_truthy(acr_qos__qos_exec_file_p("/usr/local/bin/taskset")):
        return "/usr/local/bin/taskset"
    else:
        return None

# True when every element of xs is a member of allowed.
# local
def acr_qos__qos_all_member(xs: list[int], allowed: list[int]) -> bool:
    if (xs is None):
        return True
    elif (member(head(xs), allowed) is None):
        return None
    else:
        return acr_qos__qos_all_member(tail(xs), allowed)

# Restrict one OS thread to cpus (sched_setaffinity via taskset), verifying the canonical (sorted,
# deduplicated) set through procfs. Errors: :empty_cpu_set, :affinity_unavailable,
# :cpu_not_allowed (outside the container cpuset), :no_such_thread, :pin_tool_missing,
# :pin_denied, :pin_unverified.
# !caps: (!fs-ro !exec !try)
def acr_qos__qos_set_thread_affinity(tid: int, cpus0: list[int]) -> res.Result[list[int], str]:
    cpus = acr_qos__qos_cpu_set(cpus0)
    if (cpus is None):
        return res.err(sym(":empty_cpu_set"))
    else:
        __xar_m = acr_qos__qos_get_affinity()
        if False:
            return res.err(e)
        elif False:
            if (not al_truthy(acr_qos__qos_all_member(cpus, allowed))):
                return res.err(sym(":cpu_not_allowed"))
            elif al_truthy(res.err_p(acr_qos__qos_thread_affinity(tid))):
                return res.err(sym(":no_such_thread"))
            else:
                tool = acr_qos__qos_pin_tool()
                if (tool is None):
                    return res.err(sym(":pin_tool_missing"))
                else:
                    ex = sys_exec([tool, "-p", "-c", acr_qos__qos_format_cpu_list(cpus), str(tid)], "")
                    if (not al_num_eq(nth(0, ex), 0)):
                        if al_truthy(res.err_p(acr_qos__qos_thread_affinity(tid))):
                            return res.err(sym(":no_such_thread"))
                        else:
                            return res.err(sym(":pin_denied"))
                    else:
                        __xar_m_2 = acr_qos__qos_thread_affinity(tid)
                        if False:
                            if al_equal(now, cpus):
                                return res.ok(now)
                            else:
                                return res.err(sym(":pin_unverified"))
                        elif False:
                            return res.err(e)
                        else:
                            return None
        else:
            return None

# Pin one OS thread (an ACR worker) to a single CPU.
# !caps: (!fs-ro !exec !try)
def acr_qos__qos_pin_worker(tid: int, cpu: int) -> res.Result[int, str]:
    __xar_m = acr_qos__qos_set_thread_affinity(tid, [cpu])
    if False:
        return res.ok(cpu)
    elif False:
        return res.err(e)
    else:
        return None

# Best-effort restore of saved (tid . original-cpus) affinities after a partial pin failure.
# local
# !caps: (!fs-ro !exec !try)
def acr_qos__qos_pin_rollback(saved: list[tuple[int, list[int]]]) -> bool:
    if (saved is None):
        return True
    else:
        acr_qos__qos_set_thread_affinity(head(head(saved)), tail(head(saved)))
        return acr_qos__qos_pin_rollback(tail(saved))

# Pin each thread in tids round-robin over allowed CPUs. A thread that exits meanwhile is skipped;
# any other error restores every thread already pinned to its original mask and is returned.
# local
# !caps: (!fs-ro !exec !try)
def acr_qos__qos_pin_loop(tids: list[int], cpus: list[int], all: list[int], acc: list[tuple[int, int]], saved: list[tuple[int, list[int]]]) -> res.Result[list[tuple[int, int]], str]:
    if (tids is None):
        return res.ok(reverse(acc))
    else:
        tid = head(tids)
        cpu = (head(all) if (cpus is None) else head(cpus))
        rest = (tail(all) if (cpus is None) else tail(cpus))
        __xar_m = acr_qos__qos_thread_affinity(tid)
        if False:
            return acr_qos__qos_pin_loop(tail(tids), cpus, all, acc, saved)
        elif False:
            __xar_m_2 = acr_qos__qos_pin_worker(tid, cpu)
            if False:
                return acr_qos__qos_pin_loop(tail(tids), rest, all, cons(cons(tid, cpu), acc), cons(cons(tid, orig), saved))
            elif False:
                if al_eq(e, sym(":no_such_thread")):
                    return acr_qos__qos_pin_loop(tail(tids), cpus, all, acc, saved)
                else:
                    acr_qos__qos_pin_rollback(cons(cons(tid, orig), saved))
                    return res.err(e)
            else:
                return None
        else:
            return None

# Remove one id from an ascending id list.
# local
def acr_qos__qos_drop_id(xs: list[int], id: int, acc: list[int]) -> list[int]:
    if (xs is None):
        return reverse(acc)
    elif al_num_eq(head(xs), id):
        return acr_qos__qos_drop_id(tail(xs), id, acc)
    else:
        return acr_qos__qos_drop_id(tail(xs), id, cons(head(xs), acc))

# Pin every non-main OS thread (ACR scheduler workers plus I/O helpers) to its own allowed CPU,
# returning (tid . cpu) pairs; a failure leaves no thread partially pinned (see qos-pin-loop).
# !caps: (!fs-ro !exec !try)
def acr_qos__qos_pin_workers() -> res.Result[list[tuple[int, int]], str]:
    __xar_m = acr_qos__qos_get_affinity()
    if False:
        return res.err(e)
    elif False:
        self_link = sys_readlink("/proc/self")
        main_tid = (-1 if (self_link is None) else acr_qos__qos_parse_uint(self_link))
        all = acr_qos__qos_threads()
        tids = (acr_qos__qos_drop_id(all, main_tid, None) if (main_tid > 0) else (None if (all is None) else tail(all)))
        if (all is None):
            return res.err(sym(":no_such_thread"))
        else:
            return acr_qos__qos_pin_loop(tids, allowed, allowed, None, None)
    else:
        return None

# Map any lane symbol onto :high, :normal, or :low (unknown lanes run as :normal).
def acr_qos__qos_lane_norm(lane: str) -> str:
    if al_eq(lane, sym(":high")):
        return sym(":high")
    elif al_eq(lane, sym(":low")):
        return sym(":low")
    else:
        return sym(":normal")

# Telemetry snapshot: counters keyed "submitted.<lane>", "done.<lane>", "queued.<lane>",
# "dispatched.<lane>", "maxwait_us.<lane>", "failed", "aged", "burst", "reprioritized",
# "reprio_rejected", "canceled", "abandoned", "workers", "idle", "pinned", "rejected", "cap".
type AcrQos__QosStats = dict[str, int]

# One submitted unit of work: a scheduler-assigned id (strictly increasing per scheduler) and the
# submitter's sys-time-ns stamp.
@dataclass(frozen=True)
class AcrQos__QosTask(Generic[A, R]):
    id: int
    lane: str
    arg: A
    reply_to: Pid[AcrQos__QosReply[R]]
    submit_ns: int

# Replies sent by the dispatcher. Every admitted task gets exactly one terminal QosDone or
# QosFailed, unless its caller canceled it first (qos-call timeout). Task ids are only unique per
# scheduler, so terminal replies carry the dispatcher's pid (sched) to keep schedulers apart.
@dataclass(frozen=True)
class AcrQos__QosDone(Generic[R]):
    sched: Pid[str]
    id: int
    lane: str
    val: R
    wait_ns: int
    run_ns: int

@dataclass(frozen=True)
class AcrQos__QosFailed(Generic[R]):
    sched: Pid[str]
    id: int
    lane: str

@dataclass(frozen=True)
class AcrQos__QosSubmitted(Generic[R]):
    ref: int
    id: int
    ok: bool

@dataclass(frozen=True)
class AcrQos__QosPrioAck(Generic[R]):
    ref: int
    found: bool

@dataclass(frozen=True)
class AcrQos__QosCancelAck(Generic[R]):
    ref: int
    state: str

@dataclass(frozen=True)
class AcrQos__QosStatsAck(Generic[R]):
    ref: int
    stats: AcrQos__QosStats

@dataclass(frozen=True)
class AcrQos__QosLaneAck(Generic[R]):
    ref: int
    count: int

@dataclass(frozen=True)
class AcrQos__QosStopAck(Generic[R]):
    ref: int
    clean: bool

AcrQos__QosReply = AcrQos__QosDone[R] | AcrQos__QosFailed[R] | AcrQos__QosSubmitted[R] | AcrQos__QosPrioAck[R] | AcrQos__QosCancelAck[R] | AcrQos__QosStatsAck[R] | AcrQos__QosLaneAck[R] | AcrQos__QosStopAck[R]

# Commands accepted by a lane worker actor.
@dataclass(frozen=True)
class AcrQos__QosRun(Generic[A, R]):
    task: AcrQos__QosTask[A, R]

AcrQos__QosWorkerCmd = AcrQos__QosRun[A, R]

# Commands accepted by the QoS dispatcher actor (workers report results through it, so the
# dispatcher alone decides each task's terminal outcome).
@dataclass(frozen=True)
class AcrQos__QosSubmit(Generic[A, R]):
    ref: int
    lane: str
    arg: A
    reply_to: Pid[AcrQos__QosReply[R]]
    submit_ns: int

@dataclass(frozen=True)
class AcrQos__QosResult(Generic[A, R]):
    worker: Pid[AcrQos__QosWorkerCmd[A, R]]
    id: int
    val: R
    wait_ns: int
    run_ns: int

@dataclass(frozen=True)
class AcrQos__QosSetPrio(Generic[A, R]):
    ref: int
    id: int
    lane: str
    reply_to: Pid[AcrQos__QosReply[R]]

@dataclass(frozen=True)
class AcrQos__QosCancel(Generic[A, R]):
    ref: int
    id: int
    reply_to: Pid[AcrQos__QosReply[R]]

@dataclass(frozen=True)
class AcrQos__QosAddLane(Generic[A, R]):
    ref: int
    lane: str
    count: int
    reply_to: Pid[AcrQos__QosReply[R]]

@dataclass(frozen=True)
class AcrQos__QosStatsReq(Generic[A, R]):
    ref: int
    reply_to: Pid[AcrQos__QosReply[R]]

@dataclass(frozen=True)
class AcrQos__QosSchedStop(Generic[A, R]):
    ref: int
    reply_to: Pid[AcrQos__QosReply[R]]

AcrQos__QosCmd = AcrQos__QosSubmit[A, R] | AcrQos__QosResult[A, R] | AcrQos__QosSetPrio[A, R] | AcrQos__QosCancel[A, R] | AcrQos__QosAddLane[A, R] | AcrQos__QosStatsReq[A, R] | AcrQos__QosSchedStop[A, R]

# Persistent two-list FIFO of queued tasks with its length.
@dataclass(frozen=True)
class AcrQos__QosQueue(Generic[A, R]):
    front: list[AcrQos__QosTask[A, R]]
    back: list[AcrQos__QosTask[A, R]]
    n: int

# Dispatcher state: per-lane queues, idle workers by class (:any or a dedicated lane), busy
# assignments, worker classes, counters, the consecutive higher-lane streak, policy knobs, the
# per-lane queue cap, the last assigned task id, and in-flight ids whose callers gave up.
@dataclass(frozen=True)
class AcrQos__QosSt(Generic[A, R]):
    hi: AcrQos__QosQueue[A, R]
    nm: AcrQos__QosQueue[A, R]
    lo: AcrQos__QosQueue[A, R]
    idle: dict[str, list[Pid[AcrQos__QosWorkerCmd[A, R]]]]
    busy: dict[Pid[AcrQos__QosWorkerCmd[A, R]], AcrQos__QosTask[A, R]]
    classes: dict[Pid[AcrQos__QosWorkerCmd[A, R]], str]
    ctr: dict[str, int]
    streak: int
    aging_ns: int
    burst: int
    cap: int
    seq: int
    abandoned: dict[int, bool]

# Empty task queue.
# local
def acr_qos__qos_q_empty[A, R]() -> AcrQos__QosQueue[A, R]:
    return acr_qos__make_qosqueue(None, None, 0)

# Append a task at the back of a queue.
# local
def acr_qos__qos_q_push[A, R](q: AcrQos__QosQueue[A, R], t0: AcrQos__QosTask[A, R]) -> AcrQos__QosQueue[A, R]:
    return acr_qos__make_qosqueue(
        acr_qos__qosqueue_front(q),
        cons(t0, acr_qos__qosqueue_back(q)),
        al_wrap((acr_qos__qosqueue_n(q) + 1))
    )

# Normalize a queue so a non-empty queue always has a non-empty front.
# local
def acr_qos__qos_q_norm[A, R](q: AcrQos__QosQueue[A, R]) -> AcrQos__QosQueue[A, R]:
    if ((acr_qos__qosqueue_front(q) is None) and (not (acr_qos__qosqueue_back(q) is None))):
        return acr_qos__make_qosqueue(reverse(acr_qos__qosqueue_back(q)), None, acr_qos__qosqueue_n(q))
    else:
        return q

# Oldest queued task of a normalized queue, or nil (never reverses: callers persist qos-q-norm).
# local
def acr_qos__qos_q_head[A, R](q: AcrQos__QosQueue[A, R]) -> AcrQos__QosTask[A, R] | None:
    if (acr_qos__qosqueue_front(q) is None):
        return None
    else:
        return head(acr_qos__qosqueue_front(q))

# Normalized queue without its oldest task.
# local
def acr_qos__qos_q_pop[A, R](q: AcrQos__QosQueue[A, R]) -> AcrQos__QosQueue[A, R]:
    q1 = acr_qos__qos_q_norm(q)
    if (acr_qos__qosqueue_front(q1) is None):
        return q1
    else:
        return acr_qos__qos_q_norm(acr_qos__make_qosqueue(
            tail(acr_qos__qosqueue_front(q1)),
            acr_qos__qosqueue_back(q1),
            al_wrap((acr_qos__qosqueue_n(q1) - 1))
        ))

# Remove the first task with id from a list, returning (pair found-task remaining-list).
# Clamp millisecond durations so multiplying by 1_000_000 ns never wraps i64.
# local
def acr_qos__qos_bounded_ms(ms: int) -> int:
    if (ms <= 0):
        return 0
    elif (ms > 1000000000):
        return 1000000000
    else:
        return ms

# Remove the task with id owned by owner (when owner is non-nil) from xs.
# local
def acr_qos__qos_take_id_for[A, R](xs: list[AcrQos__QosTask[A, R]], id: int, owner: Pid[AcrQos__QosReply[R]] | None, pre: list[AcrQos__QosTask[A, R]]) -> tuple[AcrQos__QosTask[A, R] | None, list[AcrQos__QosTask[A, R]]]:
    if (xs is None):
        return cons(None, reverse(pre))
    elif (al_num_eq(acr_qos__qostask_id(head(xs)), id) and
        ((owner is None) or al_equal(acr_qos__qostask_reply_to(head(xs)), owner))):
        return cons(head(xs), append(reverse(pre), tail(xs)))
    else:
        return acr_qos__qos_take_id_for(tail(xs), id, owner, cons(head(xs), pre))

# Remove the task with id owned by owner (when non-nil) from a queue, returning (pair found-task new-queue).
# local
def acr_qos__qos_q_remove_for[A, R](q: AcrQos__QosQueue[A, R], id: int, owner: Pid[AcrQos__QosReply[R]] | None) -> tuple[AcrQos__QosTask[A, R] | None, AcrQos__QosQueue[A, R]]:
    all = append(acr_qos__qosqueue_front(q), reverse(acr_qos__qosqueue_back(q)))
    hit = acr_qos__qos_take_id_for(all, id, owner, None)
    if (head(hit) is None):
        return cons(None, q)
    else:
        return cons(head(hit), acr_qos__make_qosqueue(tail(hit), None, al_wrap((acr_qos__qosqueue_n(q) - 1))))

# Add delta to one named counter.
# local
def acr_qos__qos_bump(ctr: dict[str, int], k: str, delta: int) -> dict[str, int]:
    return map_put(ctr, k, al_wrap((al_map_get_or(ctr, k, 0) + delta)))

# Raise one named counter to at least v.
# local
def acr_qos__qos_raise(ctr: dict[str, int], k: str, v: int) -> dict[str, int]:
    if (v > al_map_get_or(ctr, k, 0)):
        return map_put(ctr, k, v)
    else:
        return ctr

# Short lane label used in counter keys.
# local
def acr_qos__qos_lane_key(lane: str) -> str:
    if al_eq(lane, sym(":high")):
        return "high"
    elif al_eq(lane, sym(":low")):
        return "low"
    else:
        return "normal"

# Queue of one lane.
# local
def acr_qos__qos_st_queue[A, R](st: AcrQos__QosSt[A, R], lane: str) -> AcrQos__QosQueue[A, R]:
    if al_eq(lane, sym(":high")):
        return acr_qos__qosst_hi(st)
    elif al_eq(lane, sym(":low")):
        return acr_qos__qosst_lo(st)
    else:
        return acr_qos__qosst_nm(st)

# Replace all three lane queues.
# local
def acr_qos__qos_st_set_queues[A, R](st: AcrQos__QosSt[A, R], hi: AcrQos__QosQueue[A, R], nm: AcrQos__QosQueue[A, R], lo: AcrQos__QosQueue[A, R]) -> AcrQos__QosSt[A, R]:
    return acr_qos__make_qosst(
        hi,
        nm,
        lo,
        acr_qos__qosst_idle(st),
        acr_qos__qosst_busy(st),
        acr_qos__qosst_classes(st),
        acr_qos__qosst_ctr(st),
        acr_qos__qosst_streak(st),
        acr_qos__qosst_aging_ns(st),
        acr_qos__qosst_burst(st),
        acr_qos__qosst_cap(st),
        acr_qos__qosst_seq(st),
        acr_qos__qosst_abandoned(st)
    )

# Replace the queue of one lane.
# local
def acr_qos__qos_st_set_queue[A, R](st: AcrQos__QosSt[A, R], lane: str, q: AcrQos__QosQueue[A, R]) -> AcrQos__QosSt[A, R]:
    return acr_qos__qos_st_set_queues(st, (q if al_eq(lane, sym(":high")) else acr_qos__qosst_hi(st)), (q if al_eq(lane, sym(":normal")) else acr_qos__qosst_nm(st)), (q if al_eq(lane, sym(":low")) else acr_qos__qosst_lo(st)))

# Persist normalized lane queues, so peeking a head never re-reverses a backlog (amortized O(1)).
# local
def acr_qos__qos_st_norm[A, R](st: AcrQos__QosSt[A, R]) -> AcrQos__QosSt[A, R]:
    return acr_qos__qos_st_set_queues(st, acr_qos__qos_q_norm(acr_qos__qosst_hi(st)), acr_qos__qos_q_norm(acr_qos__qosst_nm(st)), acr_qos__qos_q_norm(acr_qos__qosst_lo(st)))

# Replace the worker bookkeeping maps.
# local
def acr_qos__qos_st_set_workers[A, R](st: AcrQos__QosSt[A, R], idle: dict[str, list[Pid[AcrQos__QosWorkerCmd[A, R]]]], busy: dict[Pid[AcrQos__QosWorkerCmd[A, R]], AcrQos__QosTask[A, R]], classes: dict[Pid[AcrQos__QosWorkerCmd[A, R]], str]) -> AcrQos__QosSt[A, R]:
    return acr_qos__make_qosst(
        acr_qos__qosst_hi(st),
        acr_qos__qosst_nm(st),
        acr_qos__qosst_lo(st),
        idle,
        busy,
        classes,
        acr_qos__qosst_ctr(st),
        acr_qos__qosst_streak(st),
        acr_qos__qosst_aging_ns(st),
        acr_qos__qosst_burst(st),
        acr_qos__qosst_cap(st),
        acr_qos__qosst_seq(st),
        acr_qos__qosst_abandoned(st)
    )

# Replace the counters and streak.
# local
def acr_qos__qos_st_set_ctr[A, R](st: AcrQos__QosSt[A, R], ctr: dict[str, int], streak: int) -> AcrQos__QosSt[A, R]:
    return acr_qos__make_qosst(
        acr_qos__qosst_hi(st),
        acr_qos__qosst_nm(st),
        acr_qos__qosst_lo(st),
        acr_qos__qosst_idle(st),
        acr_qos__qosst_busy(st),
        acr_qos__qosst_classes(st),
        ctr,
        streak,
        acr_qos__qosst_aging_ns(st),
        acr_qos__qosst_burst(st),
        acr_qos__qosst_cap(st),
        acr_qos__qosst_seq(st),
        acr_qos__qosst_abandoned(st)
    )

# Replace the last assigned id and the abandoned set.
# local
def acr_qos__qos_st_set_ids[A, R](st: AcrQos__QosSt[A, R], seq: int, abandoned: dict[int, bool]) -> AcrQos__QosSt[A, R]:
    return acr_qos__make_qosst(
        acr_qos__qosst_hi(st),
        acr_qos__qosst_nm(st),
        acr_qos__qosst_lo(st),
        acr_qos__qosst_idle(st),
        acr_qos__qosst_busy(st),
        acr_qos__qosst_classes(st),
        acr_qos__qosst_ctr(st),
        acr_qos__qosst_streak(st),
        acr_qos__qosst_aging_ns(st),
        acr_qos__qosst_burst(st),
        acr_qos__qosst_cap(st),
        seq,
        abandoned
    )

# Bump one counter, keeping the streak.
# local
def acr_qos__qos_st_bump[A, R](st: AcrQos__QosSt[A, R], k: str) -> AcrQos__QosSt[A, R]:
    return acr_qos__qos_st_set_ctr(st, acr_qos__qos_bump(acr_qos__qosst_ctr(st), k, 1), acr_qos__qosst_streak(st))

# Idle worker list of one class.
# local
def acr_qos__qos_idle_of[A, R](st: AcrQos__QosSt[A, R], cls: str) -> list[Pid[AcrQos__QosWorkerCmd[A, R]]]:
    return al_map_get_or(acr_qos__qosst_idle(st), cls, None)

# Wait of a normalized queue head at now (clamped at 0, so a stamp ahead of the dispatcher's clock
# never reads as empty), or -1 strictly for an empty queue.
# local
def acr_qos__qos_head_wait[A, R](q: AcrQos__QosQueue[A, R], now: int) -> int:
    h = acr_qos__qos_q_head(q)
    if (h is None):
        return -1
    else:
        w = al_wrap((now - acr_qos__qostask_submit_ns(h)))
        if (w < 0):
            return 0
        else:
            return w

# The dispatcher's own pid, stamped on terminal replies (only ever called inside the dispatcher).
# local
# !caps: !actors
def acr_qos__qos_me() -> Pid[str]:
    return self()

# Terminal failure reply for task tk.
# local
# !caps: (!actors !try)
def acr_qos__qos_send_failed[A, R](tk: AcrQos__QosTask[A, R]) -> bool:
    return acr_qos__qos_send(acr_qos__qostask_reply_to(tk), AcrQos__QosFailed(acr_qos__qos_me(), acr_qos__qostask_id(tk), acr_qos__qostask_lane(tk)))

# Choose the lane a general worker serves next (weighted round-robin with aging) from a state
# whose queues are normalized. While :high work waits it wins, except that after `burst`
# consecutive higher-lane picks with lower work waiting the oldest lower head is served (:burst),
# so :high keeps its latency yet :normal/:low get at least 1/(burst+1) of dispatches. Without :high
# work, :normal wins over :low unless the :low head has waited aging-ns (then they alternate 1:1,
# :aged) or the burst share is due. Returns (pair lane reason) with reason :aged, :burst, or
# :strict, or a nil lane when every queue is empty.
# local
def acr_qos__qos_pick_lane[A, R](st: AcrQos__QosSt[A, R], now: int) -> tuple[str | None, str]:
    wh = acr_qos__qos_head_wait(acr_qos__qosst_hi(st), now)
    wn = acr_qos__qos_head_wait(acr_qos__qosst_nm(st), now)
    wl = acr_qos__qos_head_wait(acr_qos__qosst_lo(st), now)
    share = al_bool((acr_qos__qosst_streak(st) >= acr_qos__qosst_burst(st)))
    lower = (sym(":low") if ((wl >= 0) and (wl >= wn)) else (sym(":normal") if (wn >= 0) else None))
    if (wh >= 0):
        if (al_truthy(share) and (not (lower is None))):
            return cons(lower, sym(":burst"))
        else:
            return cons(sym(":high"), sym(":strict"))
    elif ((wn >= 0) and (wl >= 0)):
        if ((wl >= acr_qos__qosst_aging_ns(st)) and (acr_qos__qosst_streak(st) >= 1)):
            return cons(sym(":low"), sym(":aged"))
        elif al_truthy(share):
            return cons(sym(":low"), sym(":burst"))
        else:
            return cons(sym(":normal"), sym(":strict"))
    elif (wn >= 0):
        return cons(sym(":normal"), sym(":strict"))
    elif (wl >= 0):
        return cons(sym(":low"), sym(":strict"))
    else:
        return cons(None, sym(":strict"))

# Hand task to worker w, recording it busy and updating wait counters. A task the runtime cannot
# forward (its argument nested past the wire depth limit) fails alone with QosFailed (counter
# "undeliverable") and w is offered the next task, so the dispatcher itself never dies of it.
# local
# !caps: (!io !actors !try)
def acr_qos__qos_dispatch[A, R](st: AcrQos__QosSt[A, R], w: Pid[AcrQos__QosWorkerCmd[A, R]], task: AcrQos__QosTask[A, R], now: int) -> AcrQos__QosSt[A, R]:
    if (not al_truthy(acr_qos__qos_send(w, AcrQos__QosRun(task)))):
        acr_qos__qos_send_failed(task)
        return acr_qos__qos_assign(acr_qos__qos_st_bump(st, "undeliverable"), w, al_map_get_or(acr_qos__qosst_classes(st), w, sym(":any")))
    else:
        lane = acr_qos__qostask_lane(task)
        k = acr_qos__qos_lane_key(lane)
        ctr = acr_qos__qos_raise(acr_qos__qos_bump(acr_qos__qosst_ctr(st), ("dispatched." + k), 1), ("maxwait_us." + k), al_wrap((al_wrap((now - acr_qos__qostask_submit_ns(task))) // 1000)))
        return acr_qos__qos_st_set_workers(acr_qos__qos_st_set_ctr(st, ctr, acr_qos__qosst_streak(st)), acr_qos__qosst_idle(st), map_put(acr_qos__qosst_busy(st), w, task), acr_qos__qosst_classes(st))

# Park an idle worker of class cls on its idle list.
# local
def acr_qos__qos_park_idle[A, R](st: AcrQos__QosSt[A, R], w: Pid[AcrQos__QosWorkerCmd[A, R]], cls: str) -> AcrQos__QosSt[A, R]:
    idle = acr_qos__qosst_idle(st)
    return acr_qos__qos_st_set_workers(st, map_put(idle, cls, cons(w, al_map_get_or(idle, cls, None))), map_del(acr_qos__qosst_busy(st), w), acr_qos__qosst_classes(st))

# Give an idle worker of class cls its next task, or park it on the idle list for its class.
# local
# !caps: (!io !actors !try)
def acr_qos__qos_assign[A, R](st0: AcrQos__QosSt[A, R], w: Pid[AcrQos__QosWorkerCmd[A, R]], cls: str) -> AcrQos__QosSt[A, R]:
    st = acr_qos__qos_st_norm(st0)
    now = sys_time_ns()
    pick = (acr_qos__qos_pick_lane(st, now) if al_eq(cls, sym(":any")) else cons(cls, sym(":strict")))
    lane0 = head(pick)
    if (lane0 is None):
        return acr_qos__qos_park_idle(st, w, cls)
    else:
        lane = acr_qos__qos_lane_norm(lane0)
        q = acr_qos__qos_st_queue(st, lane)
        task = acr_qos__qos_q_head(q)
        if (task is None):
            return acr_qos__qos_park_idle(st, w, cls)
        else:
            st1 = acr_qos__qos_st_set_queue(st, lane, acr_qos__qos_q_pop(q))
            others = (al_wrap((acr_qos__qosqueue_n(acr_qos__qosst_nm(st1)) + acr_qos__qosqueue_n(acr_qos__qosst_lo(st1)))) if al_eq(lane, sym(":high")) else (acr_qos__qosqueue_n(acr_qos__qosst_lo(st1)) if al_eq(lane, sym(":normal")) else 0))
            reason = tail(pick)
            streak = (acr_qos__qosst_streak(st1) if (not al_eq(cls, sym(":any"))) else (al_wrap((acr_qos__qosst_streak(st1) + 1)) if (al_eq(reason, sym(":strict")) and (others > 0)) else 0))
            ctr0 = acr_qos__qosst_ctr(st1)
            ctr = (acr_qos__qos_bump(ctr0, "aged", 1) if al_eq(reason, sym(":aged")) else (acr_qos__qos_bump(ctr0, "burst", 1) if al_eq(reason, sym(":burst")) else ctr0))
            return acr_qos__qos_dispatch(acr_qos__qos_st_set_ctr(st1, ctr, streak), w, task, now)

# Re-offer queued work to each worker in ws (each is parked again when nothing suits it).
# local
# !caps: (!io !actors !try)
def acr_qos__qos_assign_all[A, R](st: AcrQos__QosSt[A, R], ws: list[Pid[AcrQos__QosWorkerCmd[A, R]]], cls: str) -> AcrQos__QosSt[A, R]:
    if (ws is None):
        return st
    else:
        return acr_qos__qos_assign_all(acr_qos__qos_assign(st, head(ws), cls), tail(ws), cls)

# Re-offer queued work to every idle worker of the given classes, in order.
# local
# !caps: (!io !actors !try)
def acr_qos__qos_pump_classes[A, R](st: AcrQos__QosSt[A, R], cs: list[str]) -> AcrQos__QosSt[A, R]:
    if (cs is None):
        return st
    else:
        cls = head(cs)
        ws = acr_qos__qos_idle_of(st, cls)
        st1 = acr_qos__qos_st_set_workers(st, map_put(acr_qos__qosst_idle(st), cls, None), acr_qos__qosst_busy(st), acr_qos__qosst_classes(st))
        return acr_qos__qos_pump_classes(acr_qos__qos_assign_all(st1, ws, cls), tail(cs))

# Dispatch queued work onto idle eligible workers (dedicated lanes first, then general workers);
# run after a task changes lane so an idle reserved worker picks it up at once.
# local
# !caps: (!io !actors !try)
def acr_qos__qos_pump[A, R](st: AcrQos__QosSt[A, R]) -> AcrQos__QosSt[A, R]:
    return acr_qos__qos_pump_classes(st, [sym(":high"), sym(":normal"), sym(":low"), sym(":any")])

# Lane worker loop: run worker-fn on each task and report the result (and the observed wait) to
# the dispatcher, which relays the single terminal reply to the submitter.
# local
# !caps: (!io !actors !e)
def acr_qos__qos_worker_loop[A, R](sched: Pid[AcrQos__QosCmd[A, R]], worker_fn: Callable[[A], R]) -> str:
    me: Pid[AcrQos__QosWorkerCmd[A, R]] = self()
    __xar_msg = recv()  # recv-match
    match __xar_msg:
        case AcrQos__QosRun(task):
            t0 = sys_time_ns()
            v = worker_fn(acr_qos__qostask_arg(task))
            t1 = sys_time_ns()
            send(
                sched,
                AcrQos__QosResult(
                    me,
                    acr_qos__qostask_id(task),
                    v,
                    al_wrap((t0 - acr_qos__qostask_submit_ns(task))),
                    al_wrap((t1 - t0))
                )
            )
            return acr_qos__qos_worker_loop(sched, worker_fn)
        case _:
            return acr_qos__qos_worker_loop(sched, worker_fn)

# Spawn one worker linked to the exit-trapping dispatcher.
# local
# !caps: (!io !actors !e)
def acr_qos__qos_spawn_worker[A, R](sched: Pid[AcrQos__QosCmd[A, R]], worker_fn: Callable[[A], R]) -> Pid[AcrQos__QosWorkerCmd[A, R]]:
    w: Pid[AcrQos__QosWorkerCmd[A, R]] = spawn((lambda : acr_qos__qos_worker_loop(sched, worker_fn)), None)
    sup.link(w)
    return w

# Spawn n workers of class cls, registering each and offering it queued work.
# local
# !caps: (!io !actors !try !e)
def acr_qos__qos_add_workers[A, R](st: AcrQos__QosSt[A, R], sched: Pid[AcrQos__QosCmd[A, R]], worker_fn: Callable[[A], R], cls: str, n: int) -> AcrQos__QosSt[A, R]:
    if (n <= 0):
        return st
    else:
        w = acr_qos__qos_spawn_worker(sched, worker_fn)
        st1 = acr_qos__qos_st_set_workers(st, acr_qos__qosst_idle(st), acr_qos__qosst_busy(st), map_put(acr_qos__qosst_classes(st), w, cls))
        return acr_qos__qos_add_workers(acr_qos__qos_assign(st1, w, cls), sched, worker_fn, cls, al_wrap((n - 1)))

# Pick an idle worker able to run a task of lane: a dedicated lane worker first, then a general one.
# Returns (pair class-or-nil worker-list).
# local
def acr_qos__qos_find_idle[A, R](st: AcrQos__QosSt[A, R], lane: str) -> tuple[str | None, list[Pid[AcrQos__QosWorkerCmd[A, R]]]]:
    ded = acr_qos__qos_idle_of(st, lane)
    if (not (ded is None)):
        return cons(lane, ded)
    else:
        gen = acr_qos__qos_idle_of(st, sym(":any"))
        if (gen is None):
            return cons(None, None)
        else:
            return cons(sym(":any"), gen)

# Admit one submitted task under the next id: acknowledge the submitter (QosSubmitted), then
# dispatch it to a suitable idle worker, append it to its lane queue, or reject it with QosFailed
# (counter "rejected") when that queue already holds `cap` tasks. A submit stamp ahead of the
# dispatcher's clock is clamped to now, so reported waits are never negative.
# local
# !caps: (!io !actors !try)
def acr_qos__qos_admit[A, R](st0: AcrQos__QosSt[A, R], ref: int, task0: AcrQos__QosTask[A, R]) -> AcrQos__QosSt[A, R]:
    now = sys_time_ns()
    task = (
        acr_qos__make_qostask(
            acr_qos__qostask_id(task0),
            acr_qos__qostask_lane(task0),
            acr_qos__qostask_arg(task0),
            acr_qos__qostask_reply_to(task0),
            now
        )
        if (acr_qos__qostask_submit_ns(task0) > now)
        else task0
    )
    lane = acr_qos__qostask_lane(task)
    id = acr_qos__qostask_id(task)
    from_ = acr_qos__qostask_reply_to(task)
    st = acr_qos__qos_st_set_ids(acr_qos__qos_st_bump(st0, ("submitted." + acr_qos__qos_lane_key(lane))), id, acr_qos__qosst_abandoned(st0))
    hit = acr_qos__qos_find_idle(st, lane)
    cls = head(hit)
    if ((cls is None) and
        (acr_qos__qosqueue_n(acr_qos__qos_st_queue(st, lane)) >= acr_qos__qosst_cap(st))):
        acr_qos__qos_send(from_, AcrQos__QosSubmitted(ref, id, None))
        acr_qos__qos_send_failed(task)
        return acr_qos__qos_st_bump(st, "rejected")
    elif (cls is None):
        acr_qos__qos_send(from_, AcrQos__QosSubmitted(ref, id, True))
        return acr_qos__qos_st_set_queue(st, lane, acr_qos__qos_q_push(acr_qos__qos_st_queue(st, lane), task))
    else:
        acr_qos__qos_send(from_, AcrQos__QosSubmitted(ref, id, True))
        ws = tail(hit)
        st2 = acr_qos__qos_st_set_workers(st, map_put(acr_qos__qosst_idle(st), cls, tail(ws)), acr_qos__qosst_busy(st), acr_qos__qosst_classes(st))
        return acr_qos__qos_dispatch(st2, head(ws), task, sys_time_ns())

# Remove a queued task by id owned by owner (when non-nil) from whichever lane holds it.
# local
def acr_qos__qos_remove_any_for[A, R](st: AcrQos__QosSt[A, R], id: int, owner: Pid[AcrQos__QosReply[R]] | None) -> tuple[AcrQos__QosTask[A, R] | None, AcrQos__QosSt[A, R]]:
    h = acr_qos__qos_q_remove_for(acr_qos__qosst_hi(st), id, owner)
    if (not (head(h) is None)):
        return cons(head(h), acr_qos__qos_st_set_queue(st, sym(":high"), tail(h)))
    else:
        n = acr_qos__qos_q_remove_for(acr_qos__qosst_nm(st), id, owner)
        if (not (head(n) is None)):
            return cons(head(n), acr_qos__qos_st_set_queue(st, sym(":normal"), tail(n)))
        else:
            l = acr_qos__qos_q_remove_for(acr_qos__qosst_lo(st), id, owner)
            if (not (head(l) is None)):
                return cons(head(l), acr_qos__qos_st_set_queue(st, sym(":low"), tail(l)))
            else:
                return cons(None, st)

# Move a queued task owned by from (its submitter, like a cancel) to another lane, keeping its submit
# stamp and honoring the target lane cap; (pair outcome new-state) with outcome :moved, :same,
# :capped, or :missing (also for another actor's task, so ids cannot be hijacked).
# local
def acr_qos__qos_reprio[A, R](st: AcrQos__QosSt[A, R], id: int, lane: str, from_: Pid[AcrQos__QosReply[R]]) -> tuple[str, AcrQos__QosSt[A, R]]:
    rm = acr_qos__qos_remove_any_for(st, id, from_)
    found = head(rm)
    if (found is None):
        return cons(sym(":missing"), st)
    elif al_eq(acr_qos__qostask_lane(found), lane):
        return cons(sym(":same"), st)
    elif (acr_qos__qosqueue_n(acr_qos__qos_st_queue(st, lane)) >= acr_qos__qosst_cap(st)):
        return cons(sym(":capped"), acr_qos__qos_st_bump(st, "reprio_rejected"))
    else:
        st1 = acr_qos__qos_st_bump(tail(rm), "reprioritized")
        moved = acr_qos__make_qostask(
            acr_qos__qostask_id(found),
            lane,
            acr_qos__qostask_arg(found),
            acr_qos__qostask_reply_to(found),
            acr_qos__qostask_submit_ns(found)
        )
        return cons(
            sym(":moved"),
            acr_qos__qos_st_set_queue(st1, lane, acr_qos__qos_q_push(acr_qos__qos_st_queue(st1, lane), moved))
        )

# True when some busy worker in ws runs the task with id owned by owner.
# local
def acr_qos__qos_busy_id_for_p[A, R](ws: list[Pid[AcrQos__QosWorkerCmd[A, R]]], busy: dict[Pid[AcrQos__QosWorkerCmd[A, R]], AcrQos__QosTask[A, R]], id: int, owner: Pid[AcrQos__QosReply[R]]) -> bool:
    if (ws is None):
        return None
    elif al_truthy((
        lambda tsk:
            (
                al_bool(al_num_eq(acr_qos__qostask_id(tsk), id)) and
                al_equal(acr_qos__qostask_reply_to(tsk), owner)
            )
    )(busy.get(head(ws)))):
        return True
    else:
        return acr_qos__qos_busy_id_for_p(tail(ws), busy, id, owner)

# Count all idle workers across classes.
# local
def acr_qos__qos_idle_count[A, R](idle: dict[str, list[Pid[AcrQos__QosWorkerCmd[A, R]]]]) -> int:
    return al_wrap((al_wrap((al_len(al_map_get_or(idle, sym(":any"), None)) + al_len(al_map_get_or(idle, sym(":high"), None)))) + al_wrap((al_len(al_map_get_or(idle, sym(":normal"), None)) + al_len(al_map_get_or(idle, sym(":low"), None))))))

# Telemetry snapshot of the dispatcher state.
# local
def acr_qos__qos_snapshot[A, R](st: AcrQos__QosSt[A, R]) -> AcrQos__QosStats:
    return map_put(map_put(map_put(map_put(map_put(map_put(map_put(acr_qos__qosst_ctr(st), "queued.high", acr_qos__qosqueue_n(acr_qos__qosst_hi(st))), "queued.normal", acr_qos__qosqueue_n(acr_qos__qosst_nm(st))), "queued.low", acr_qos__qosqueue_n(acr_qos__qosst_lo(st))), "workers", al_len(acr_qos__qosst_classes(st))), "idle", acr_qos__qos_idle_count(acr_qos__qosst_idle(st))), "abandoned", al_len(acr_qos__qosst_abandoned(st))), "cap", acr_qos__qosst_cap(st))

# Reply QosFailed to every task in a list.
# local
# !caps: (!actors !try)
def acr_qos__qos_fail_list[A, R](xs: list[AcrQos__QosTask[A, R]]) -> bool:
    if (xs is None):
        return True
    else:
        acr_qos__qos_send_failed(head(xs))
        return acr_qos__qos_fail_list(tail(xs))

# Fail every queued task of a queue.
# local
# !caps: (!actors !try)
def acr_qos__qos_fail_queue[A, R](q: AcrQos__QosQueue[A, R]) -> bool:
    acr_qos__qos_fail_list(acr_qos__qosqueue_front(q))
    return acr_qos__qos_fail_list(reverse(acr_qos__qosqueue_back(q)))

# Remove one pid from a worker list.
# local
def acr_qos__qos_remove_pid[A, R](ws: list[Pid[AcrQos__QosWorkerCmd[A, R]]], w: Pid[AcrQos__QosWorkerCmd[A, R]], acc: list[Pid[AcrQos__QosWorkerCmd[A, R]]]) -> list[Pid[AcrQos__QosWorkerCmd[A, R]]]:
    if (ws is None):
        return reverse(acc)
    elif al_equal(head(ws), w):
        return acr_qos__qos_remove_pid(tail(ws), w, acc)
    else:
        return acr_qos__qos_remove_pid(tail(ws), w, cons(head(ws), acc))

# Complete the task worker w reported: relay QosDone to its submitter unless the caller abandoned
# it, count it done, and mark w no longer busy. A stale or duplicate report changes nothing.
# local
# !caps: (!actors !try)
def acr_qos__qos_complete[A, R](st: AcrQos__QosSt[A, R], w: Pid[AcrQos__QosWorkerCmd[A, R]], id: int, v: R, wait: int, run: int) -> tuple[bool, AcrQos__QosSt[A, R]]:
    busy = acr_qos__qosst_busy(st)
    if ((w in busy) and al_num_eq(acr_qos__qostask_id(busy.get(w)), id)):
        tk = busy.get(w)
        abd = acr_qos__qosst_abandoned(st)
        lane = acr_qos__qostask_lane(tk)
        if (id in abd):
            None
        else:
            acr_qos__qos_send(acr_qos__qostask_reply_to(tk), AcrQos__QosDone(acr_qos__qos_me(), id, lane, v, wait, run))
        return cons(
            True,
            acr_qos__qos_st_set_ids(acr_qos__qos_st_set_workers(acr_qos__qos_st_bump(st, ("done." + acr_qos__qos_lane_key(lane))), acr_qos__qosst_idle(st), map_del(busy, w), acr_qos__qosst_classes(st)), acr_qos__qosst_seq(st), map_del(abd, id))
        )
    else:
        return cons(None, st)

# Fail the task held by a dead (or abandoned-at-stop) worker w: QosFailed unless its caller already
# gave up, counted "failed"; w is no longer busy.
# local
# !caps: (!actors !try)
def acr_qos__qos_fail_busy[A, R](st: AcrQos__QosSt[A, R], w: Pid[AcrQos__QosWorkerCmd[A, R]]) -> AcrQos__QosSt[A, R]:
    busy = acr_qos__qosst_busy(st)
    if (w in busy):
        tk = busy.get(w)
        id = acr_qos__qostask_id(tk)
        abd = acr_qos__qosst_abandoned(st)
        if (id in abd):
            None
        else:
            acr_qos__qos_send_failed(tk)
        return acr_qos__qos_st_set_ids(acr_qos__qos_st_set_workers(acr_qos__qos_st_bump(st, "failed"), acr_qos__qosst_idle(st), map_del(busy, w), acr_qos__qosst_classes(st)), acr_qos__qosst_seq(st), map_del(abd, id))
    else:
        return st

# Forget a dead worker: drop it from its idle list and the class map.
# local
def acr_qos__qos_forget_worker[A, R](st: AcrQos__QosSt[A, R], w: Pid[AcrQos__QosWorkerCmd[A, R]]) -> AcrQos__QosSt[A, R]:
    cls = al_map_get_or(acr_qos__qosst_classes(st), w, sym(":any"))
    idle = acr_qos__qosst_idle(st)
    return acr_qos__qos_st_set_workers(st, map_put(idle, cls, acr_qos__qos_remove_pid(al_map_get_or(idle, cls, None), w, None)), acr_qos__qosst_busy(st), map_del(acr_qos__qosst_classes(st), w))

# Fail the tasks of every worker in ws.
# local
# !caps: (!actors !try)
def acr_qos__qos_fail_all_busy[A, R](st: AcrQos__QosSt[A, R], ws: list[Pid[AcrQos__QosWorkerCmd[A, R]]]) -> AcrQos__QosSt[A, R]:
    if (ws is None):
        return st
    else:
        return acr_qos__qos_fail_all_busy(acr_qos__qos_fail_busy(st, head(ws)), tail(ws))

# Send an untrappable kill to every worker (they stay linked, so each death is reported back).
# local
# !caps: !actors
def acr_qos__qos_kill_all[A, R](ws: list[Pid[AcrQos__QosWorkerCmd[A, R]]]) -> bool:
    if (ws is None):
        return True
    else:
        sup.exit_actor(head(ws), sym("kill"))
        return acr_qos__qos_kill_all(tail(ws))

# Answer a cancel from a qos-call that timed out: only the task's submitter (reply-to == from)
# may cancel it; a queued task is dropped silently (:removed), an in-flight task is marked so its
# result is discarded (:abandoned), anything else is :gone.
# local
# !caps: (!actors !try)
def acr_qos__qos_on_cancel[A, R](st: AcrQos__QosSt[A, R], ref: int, id: int, from_: Pid[AcrQos__QosReply[R]]) -> AcrQos__QosSt[A, R]:
    rm = acr_qos__qos_remove_any_for(st, id, from_)
    if (not (head(rm) is None)):
        acr_qos__qos_send(from_, AcrQos__QosCancelAck(ref, sym(":removed")))
        return acr_qos__qos_st_bump(tail(rm), "canceled")
    elif al_truthy(acr_qos__qos_busy_id_for_p(map_keys(acr_qos__qosst_busy(st)), acr_qos__qosst_busy(st), id, from_)):
        acr_qos__qos_send(from_, AcrQos__QosCancelAck(ref, sym(":abandoned")))
        return acr_qos__qos_st_set_ids(st, acr_qos__qosst_seq(st), map_put(acr_qos__qosst_abandoned(st), id, True))
    else:
        acr_qos__qos_send(from_, AcrQos__QosCancelAck(ref, sym(":gone")))
        return st

# After stop: reject every message already queued (submits get QosSubmitted nil plus QosFailed,
# controls get negative acks), collecting extra stop requesters; ends when the mailbox is empty.
# local
# !caps: (!io !actors !try)
def acr_qos__qos_stop_drain[A, R](st: AcrQos__QosSt[A, R], stoppers: list[tuple[int, Pid[AcrQos__QosReply[R]]]]) -> list[tuple[int, Pid[AcrQos__QosReply[R]]]]:
    __xar_msg = recv_timeout(0)  # recv-match
    if __xar_msg is None:
        return stoppers
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrQos__QosSubmit(ref, lane, _, from_, _):
                id = al_wrap((acr_qos__qosst_seq(st) + 1))
                acr_qos__qos_send(from_, AcrQos__QosSubmitted(ref, id, None))
                acr_qos__qos_send(from_, AcrQos__QosFailed(acr_qos__qos_me(), id, acr_qos__qos_lane_norm(lane)))
                return acr_qos__qos_stop_drain(acr_qos__qos_st_set_ids(st, id, acr_qos__qosst_abandoned(st)), stoppers)
            case AcrQos__QosSetPrio(ref, _, _, from_):
                acr_qos__qos_send(from_, AcrQos__QosPrioAck(ref, None))
                return acr_qos__qos_stop_drain(st, stoppers)
            case AcrQos__QosCancel(ref, _, from_):
                acr_qos__qos_send(from_, AcrQos__QosCancelAck(ref, sym(":gone")))
                return acr_qos__qos_stop_drain(st, stoppers)
            case AcrQos__QosAddLane(ref, _, _, from_):
                acr_qos__qos_send(from_, AcrQos__QosLaneAck(ref, -1))
                return acr_qos__qos_stop_drain(st, stoppers)
            case AcrQos__QosStatsReq(ref, from_):
                acr_qos__qos_send(from_, AcrQos__QosStatsAck(ref, acr_qos__qos_snapshot(st)))
                return acr_qos__qos_stop_drain(st, stoppers)
            case AcrQos__QosSchedStop(ref, from_):
                return acr_qos__qos_stop_drain(st, cons(cons(ref, from_), stoppers))
            case _:
                return acr_qos__qos_stop_drain(st, stoppers)

# Acknowledge every stop requester with whether all workers were confirmed dead.
# local
# !caps: (!actors !try)
def acr_qos__qos_ack_stoppers[R](xs: list[tuple[int, Pid[AcrQos__QosReply[R]]]], clean: bool) -> bool:
    if (xs is None):
        return True
    else:
        acr_qos__qos_send(tail(head(xs)), AcrQos__QosStopAck(head(head(xs)), clean))
        return acr_qos__qos_ack_stoppers(tail(xs), clean)

# Wait (until deadline-ns) for every killed worker's exit report, relaying results that raced the
# kill, so each task gets exactly one terminal outcome; then drain the mailbox and acknowledge.
# local
# !caps: (!io !actors !try)
def acr_qos__qos_stop_wait[A, R](st: AcrQos__QosSt[A, R], deadline: int, stoppers: list[tuple[int, Pid[AcrQos__QosReply[R]]]]) -> str:
    if al_num_eq(al_len(acr_qos__qosst_classes(st)), 0):
        acr_qos__qos_ack_stoppers(acr_qos__qos_stop_drain(st, stoppers), True)
        return sym("stopped")
    else:
        left = al_wrap((al_wrap((deadline - sys_time_ns())) // 1000000))
        __xar_msg = recv_timeout((0 if (left < 0) else left))  # recv-match
        if __xar_msg is None:
            st1 = acr_qos__qos_fail_all_busy(st, map_keys(acr_qos__qosst_busy(st)))
            acr_qos__qos_ack_stoppers(acr_qos__qos_stop_drain(st1, stoppers), None)
            return sym("stopped")
        else:
            __xar_m = __xar_msg[1]
            match __xar_m:
                case AcrQos__QosResult(w, id, v, wait, run):
                    return acr_qos__qos_stop_wait(tail(acr_qos__qos_complete(st, w, id, v, wait, run)), deadline, stoppers)
                case [_xa_m0, dead, _] if (_xa_m0 == sym("exit") and (al_truthy(pidp(dead)) and (dead in acr_qos__qosst_classes(st)))):
                    return acr_qos__qos_stop_wait(acr_qos__qos_forget_worker(acr_qos__qos_fail_busy(st, dead), dead), deadline, stoppers)
                case AcrQos__QosSchedStop(ref, from_):
                    return acr_qos__qos_stop_wait(st, deadline, cons(cons(ref, from_), stoppers))

# Begin stop: fail every queued task, kill every worker, and wait up to 5 s for their exits.
# local
# !caps: (!io !actors !try)
def acr_qos__qos_stop_begin[A, R](st: AcrQos__QosSt[A, R], ref: int, from_: Pid[AcrQos__QosReply[R]]) -> str:
    acr_qos__qos_fail_queue(acr_qos__qosst_hi(st))
    acr_qos__qos_fail_queue(acr_qos__qosst_nm(st))
    acr_qos__qos_fail_queue(acr_qos__qosst_lo(st))
    acr_qos__qos_kill_all(map_keys(acr_qos__qosst_classes(st)))
    return acr_qos__qos_stop_wait(acr_qos__qos_st_set_queues(st, acr_qos__qos_q_empty(), acr_qos__qos_q_empty(), acr_qos__qos_q_empty()), al_wrap((sys_time_ns() + 5000000000)), [cons(ref, from_)])

# Dispatcher recv-match TCO loop: admission, results, reprioritization (with immediate dispatch),
# cancellation, lane growth, telemetry, crash replacement (an in-flight task of a crashed worker
# gets QosFailed), and stop.
# local
# !caps: (!io !actors !try !e)
def acr_qos__qos_sched_loop[A, R](me: Pid[AcrQos__QosCmd[A, R]], worker_fn: Callable[[A], R], st: AcrQos__QosSt[A, R]) -> str:
    __xar_msg = recv()  # recv-match
    match __xar_msg:
        case AcrQos__QosSubmit(ref, lane, arg, from_, sub_ns):
            return acr_qos__qos_sched_loop(me, worker_fn, acr_qos__qos_admit(st, ref, acr_qos__make_qostask(
                al_wrap((acr_qos__qosst_seq(st) + 1)),
                acr_qos__qos_lane_norm(lane),
                arg,
                from_,
                sub_ns
            )))
        case AcrQos__QosResult(w, id, v, wait, run):
            c = acr_qos__qos_complete(st, w, id, v, wait, run)
            return acr_qos__qos_sched_loop(me, worker_fn, (
                acr_qos__qos_assign(tail(c), w, al_map_get_or(acr_qos__qosst_classes(st), w, sym(":any")))
                if al_truthy(head(c))
                else tail(c)
            ))
        case AcrQos__QosSetPrio(ref, id, lane, from_):
            rp = acr_qos__qos_reprio(st, id, acr_qos__qos_lane_norm(lane), from_)
            out = head(rp)
            acr_qos__qos_send(from_, AcrQos__QosPrioAck(ref, (al_eq(out, sym(":moved")) or al_eq(out, sym(":same")))))
            return acr_qos__qos_sched_loop(me, worker_fn, (acr_qos__qos_pump(tail(rp)) if al_eq(out, sym(":moved")) else tail(rp)))
        case AcrQos__QosCancel(ref, id, from_):
            return acr_qos__qos_sched_loop(me, worker_fn, acr_qos__qos_on_cancel(st, ref, id, from_))
        case AcrQos__QosAddLane(ref, lane, n, from_):
            cls = (sym(":any") if al_eq(lane, sym(":any")) else acr_qos__qos_lane_norm(lane))
            st1 = acr_qos__qos_add_workers(st, me, worker_fn, cls, n)
            acr_qos__qos_send(from_, AcrQos__QosLaneAck(ref, al_len(acr_qos__qosst_classes(st1))))
            return acr_qos__qos_sched_loop(me, worker_fn, st1)
        case AcrQos__QosStatsReq(ref, from_):
            acr_qos__qos_send(from_, AcrQos__QosStatsAck(ref, acr_qos__qos_snapshot(st)))
            return acr_qos__qos_sched_loop(me, worker_fn, st)
        case AcrQos__QosSchedStop(ref, from_):
            return acr_qos__qos_stop_begin(st, ref, from_)
        case [_xa_m0, dead, _] if _xa_m0 == sym("exit"):
            if (al_truthy(pidp(dead)) and (dead in acr_qos__qosst_classes(st))):
                cls = acr_qos__qosst_classes(st).get(dead)
                st1 = acr_qos__qos_forget_worker(acr_qos__qos_fail_busy(st, dead), dead)
                return acr_qos__qos_sched_loop(me, worker_fn, acr_qos__qos_add_workers(st1, me, worker_fn, cls, 1))
            else:
                return acr_qos__qos_sched_loop(me, worker_fn, st)
        case _:
            return acr_qos__qos_sched_loop(me, worker_fn, st)

# Start a QoS dispatcher with `general` workers serving all lanes by priority, `reserved` workers
# dedicated to :high, aging-ms (>= 1) before a waiting :normal/:low head is promoted, `burst` (>= 1)
# consecutive higher-lane picks before a lower lane is served, and at most `cap` (>= 1) queued tasks
# per lane. With rt-qos enabled and ALIEN_ACR_PIN_WORKERS=1 the dispatcher first pins every
# scheduler OS thread to its own allowed CPU (stats key "pinned": thread count, or -1 on failure).
# !caps: (!io !fs-ro !exec !try !actors !e)
def acr_qos__qos_sched_start_capped[A, R](general: int, reserved: int, aging_ms: int, burst: int, cap: int, worker_fn: Callable[[A], R]) -> Pid[AcrQos__QosCmd[A, R]]:
    cfg = acr_qos__qos_config()
    ng = (1 if (general < 1) else general)
    nr = (0 if (reserved < 0) else reserved)
    age = al_wrap((acr_qos__qos_bounded_ms((1 if (aging_ms < 1) else aging_ms)) * 1000000))
    bst = (1 if (burst < 1) else burst)
    lcap = (1 if (cap < 1) else cap)
    return spawn(
        (lambda : (sup.trap_exit(True), (
            lambda me:
                (
                    lambda pinned:
                        (
                            lambda st0:
                                (
                                    lambda st1:
                                        (
                                            lambda st2:
                                                acr_qos__qos_sched_loop(me, worker_fn, st2)
                                        )(acr_qos__qos_add_workers(st1, me, worker_fn, sym(":high"), nr))
                                )(acr_qos__qos_add_workers(st0, me, worker_fn, sym(":any"), ng))
                        )(acr_qos__make_qosst(
                                acr_qos__qos_q_empty(),
                                acr_qos__qos_q_empty(),
                                acr_qos__qos_q_empty(),
                                {},
                                {},
                                {},
                                map_put({}, "pinned", pinned),
                                0,
                                age,
                                bst,
                                lcap,
                                0,
                                {}
                            ))
                )((
                        (lambda __xar_m: (al_len(ps) if False else (-1 if False else None)))(acr_qos__qos_pin_workers())
                        if al_truthy(acr_qos__qosconfig_pin_workers(cfg))
                        else 0
                    ))
        )(self()))[-1]),
        None
    )

# qos-sched-start-capped with the default per-lane cap of 65536 queued tasks.
# !caps: (!io !fs-ro !exec !try !actors !e)
def acr_qos__qos_sched_start_opts[A, R](general: int, reserved: int, aging_ms: int, burst: int, worker_fn: Callable[[A], R]) -> Pid[AcrQos__QosCmd[A, R]]:
    return acr_qos__qos_sched_start_capped(general, reserved, aging_ms, burst, 65536, worker_fn)

# Start a QoS dispatcher with default policy: 1 reserved :high worker, 5 ms aging, burst 8.
# !caps: (!io !fs-ro !exec !try !actors !e)
def acr_qos__qos_sched_start[A, R](workers: int, worker_fn: Callable[[A], R]) -> Pid[AcrQos__QosCmd[A, R]]:
    return acr_qos__qos_sched_start_opts(workers, 1, 5, 8, worker_fn)

# Take an already-queued dispatcher reply for ref without waiting, or nil.
# local
# !caps: !actors
def acr_qos__qos_ctl_drain[R](ref: int) -> AcrQos__QosReply[R] | None:
    __xar_msg = recv_timeout(0)  # recv-match
    if __xar_msg is None:
        return None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrQos__QosSubmitted(r2, i, o) if al_num_eq(r2, ref):
                return AcrQos__QosSubmitted(r2, i, o)
            case AcrQos__QosPrioAck(r2, f) if al_num_eq(r2, ref):
                return AcrQos__QosPrioAck(r2, f)
            case AcrQos__QosCancelAck(r2, s) if al_num_eq(r2, ref):
                return AcrQos__QosCancelAck(r2, s)
            case AcrQos__QosStatsAck(r2, s) if al_num_eq(r2, ref):
                return AcrQos__QosStatsAck(r2, s)
            case AcrQos__QosLaneAck(r2, c) if al_num_eq(r2, ref):
                return AcrQos__QosLaneAck(r2, c)
            case AcrQos__QosStopAck(r2, c) if al_num_eq(r2, ref):
                return AcrQos__QosStopAck(r2, c)

# Wait for the dispatcher's reply to ref, probing its liveness after each quiet slice; nil once
# the dispatcher is gone with no reply queued (a live dispatcher always answers).
# local
# !caps: (!io !actors)
def acr_qos__qos_ctl_wait[A, R](sched: Pid[AcrQos__QosCmd[A, R]], ref: int, slice: int) -> AcrQos__QosReply[R] | None:
    __xar_msg = recv_timeout(slice)  # recv-match
    if __xar_msg is None:
        if al_truthy(acr_qos__qos_alive_p(sched)):
            return acr_qos__qos_ctl_wait(sched, ref, acr_qos__qos_next_slice(slice))
        else:
            return acr_qos__qos_ctl_drain(ref)
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrQos__QosSubmitted(r2, i, o) if al_num_eq(r2, ref):
                return AcrQos__QosSubmitted(r2, i, o)
            case AcrQos__QosPrioAck(r2, f) if al_num_eq(r2, ref):
                return AcrQos__QosPrioAck(r2, f)
            case AcrQos__QosCancelAck(r2, s) if al_num_eq(r2, ref):
                return AcrQos__QosCancelAck(r2, s)
            case AcrQos__QosStatsAck(r2, s) if al_num_eq(r2, ref):
                return AcrQos__QosStatsAck(r2, s)
            case AcrQos__QosLaneAck(r2, c) if al_num_eq(r2, ref):
                return AcrQos__QosLaneAck(r2, c)
            case AcrQos__QosStopAck(r2, c) if al_num_eq(r2, ref):
                return AcrQos__QosStopAck(r2, c)

# Submit arg on lane and return its scheduler-assigned id (strictly increasing per scheduler), or
# -1 when the scheduler is gone. The synchronous admission ack bounds each submitter to one
# in-flight submit; the terminal QosDone/QosFailed for the id later goes to the caller.
# !caps: (!io !actors)
def acr_qos__qos_submit[A, R](sched: Pid[AcrQos__QosCmd[A, R]], lane: str, arg: A) -> int:
    me: Pid[AcrQos__QosReply[R]] = self()
    ref = acr_qos__qos_fresh_ref()
    send(sched, AcrQos__QosSubmit(ref, acr_qos__qos_lane_norm(lane), arg, me, sys_time_ns()))
    rep: AcrQos__QosReply[R] | None = acr_qos__qos_ctl_wait(sched, ref, 25)
    if (rep is None):
        return -1
    else:
        match rep:
            case AcrQos__QosSubmitted(_, id, _):
                return id
            case _:
                return -1

# Take an already-queued terminal reply from sched for id (any id when id < 0) without waiting:
# (pair :ok reply), or (pair :dead nil) when there is none.
# local
# !caps: !actors
def acr_qos__qos_await_drain[A, R](sched: Pid[AcrQos__QosCmd[A, R]], id: int) -> tuple[str, AcrQos__QosReply[R] | None]:
    __xar_msg = recv_timeout(0)  # recv-match
    if __xar_msg is None:
        return cons(sym(":dead"), None)
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrQos__QosDone(s, i, l, v, w, x) if (al_equal(s, sched) and ((id < 0) or al_num_eq(i, id))):
                return cons(sym(":ok"), AcrQos__QosDone(s, i, l, v, w, x))
            case AcrQos__QosFailed(s, i, l) if (al_equal(s, sched) and ((id < 0) or al_num_eq(i, id))):
                return cons(sym(":ok"), AcrQos__QosFailed(s, i, l))

# Wait until deadline (< 0: none) for sched's terminal reply to id (any id when id < 0), matching
# only that scheduler's replies and probing its liveness after each quiet slice: (pair :ok reply),
# (pair :timeout nil), or (pair :dead nil) once the dispatcher is gone with nothing queued.
# local
# !caps: (!io !actors)
def acr_qos__qos_await_loop[A, R](sched: Pid[AcrQos__QosCmd[A, R]], id: int, slice: int, deadline: int) -> tuple[str, AcrQos__QosReply[R] | None]:
    __xar_msg = recv_timeout(acr_qos__qos_slice_wait(slice, deadline))  # recv-match
    if __xar_msg is None:
        if ((deadline >= 0) and (sys_time_ns() >= deadline)):
            return cons(sym(":timeout"), None)
        elif al_truthy(acr_qos__qos_alive_p(sched)):
            return acr_qos__qos_await_loop(sched, id, acr_qos__qos_next_slice(slice), deadline)
        else:
            return acr_qos__qos_await_drain(sched, id)
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrQos__QosDone(s, i, l, v, w, x) if (al_equal(s, sched) and ((id < 0) or al_num_eq(i, id))):
                return cons(sym(":ok"), AcrQos__QosDone(s, i, l, v, w, x))
            case AcrQos__QosFailed(s, i, l) if (al_equal(s, sched) and ((id < 0) or al_num_eq(i, id))):
                return cons(sym(":ok"), AcrQos__QosFailed(s, i, l))

# Wait for sched's reply to one submitted id (any id when id < 0); nil on timeout or once the
# dispatcher is gone (timeout-ms < 0 waits until one of those, 0 only takes an already-queued reply).
# Replies from other schedulers are never taken, even when their ids collide.
# !caps: (!io !actors)
def acr_qos__qos_await[A, R](sched: Pid[AcrQos__QosCmd[A, R]], id: int, timeout_ms: int) -> AcrQos__QosReply[R] | None:
    return tail(acr_qos__qos_await_loop(sched, id, 25, acr_qos__qos_deadline(timeout_ms)))

# Value of a QosDone reply, or nil.
# local
def acr_qos__qos_reply_val[R](rep: AcrQos__QosReply[R]) -> R | None:
    match rep:
        case AcrQos__QosDone(_, _, _, v, _, _):
            return v
        case _:
            return None

# After a qos-call timeout, cancel the task and settle it: once the dispatcher acks, no reply for
# id can arrive later, so a completion that raced the timeout is collected here instead of leaking
# into a later qos-await.
# local
# !caps: (!io !actors)
def acr_qos__qos_call_abandon[A, R](sched: Pid[AcrQos__QosCmd[A, R]], id: int) -> R | None:
    me: Pid[AcrQos__QosReply[R]] = self()
    ref = acr_qos__qos_fresh_ref()
    send(sched, AcrQos__QosCancel(ref, id, me))
    acr_qos__qos_ctl_wait(sched, ref, 25)
    late: AcrQos__QosReply[R] | None = tail(acr_qos__qos_await_drain(sched, id))
    if (late is None):
        return None
    else:
        return acr_qos__qos_reply_val(late)

# Synchronous submit: the task result, or nil on failure, timeout (a timed-out task is canceled and
# leaves no stray reply behind), or the dispatcher's death (even with timeout-ms < 0).
# !caps: (!io !actors)
def acr_qos__qos_call[A, R](sched: Pid[AcrQos__QosCmd[A, R]], lane: str, arg: A, timeout_ms: int) -> R | None:
    id = acr_qos__qos_submit(sched, lane, arg)
    if (id < 0):
        return None
    else:
        w = acr_qos__qos_await_loop(sched, id, 25, acr_qos__qos_deadline(timeout_ms))
        rep: AcrQos__QosReply[R] | None = tail(w)
        if (not (rep is None)):
            return acr_qos__qos_reply_val(rep)
        elif al_eq(head(w), sym(":dead")):
            return None
        else:
            return acr_qos__qos_call_abandon(sched, id)

# Add count workers dedicated to lane (:high, :normal, :low, or :any for general workers);
# returns the total worker count, or -1 when the scheduler is gone or stopping.
# !caps: (!io !actors)
def acr_qos__qos_spawn_lane[A, R](sched: Pid[AcrQos__QosCmd[A, R]], lane: str, count: int) -> int:
    me: Pid[AcrQos__QosReply[R]] = self()
    ref = acr_qos__qos_fresh_ref()
    send(sched, AcrQos__QosAddLane(ref, lane, count, me))
    rep = acr_qos__qos_ctl_wait(sched, ref, 25)
    if (rep is None):
        return -1
    else:
        match rep:
            case AcrQos__QosLaneAck(_, c):
                return c
            case _:
                return -1

# Move a still-queued task to another lane, dispatching it at once if an eligible worker is idle;
# t when it was found queued and the target lane had room.
# !caps: (!io !actors)
def acr_qos__qos_set_priority[A, R](sched: Pid[AcrQos__QosCmd[A, R]], id: int, lane: str) -> bool:
    me: Pid[AcrQos__QosReply[R]] = self()
    ref = acr_qos__qos_fresh_ref()
    send(sched, AcrQos__QosSetPrio(ref, id, lane, me))
    rep = acr_qos__qos_ctl_wait(sched, ref, 25)
    if (rep is None):
        return None
    else:
        match rep:
            case AcrQos__QosPrioAck(_, f):
                return f
            case _:
                return None

# Dispatcher telemetry snapshot (an empty map when the scheduler is gone).
# !caps: (!io !actors)
def acr_qos__qos_stats[A, R](sched: Pid[AcrQos__QosCmd[A, R]]) -> AcrQos__QosStats:
    me: Pid[AcrQos__QosReply[R]] = self()
    ref = acr_qos__qos_fresh_ref()
    send(sched, AcrQos__QosStatsReq(ref, me))
    rep = acr_qos__qos_ctl_wait(sched, ref, 25)
    if (rep is None):
        return {}
    else:
        match rep:
            case AcrQos__QosStatsAck(_, s):
                return s
            case _:
                return {}

# Stop the dispatcher: queued tasks and tasks of killed workers get QosFailed (each task's terminal
# outcome is sent at most once), submits that raced the stop are rejected, and the ack waits for
# every worker's exit. t when all workers were confirmed dead within 5 s; nil otherwise or when the
# scheduler was already gone.
# !caps: (!io !actors)
def acr_qos__qos_sched_stop[A, R](sched: Pid[AcrQos__QosCmd[A, R]]) -> bool:
    me: Pid[AcrQos__QosReply[R]] = self()
    ref = acr_qos__qos_fresh_ref()
    send(sched, AcrQos__QosSchedStop(ref, me))
    rep = acr_qos__qos_ctl_wait(sched, ref, 25)
    if (rep is None):
        return None
    else:
        match rep:
            case AcrQos__QosStopAck(_, c):
                return c
            case _:
                return None

# Usage reports sent by a metered actor to its guard: absolute used and peak bytes after every change
# (releases included), so the guard's final view is exact; over marks a refused overrun.
@dataclass(frozen=True)
class AcrQos__QosUsage:
    used: int
    peak: int
    over: bool

AcrQos__QosGuardMsg = AcrQos__QosUsage

# Supervisor notice delivered exactly once when a quota-guarded actor terminates (reason :normal,
# :error, :heap_quota_exceeded, :guard_down when its guard died first and the actor was killed, or
# :unknown when only a liveness probe saw it die), with its final used and peak bytes and its quota.
@dataclass(frozen=True)
class AcrQos__QosDown:
    id: str
    reason: str
    used: int
    peak: int
    quota: int

AcrQos__QosNotice = AcrQos__QosDown

# Guard-to-notifier messages: the usage shadow after each report, then the final notice fields.
@dataclass(frozen=True)
class AcrQos__QosShadow:
    used: int
    peak: int

@dataclass(frozen=True)
class AcrQos__QosFinal:
    reason: str
    used: int
    peak: int

AcrQos__QosNotifyMsg = AcrQos__QosShadow | AcrQos__QosFinal

# Allocation meter threaded through a quota-guarded actor: charges are checked against the quota
# (invariant 0 <= used <= quota) and every change is reported to the guard.
@dataclass(frozen=True)
class AcrQos__QosMeter:
    guard: Pid[AcrQos__QosGuardMsg]
    quota: int
    used: int
    peak: int
    charges: int

# Start-up handoff from a freshly spawned quota-guarded actor to its creator.
@dataclass(frozen=True)
class AcrQos__QosHandoffMsg(Generic[M]):
    ref: int
    worker: Pid[M]
    guard: Pid[AcrQos__QosGuardMsg]

AcrQos__QosHandoff = AcrQos__QosHandoffMsg[M]

# Handle of a quota-guarded actor: id, the actor (typed by its own protocol), and its guard.
@dataclass(frozen=True)
class AcrQos__QosHandle(Generic[M]):
    id: str
    worker: Pid[M]
    guard: Pid[AcrQos__QosGuardMsg]

# Largest fixnum, the saturation point of usage telemetry.
# local
def acr_qos__qos_fix_max() -> int:
    return 1152921504606846975

# Largest of three byte counts.
# local
def acr_qos__qos_max3(a: int, b: int, c: int) -> int:
    ab = (a if (a > b) else b)
    if (ab > c):
        return ab
    else:
        return c

# Send a usage report, retrying up to tries more times (1 ms apart) while the send raises (a full guard
# mailbox); a raised send failure never escapes. t once the runtime took the report.
# local
# !caps: (!actors !try)
def acr_qos__qos_report(g: Pid[AcrQos__QosGuardMsg], used: int, peak: int, over: bool, tries: int) -> bool:
    if al_truthy(acr_qos__qos_send(g, AcrQos__QosUsage(used, peak, over))):
        return True
    elif (tries <= 0):
        return None
    else:
        __xar_msg = recv_timeout(1)  # recv-match
        if __xar_msg is None:
            True
        else:
            pass
        return acr_qos__qos_report(g, used, peak, over, al_wrap((tries - 1)))

# Charge bytes (>= 0) against the meter. The fit test compares against the remaining capacity
# before adding, so no charge (even 2^60-1) can wrap the meter. Crossing the quota delivers the
# overrun to the guard (retrying while its mailbox is full), which kills the actor even if it
# catches the raised "heap_quota_exceeded". Every accepted charge is reported. The guard's death is
# enforced by its link to the actor (and, for an actor that traps exits, the hidden notifier's
# untrappable kill), not by charges. A negative charge raises "qos: negative byte count".
# !caps: (!actors !try)
def acr_qos__qos_charge(m: AcrQos__QosMeter, bytes: int) -> AcrQos__QosMeter:
    used0 = acr_qos__qosmeter_used(m)
    room = al_wrap((acr_qos__qosmeter_quota(m) - used0))
    if (bytes < 0):
        raise RuntimeError("qos: negative byte count")
    elif (bytes > room):
        sat = (
            acr_qos__qos_fix_max()
            if (bytes > al_wrap((acr_qos__qos_fix_max() - used0)))
            else al_wrap((used0 + bytes))
        )
        acr_qos__qos_report(acr_qos__qosmeter_guard(m), sat, sat, True, 5000)
        raise RuntimeError("heap_quota_exceeded")
    else:
        used = al_wrap((used0 + bytes))
        peak = (used if (used > acr_qos__qosmeter_peak(m)) else acr_qos__qosmeter_peak(m))
        if (bytes > 0):
            acr_qos__qos_report(acr_qos__qosmeter_guard(m), used, peak, None, 0)
        return acr_qos__make_qosmeter(
            acr_qos__qosmeter_guard(m),
            acr_qos__qosmeter_quota(m),
            used,
            peak,
            al_wrap((acr_qos__qosmeter_charges(m) + 1))
        )

# Return bytes (>= 0) the actor no longer retains to the meter (usage never drops below 0) and report
# the new usage; a negative count raises "qos: negative byte count", matching qos-charge.
# !caps: (!actors !try)
def acr_qos__qos_release(m: AcrQos__QosMeter, bytes: int) -> AcrQos__QosMeter:
    if (bytes < 0):
        raise RuntimeError("qos: negative byte count")
    else:
        used = (0 if (bytes > acr_qos__qosmeter_used(m)) else al_wrap((acr_qos__qosmeter_used(m) - bytes)))
        if (used < acr_qos__qosmeter_used(m)):
            acr_qos__qos_report(acr_qos__qosmeter_guard(m), used, acr_qos__qosmeter_peak(m), None, 0)
        return acr_qos__make_qosmeter(
            acr_qos__qosmeter_guard(m),
            acr_qos__qosmeter_quota(m),
            used,
            acr_qos__qosmeter_peak(m),
            acr_qos__qosmeter_charges(m)
        )

# True when charging bytes more would still fit the quota (nil for a negative count, matching
# qos-charge); overflow-free because it compares against the remaining capacity.
def acr_qos__qos_check_quota(m: AcrQos__QosMeter, bytes: int) -> bool:
    return (
        al_bool((bytes >= 0)) and
        al_bool((bytes <= al_wrap((acr_qos__qosmeter_quota(m) - acr_qos__qosmeter_used(m)))))
    )

# Meter telemetry: "used", "peak", "quota", "remaining", "charges".
def acr_qos__qos_quota_stats(m: AcrQos__QosMeter) -> dict[str, int]:
    return map_put(map_put(map_put(map_put(map_put({}, "used", acr_qos__qosmeter_used(m)), "peak", acr_qos__qosmeter_peak(m)), "quota", acr_qos__qosmeter_quota(m)), "remaining", al_wrap((acr_qos__qosmeter_quota(m) - acr_qos__qosmeter_used(m)))), "charges", acr_qos__qosmeter_charges(m))

# Map a local exit reason onto the notice reason vocabulary.
# local
def acr_qos__qos_down_reason(why: str, over: bool) -> str:
    if al_truthy(over):
        return sym(":heap_quota_exceeded")
    elif al_eq(why, sym("normal")):
        return sym(":normal")
    else:
        return sym(":error")

# Fold reports already queued behind the actor's exit, then hand the final notice to the notifier,
# which delivers it, so the notice still goes out exactly once if this guard dies right after.
# local
# !caps: (!actors !try)
def acr_qos__qos_guard_final[M](w: Pid[M], quota: int, nt: Pid[AcrQos__QosNotifyMsg], used: int, peak: int, over: bool, why: str) -> str:
    __xar_msg = recv_timeout(0)  # recv-match
    if __xar_msg is None:
        acr_qos__qos_send(nt, AcrQos__QosFinal((sym(":heap_quota_exceeded") if al_truthy(over) else why), used, peak))
        return sym("done")
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrQos__QosUsage(u, p, o):
                return acr_qos__qos_guard_final(w, quota, nt, u, acr_qos__qos_max3(peak, p, u), (over if al_truthy(over) else (o if al_truthy(o) else al_bool((u > quota)))), why)

# Guard watchdog loop: trapping the exit of the actor it is linked to, it tracks reported usage
# (mirroring it to the notifier), kills the actor on overrun, and finalizes once it exits. A
# liveness probe after 5 s of silence covers an exit notice the runtime dropped on a full mailbox.
# local
# !caps: (!io !actors !try)
def acr_qos__qos_guard_loop[M](w: Pid[M], quota: int, nt: Pid[AcrQos__QosNotifyMsg], used: int, peak: int, over: bool) -> str:
    __xar_msg = recv_timeout(5000)  # recv-match
    if __xar_msg is None:
        if al_truthy(acr_qos__qos_alive_p(w)):
            return acr_qos__qos_guard_loop(w, quota, nt, used, peak, over)
        else:
            return acr_qos__qos_guard_final(w, quota, nt, used, peak, over, sym(":unknown"))
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrQos__QosUsage(u, p, o):
                now_over = (over if al_truthy(over) else (o if al_truthy(o) else al_bool((u > quota))))
                pk = acr_qos__qos_max3(peak, p, u)
                if (al_truthy(now_over) and (not al_truthy(over))):
                    sup.exit_actor(w, sym("kill"))
                acr_qos__qos_send(nt, AcrQos__QosShadow(u, pk))
                return acr_qos__qos_guard_loop(w, quota, nt, u, pk, now_over)
            case [_xa_m0, p, why] if (_xa_m0 == sym("exit") and (al_truthy(pidp(p)) and al_equal(p, w))):
                return acr_qos__qos_guard_final(w, quota, nt, used, peak, over, acr_qos__qos_down_reason((why if symbolp(why) else sym("error")), None))
            case _:
                return acr_qos__qos_guard_loop(w, quota, nt, used, peak, over)

# Hidden notifier loop (its pid is never handed out): it sends the single QosDown, either the guard's
# final notice or, when the guard dies first, :guard_down with the last usage shadow after killing
# the guarded actor, which could otherwise keep running without a quota.
# local
# !caps: (!actors !try)
def acr_qos__qos_notify_loop[M](id: str, w: Pid[M], g: Pid[AcrQos__QosGuardMsg], quota: int, sup_pid: Pid[AcrQos__QosNotice], used: int, peak: int, w_dead: bool) -> str:
    __xar_msg = recv()  # recv-match
    match __xar_msg:
        case AcrQos__QosShadow(u, p):
            return acr_qos__qos_notify_loop(id, w, g, quota, sup_pid, u, p, w_dead)
        case AcrQos__QosFinal(why, u, p):
            acr_qos__qos_send(sup_pid, AcrQos__QosDown(id, why, u, p, quota))
            return sym("done")
        case [_xa_m0, q, _] if (_xa_m0 == sym("down") and (al_truthy(pidp(q)) and al_equal(q, w))):
            return acr_qos__qos_notify_loop(id, w, g, quota, sup_pid, used, peak, True)
        case [_xa_m0, q, _] if (_xa_m0 == sym("exit") and (al_truthy(pidp(q)) and al_equal(q, g))):
            sup.exit_actor(w, sym("kill"))
            if al_truthy(w_dead):
                True
            else:
                __xar_msg_2 = recv_timeout(5000)  # recv-match
                if __xar_msg_2 is None:
                    True
                else:
                    __xar_m = __xar_msg_2[1]
                    match __xar_m:
                        case [_xa_m1, q2, _] if (_xa_m1 == sym("down") and (al_truthy(pidp(q2)) and al_equal(q2, w))):
                            True
            acr_qos__qos_send(sup_pid, AcrQos__QosDown(id, sym(":guard_down"), used, peak, quota))
            return sym("guard-down")
        case _:
            return acr_qos__qos_notify_loop(id, w, g, quota, sup_pid, used, peak, w_dead)

# Guard entry: trap exits and link the actor (so killing the guard also kills the actor), start the
# hidden notifier, then release the actor's start gate.
# local
# !caps: (!io !actors !try)
def acr_qos__qos_guard_start[M](id: str, w: Pid[M], gate: Pid[AcrQos__QosGuardMsg], quota: int, sup_pid: Pid[AcrQos__QosNotice]) -> str:
    sup.trap_exit(True)
    sup.link(w)
    g: Pid[AcrQos__QosGuardMsg] = self()
    nt: Pid[AcrQos__QosNotifyMsg] = spawn(
        (lambda : (sup.trap_exit(True), sup.link(g), monitor(w), acr_qos__qos_notify_loop(id, w, g, quota, sup_pid, 0, 0, None))[-1]),
        None
    )
    acr_qos__qos_send(gate, AcrQos__QosUsage(0, 0, None))
    return acr_qos__qos_guard_loop(w, quota, nt, 0, 0, None)

# Spawn body under a heap quota (bytes; <= 0 uses ALIEN_ACR_HEAP_QUOTA_KB when rt-qos is enabled,
# else 64 MiB). A guard actor linked to the body kills it when it charges past its quota, and sup-pid
# receives (QosDown id :heap_quota_exceeded used peak quota) while siblings keep running. Normal and
# crashed exits are reported as :normal and :error; killing the guard kills the body (:guard_down).
# !caps: (!io !fs-ro !actors !try !e)
def acr_qos__qos_spawn_quota[M, R](sup_pid: Pid[AcrQos__QosNotice], id: str, quota: int, body: Callable[[AcrQos__QosMeter], R]) -> AcrQos__QosHandle[M]:
    qkb = (0 if (quota > 0) else acr_qos__qosconfig_heap_quota_kb(acr_qos__qos_config()))
    q = (quota if (quota > 0) else (al_wrap((qkb * 1024)) if (qkb > 0) else 67108864))
    ref = acr_qos__qos_fresh_ref()
    me: Pid[AcrQos__QosHandoff[M]] = self()
    w0: Pid[M] = spawn(
        (lambda : (
            lambda wg:
                (
                    lambda wm:
                        (
                            lambda g:
                                ((
                                    lambda __xar_msg:
                                        (
                                            raise_err("qos-spawn-quota: guard failed to start")
                                            if (__xar_msg is None)
                                            else (lambda __xar_m: (True if isinstance(__xar_m, AcrQos__QosUsage) else None))(__xar_msg[1])
                                        )
                                )(recv_timeout(10000)), send(me, AcrQos__QosHandoffMsg(ref, wm, g)), body(acr_qos__make_qosmeter(g, q, 0, 0, 0)))[-1]
                        )(spawn((lambda : acr_qos__qos_guard_start(id, wm, wg, q, sup_pid)), None))
                )(self())
        )(self())),
        None
    )
    __xar_msg = recv_timeout(10000)  # recv-match
    if __xar_msg is None:
        raise RuntimeError("qos-spawn-quota: actor failed to start")
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrQos__QosHandoffMsg(r2, w, g) if (al_num_eq(r2, ref) and al_equal(w, w0)):
                return acr_qos__make_qoshandle(id, w, g)

# Outcome of a send attempt.
@dataclass(frozen=True)
class AcrQos__QosAccepted:
    depth: int

@dataclass(frozen=True)
class AcrQos__QosFull:
    depth: int

@dataclass(frozen=True)
class AcrQos__QosTimedOut:
    pass

@dataclass(frozen=True)
class AcrQos__QosDeadConsumer:
    pass

@dataclass(frozen=True)
class AcrQos__QosClosed:
    pass

AcrQos__QosSendResult = AcrQos__QosAccepted | AcrQos__QosFull | AcrQos__QosTimedOut | AcrQos__QosDeadConsumer | AcrQos__QosClosed

# Outcome of a receive attempt (QosRecvDenied: another actor is the bound consumer).
@dataclass(frozen=True)
class AcrQos__QosGot(Generic[V]):
    val: V

@dataclass(frozen=True)
class AcrQos__QosEmpty(Generic[V]):
    pass

@dataclass(frozen=True)
class AcrQos__QosRecvTimedOut(Generic[V]):
    pass

@dataclass(frozen=True)
class AcrQos__QosRecvClosed(Generic[V]):
    pass

@dataclass(frozen=True)
class AcrQos__QosRecvDenied(Generic[V]):
    pass

AcrQos__QosRecvResult = AcrQos__QosGot[V] | AcrQos__QosEmpty[V] | AcrQos__QosRecvTimedOut[V] | AcrQos__QosRecvClosed[V] | AcrQos__QosRecvDenied[V]

# Channel telemetry: "depth", "max_depth", "high", "low", "backpressure" (0/1), "blocked",
# "waiting" (0/1), "sent", "received", "full", "timeouts", "bp_episodes", "dead_wakes", "dropped",
# "pruned", "denied", "bind_rejected", "dead", "closed".
type AcrQos__QosChanStats = dict[str, int]

# Replies sent by a channel broker (QosRCancelAck canceled=nil means the decision was sent first).
# QosRGot hands over an item at the same nesting depth its QosPut carried it, so any value a producer
# could send can be delivered; QosRItem carries the other receive outcomes.
@dataclass(frozen=True)
class AcrQos__QosRSent(Generic[V]):
    ref: int
    res: AcrQos__QosSendResult

@dataclass(frozen=True)
class AcrQos__QosRGot(Generic[V]):
    ref: int
    val: V

@dataclass(frozen=True)
class AcrQos__QosRCancelAck(Generic[V]):
    ref: int
    canceled: bool

@dataclass(frozen=True)
class AcrQos__QosRItem(Generic[V]):
    ref: int
    res: AcrQos__QosRecvResult[V]

@dataclass(frozen=True)
class AcrQos__QosRStats(Generic[V]):
    ref: int
    stats: AcrQos__QosChanStats

@dataclass(frozen=True)
class AcrQos__QosRBind(Generic[V]):
    ref: int
    ok: bool

@dataclass(frozen=True)
class AcrQos__QosRAck(Generic[V]):
    ref: int

AcrQos__QosChanReply = AcrQos__QosRSent[V] | AcrQos__QosRGot[V] | AcrQos__QosRCancelAck[V] | AcrQos__QosRItem[V] | AcrQos__QosRStats[V] | AcrQos__QosRBind[V] | AcrQos__QosRAck[V]

# Commands accepted by a channel broker. Requests and cancels are matched on (ref, reply-to).
@dataclass(frozen=True)
class AcrQos__QosPut(Generic[V]):
    ref: int
    val: V
    block: bool
    reply_to: Pid[AcrQos__QosChanReply[V]]

@dataclass(frozen=True)
class AcrQos__QosPutCancel(Generic[V]):
    ref: int
    reply_to: Pid[AcrQos__QosChanReply[V]]

@dataclass(frozen=True)
class AcrQos__QosTake(Generic[V]):
    ref: int
    block: bool
    reply_to: Pid[AcrQos__QosChanReply[V]]

@dataclass(frozen=True)
class AcrQos__QosTakeCancel(Generic[V]):
    ref: int
    reply_to: Pid[AcrQos__QosChanReply[V]]

@dataclass(frozen=True)
class AcrQos__QosBind(Generic[V]):
    ref: int
    consumer: Pid[AcrQos__QosChanReply[V]]

@dataclass(frozen=True)
class AcrQos__QosCStats(Generic[V]):
    ref: int
    reply_to: Pid[AcrQos__QosChanReply[V]]

@dataclass(frozen=True)
class AcrQos__QosCClose(Generic[V]):
    ref: int
    reply_to: Pid[AcrQos__QosChanReply[V]]

@dataclass(frozen=True)
class AcrQos__QosWatchDown(Generic[V]):
    who: Pid[AcrQos__QosChanReply[V]]

AcrQos__QosChanCmd = AcrQos__QosPut[V] | AcrQos__QosPutCancel[V] | AcrQos__QosTake[V] | AcrQos__QosTakeCancel[V] | AcrQos__QosBind[V] | AcrQos__QosCStats[V] | AcrQos__QosCClose[V] | AcrQos__QosWatchDown[V]

# Commands for a channel's death watcher (reference-counted links to parked producers and the consumer).
@dataclass(frozen=True)
class AcrQos__QosWatch(Generic[V]):
    who: Pid[AcrQos__QosChanReply[V]]

@dataclass(frozen=True)
class AcrQos__QosUnwatch(Generic[V]):
    who: Pid[AcrQos__QosChanReply[V]]

AcrQos__QosWatchCmd = AcrQos__QosWatch[V] | AcrQos__QosUnwatch[V]

# A blocked producer waiting for the depth to fall to the low watermark.
@dataclass(frozen=True)
class AcrQos__QosParked(Generic[V]):
    ref: int
    val: V
    reply_to: Pid[AcrQos__QosChanReply[V]]

# The bound consumer's blocked take.
@dataclass(frozen=True)
class AcrQos__QosWaiter(Generic[V]):
    ref: int
    reply_to: Pid[AcrQos__QosChanReply[V]]

# Broker state: item FIFO, watermarks, hysteresis flag, parked producers (two-list FIFO), the
# consumer's blocked take, the bound consumer, the death watcher, terminal flags, and counters.
@dataclass(frozen=True)
class AcrQos__QosChanSt(Generic[V]):
    front: list[V]
    back: list[V]
    depth: int
    high: int
    low: int
    bp: bool
    pfront: list[AcrQos__QosParked[V]]
    pback: list[AcrQos__QosParked[V]]
    npark: int
    waiter: AcrQos__QosWaiter[V] | None
    consumer: Pid[AcrQos__QosChanReply[V]] | None
    watcher: Pid[AcrQos__QosWatchCmd[V]]
    dead: bool
    closed: bool
    ctr: dict[str, int]

# Replace the item FIFO and depth, tracking the depth high-water mark.
# local
def acr_qos__qos_cs_items[V](st: AcrQos__QosChanSt[V], front: list[V], back: list[V], depth: int) -> AcrQos__QosChanSt[V]:
    return acr_qos__make_qoschanst(
        front,
        back,
        depth,
        acr_qos__qoschanst_high(st),
        acr_qos__qoschanst_low(st),
        acr_qos__qoschanst_bp(st),
        acr_qos__qoschanst_pfront(st),
        acr_qos__qoschanst_pback(st),
        acr_qos__qoschanst_npark(st),
        acr_qos__qoschanst_waiter(st),
        acr_qos__qoschanst_consumer(st),
        acr_qos__qoschanst_watcher(st),
        acr_qos__qoschanst_dead(st),
        acr_qos__qoschanst_closed(st),
        acr_qos__qos_raise(acr_qos__qoschanst_ctr(st), "max_depth", depth)
    )

# Replace the back-pressure flag and counters.
# local
def acr_qos__qos_cs_flow[V](st: AcrQos__QosChanSt[V], bp: bool, ctr: dict[str, int]) -> AcrQos__QosChanSt[V]:
    return acr_qos__make_qoschanst(
        acr_qos__qoschanst_front(st),
        acr_qos__qoschanst_back(st),
        acr_qos__qoschanst_depth(st),
        acr_qos__qoschanst_high(st),
        acr_qos__qoschanst_low(st),
        bp,
        acr_qos__qoschanst_pfront(st),
        acr_qos__qoschanst_pback(st),
        acr_qos__qoschanst_npark(st),
        acr_qos__qoschanst_waiter(st),
        acr_qos__qoschanst_consumer(st),
        acr_qos__qoschanst_watcher(st),
        acr_qos__qoschanst_dead(st),
        acr_qos__qoschanst_closed(st),
        ctr
    )

# Replace the parked-producer FIFO.
# local
def acr_qos__qos_cs_park[V](st: AcrQos__QosChanSt[V], pf: list[AcrQos__QosParked[V]], pb: list[AcrQos__QosParked[V]], n: int) -> AcrQos__QosChanSt[V]:
    return acr_qos__make_qoschanst(
        acr_qos__qoschanst_front(st),
        acr_qos__qoschanst_back(st),
        acr_qos__qoschanst_depth(st),
        acr_qos__qoschanst_high(st),
        acr_qos__qoschanst_low(st),
        acr_qos__qoschanst_bp(st),
        pf,
        pb,
        n,
        acr_qos__qoschanst_waiter(st),
        acr_qos__qoschanst_consumer(st),
        acr_qos__qoschanst_watcher(st),
        acr_qos__qoschanst_dead(st),
        acr_qos__qoschanst_closed(st),
        acr_qos__qoschanst_ctr(st)
    )

# Replace the consumer's blocked take.
# local
def acr_qos__qos_cs_wait[V](st: AcrQos__QosChanSt[V], w: AcrQos__QosWaiter[V] | None) -> AcrQos__QosChanSt[V]:
    return acr_qos__make_qoschanst(
        acr_qos__qoschanst_front(st),
        acr_qos__qoschanst_back(st),
        acr_qos__qoschanst_depth(st),
        acr_qos__qoschanst_high(st),
        acr_qos__qoschanst_low(st),
        acr_qos__qoschanst_bp(st),
        acr_qos__qoschanst_pfront(st),
        acr_qos__qoschanst_pback(st),
        acr_qos__qoschanst_npark(st),
        w,
        acr_qos__qoschanst_consumer(st),
        acr_qos__qoschanst_watcher(st),
        acr_qos__qoschanst_dead(st),
        acr_qos__qoschanst_closed(st),
        acr_qos__qoschanst_ctr(st)
    )

# Replace the bound consumer and terminal flags.
# local
def acr_qos__qos_cs_term[V](st: AcrQos__QosChanSt[V], consumer: Pid[AcrQos__QosChanReply[V]] | None, dead: bool, closed: bool) -> AcrQos__QosChanSt[V]:
    return acr_qos__make_qoschanst(
        acr_qos__qoschanst_front(st),
        acr_qos__qoschanst_back(st),
        acr_qos__qoschanst_depth(st),
        acr_qos__qoschanst_high(st),
        acr_qos__qoschanst_low(st),
        acr_qos__qoschanst_bp(st),
        acr_qos__qoschanst_pfront(st),
        acr_qos__qoschanst_pback(st),
        acr_qos__qoschanst_npark(st),
        acr_qos__qoschanst_waiter(st),
        consumer,
        acr_qos__qoschanst_watcher(st),
        dead,
        closed,
        acr_qos__qoschanst_ctr(st)
    )

# Bump one broker counter by delta.
# local
def acr_qos__qos_cs_bump[V](st: AcrQos__QosChanSt[V], k: str, delta: int) -> AcrQos__QosChanSt[V]:
    return acr_qos__qos_cs_flow(st, acr_qos__qoschanst_bp(st), acr_qos__qos_bump(acr_qos__qoschanst_ctr(st), k, delta))

# All parked producers in FIFO order.
# local
def acr_qos__qos_cs_parked[V](st: AcrQos__QosChanSt[V]) -> list[AcrQos__QosParked[V]]:
    return append(acr_qos__qoschanst_pfront(st), reverse(acr_qos__qoschanst_pback(st)))

# Append one item, engaging back-pressure when the depth reaches the high watermark.
# local
def acr_qos__qos_cs_enqueue[V](st: AcrQos__QosChanSt[V], x: V) -> AcrQos__QosChanSt[V]:
    d = al_wrap((acr_qos__qoschanst_depth(st) + 1))
    st1 = acr_qos__qos_cs_items(st, acr_qos__qoschanst_front(st), cons(x, acr_qos__qoschanst_back(st)), d)
    engage = (
        al_bool((not al_truthy(acr_qos__qoschanst_bp(st1)))) and
        al_bool((d >= acr_qos__qoschanst_high(st1)))
    )
    return acr_qos__qos_cs_flow(st1, al_or(acr_qos__qoschanst_bp(st1), lambda: engage), acr_qos__qos_bump((
        acr_qos__qos_bump(acr_qos__qoschanst_ctr(st1), "bp_episodes", 1)
        if al_truthy(engage)
        else acr_qos__qoschanst_ctr(st1)
    ), "sent", 1))

# Deliver x straight to the consumer's blocked take, or enqueue it (also when that delivery fails,
# so an accepted item is never lost).
# local
# !caps: (!actors !try)
def acr_qos__qos_cs_offer[V](st: AcrQos__QosChanSt[V], x: V) -> AcrQos__QosChanSt[V]:
    w = acr_qos__qoschanst_waiter(st)
    if (w is None):
        return acr_qos__qos_cs_enqueue(st, x)
    elif al_truthy(acr_qos__qos_send(acr_qos__qoswaiter_reply_to(w), AcrQos__QosRGot(acr_qos__qoswaiter_ref(w), x))):
        return acr_qos__qos_cs_bump(acr_qos__qos_cs_bump(acr_qos__qos_cs_wait(st, None), "sent", 1), "received", 1)
    else:
        return acr_qos__qos_cs_enqueue(acr_qos__qos_cs_wait(st, None), x)

# Admit parked producers in FIFO order while back-pressure is released, releasing their watch.
# local
# !caps: (!actors !try)
def acr_qos__qos_cs_admit[V](st: AcrQos__QosChanSt[V]) -> AcrQos__QosChanSt[V]:
    pf0 = acr_qos__qoschanst_pfront(st)
    pf = (reverse(acr_qos__qoschanst_pback(st)) if (pf0 is None) else pf0)
    pb = (None if (pf0 is None) else acr_qos__qoschanst_pback(st))
    if ((pf is None) or al_truthy(acr_qos__qoschanst_bp(st))):
        return st
    else:
        p = head(pf)
        st1 = acr_qos__qos_cs_offer(acr_qos__qos_cs_park(st, tail(pf), pb, al_wrap((acr_qos__qoschanst_npark(st) - 1))), acr_qos__qosparked_val(p))
        acr_qos__qos_send(acr_qos__qosparked_reply_to(p), AcrQos__QosRSent(acr_qos__qosparked_ref(p), AcrQos__QosAccepted(acr_qos__qoschanst_depth(st1))))
        acr_qos__qos_send(acr_qos__qoschanst_watcher(st), AcrQos__QosUnwatch(acr_qos__qosparked_reply_to(p)))
        return acr_qos__qos_cs_admit(st1)

# Persist a normalized item FIFO, so a non-empty FIFO always has a non-empty front to peek.
# local
def acr_qos__qos_cs_norm[V](st: AcrQos__QosChanSt[V]) -> AcrQos__QosChanSt[V]:
    if ((acr_qos__qoschanst_front(st) is None) and (not (acr_qos__qoschanst_back(st) is None))):
        return acr_qos__qos_cs_items(st, reverse(acr_qos__qoschanst_back(st)), None, acr_qos__qoschanst_depth(st))
    else:
        return st

# Pop the oldest item as (pair (list item) state), with an empty list when the FIFO is empty (so a
# nil payload is never mistaken for emptiness), releasing back-pressure at the low watermark.
# local
# !caps: (!actors !try)
def acr_qos__qos_cs_pop[V](st: AcrQos__QosChanSt[V]) -> tuple[list[V], AcrQos__QosChanSt[V]]:
    front0 = acr_qos__qoschanst_front(st)
    front = (reverse(acr_qos__qoschanst_back(st)) if (front0 is None) else front0)
    back = (None if (front0 is None) else acr_qos__qoschanst_back(st))
    if (front is None):
        return cons(None, st)
    else:
        d = al_wrap((acr_qos__qoschanst_depth(st) - 1))
        st1 = acr_qos__qos_cs_items(st, tail(front), back, d)
        release = (al_bool((d <= acr_qos__qoschanst_low(st1))) if al_truthy(acr_qos__qoschanst_bp(st1)) else None)
        st2 = acr_qos__qos_cs_flow(st1, (al_bool((not al_truthy(release))) if al_truthy(acr_qos__qoschanst_bp(st1)) else None), acr_qos__qos_bump(acr_qos__qoschanst_ctr(st1), "received", 1))
        return cons([head(front)], (acr_qos__qos_cs_admit(st2) if al_truthy(release) else st2))

# Wake every parked producer with res and release its watch, returning how many were woken.
# local
# !caps: (!actors !try)
def acr_qos__qos_wake_parked[V](ps: list[AcrQos__QosParked[V]], res: AcrQos__QosSendResult, watcher: Pid[AcrQos__QosWatchCmd[V]], n: int) -> int:
    if (ps is None):
        return n
    else:
        acr_qos__qos_send(acr_qos__qosparked_reply_to(head(ps)), AcrQos__QosRSent(acr_qos__qosparked_ref(head(ps)), res))
        acr_qos__qos_send(watcher, AcrQos__QosUnwatch(acr_qos__qosparked_reply_to(head(ps))))
        return acr_qos__qos_wake_parked(tail(ps), res, watcher, al_wrap((n + 1)))

# Wake the consumer's blocked take, if any, with res.
# local
# !caps: (!actors !try)
def acr_qos__qos_wake_waiter[V](w: AcrQos__QosWaiter[V] | None, res: AcrQos__QosRecvResult[V]) -> bool:
    if (w is None):
        return None
    else:
        acr_qos__qos_send(acr_qos__qoswaiter_reply_to(w), AcrQos__QosRItem(acr_qos__qoswaiter_ref(w), res))
        return True

# Remove the parked producer matching (ref, from), returning (pair found new-list).
# local
def acr_qos__qos_unpark[V](ps: list[AcrQos__QosParked[V]], ref: int, from_: Pid[AcrQos__QosChanReply[V]], pre: list[AcrQos__QosParked[V]]) -> tuple[bool, list[AcrQos__QosParked[V]]]:
    if (ps is None):
        return cons(None, reverse(pre))
    elif (al_num_eq(acr_qos__qosparked_ref(head(ps)), ref) and
        al_equal(acr_qos__qosparked_reply_to(head(ps)), from_)):
        return cons(True, append(reverse(pre), tail(ps)))
    else:
        return acr_qos__qos_unpark(tail(ps), ref, from_, cons(head(ps), pre))

# Drop every parked producer owned by a dead actor, returning (pair dropped-count kept-list).
# local
def acr_qos__qos_prune[V](ps: list[AcrQos__QosParked[V]], who: Pid[AcrQos__QosChanReply[V]], n: int, acc: list[AcrQos__QosParked[V]]) -> tuple[int, list[AcrQos__QosParked[V]]]:
    if (ps is None):
        return cons(n, reverse(acc))
    elif al_equal(acr_qos__qosparked_reply_to(head(ps)), who):
        return acr_qos__qos_prune(tail(ps), who, al_wrap((n + 1)), acc)
    else:
        return acr_qos__qos_prune(tail(ps), who, n, cons(head(ps), acc))

# Bind c as the consumer and watch it so its death wakes blocked producers.
# local
# !caps: (!actors !try)
def acr_qos__qos_cs_bind[V](st: AcrQos__QosChanSt[V], c: Pid[AcrQos__QosChanReply[V]]) -> AcrQos__QosChanSt[V]:
    acr_qos__qos_send(acr_qos__qoschanst_watcher(st), AcrQos__QosWatch(c))
    return acr_qos__qos_cs_term(st, c, acr_qos__qoschanst_dead(st), acr_qos__qoschanst_closed(st))

# Telemetry snapshot of a broker.
# local
def acr_qos__qos_cs_snapshot[V](st: AcrQos__QosChanSt[V]) -> AcrQos__QosChanStats:
    return map_put(map_put(map_put(map_put(map_put(map_put(map_put(map_put(acr_qos__qoschanst_ctr(st), "depth", acr_qos__qoschanst_depth(st)), "high", acr_qos__qoschanst_high(st)), "low", acr_qos__qoschanst_low(st)), "backpressure", (1 if al_truthy(acr_qos__qoschanst_bp(st)) else 0)), "blocked", acr_qos__qoschanst_npark(st)), "waiting", (0 if (acr_qos__qoschanst_waiter(st) is None) else 1)), "dead", (1 if al_truthy(acr_qos__qoschanst_dead(st)) else 0)), "closed", (1 if al_truthy(acr_qos__qoschanst_closed(st)) else 0))

# Answer one put request according to the channel state; a blocking put that must wait is parked
# and its producer watched, so a producer that dies while parked is pruned.
# local
# !caps: (!actors !try)
def acr_qos__qos_cs_put[V](st: AcrQos__QosChanSt[V], ref: int, x: V, block: bool, from_: Pid[AcrQos__QosChanReply[V]]) -> AcrQos__QosChanSt[V]:
    if al_truthy(acr_qos__qoschanst_closed(st)):
        acr_qos__qos_send(from_, AcrQos__QosRSent(ref, AcrQos__QosClosed()))
        return st
    elif al_truthy(acr_qos__qoschanst_dead(st)):
        acr_qos__qos_send(from_, AcrQos__QosRSent(ref, AcrQos__QosDeadConsumer()))
        return st
    elif (not al_truthy(acr_qos__qoschanst_bp(st))):
        st1 = acr_qos__qos_cs_offer(st, x)
        acr_qos__qos_send(from_, AcrQos__QosRSent(ref, AcrQos__QosAccepted(acr_qos__qoschanst_depth(st1))))
        return st1
    elif al_truthy(block):
        acr_qos__qos_send(acr_qos__qoschanst_watcher(st), AcrQos__QosWatch(from_))
        return acr_qos__qos_cs_park(st, acr_qos__qoschanst_pfront(st), cons(acr_qos__make_qosparked(ref, x, from_), acr_qos__qoschanst_pback(st)), al_wrap((acr_qos__qoschanst_npark(st) + 1)))
    else:
        acr_qos__qos_send(from_, AcrQos__QosRSent(ref, AcrQos__QosFull(acr_qos__qoschanst_depth(st))))
        return acr_qos__qos_cs_bump(st, "full", 1)

# Answer one take request. Only the bound consumer may take (the first taker binds when nobody
# is bound); others get QosRecvDenied. A dead or closed-and-empty channel answers QosRecvClosed.
# The oldest item is removed only once its delivery succeeded, so a failed send never loses it.
# local
# !caps: (!actors !try)
def acr_qos__qos_cs_take[V](st0: AcrQos__QosChanSt[V], ref: int, block: bool, from_: Pid[AcrQos__QosChanReply[V]]) -> AcrQos__QosChanSt[V]:
    c = acr_qos__qoschanst_consumer(st0)
    if al_truthy(acr_qos__qoschanst_dead(st0)):
        acr_qos__qos_send(from_, AcrQos__QosRItem(ref, AcrQos__QosRecvClosed()))
        return st0
    elif ((not (c is None)) and (not al_equal(c, from_))):
        acr_qos__qos_send(from_, AcrQos__QosRItem(ref, AcrQos__QosRecvDenied()))
        return acr_qos__qos_cs_bump(st0, "denied", 1)
    else:
        st = acr_qos__qos_cs_norm((
            acr_qos__qos_cs_bind(st0, from_)
            if ((c is None) and (not al_truthy(acr_qos__qoschanst_closed(st0))))
            else st0
        ))
        front = acr_qos__qoschanst_front(st)
        if (not (front is None)):
            if al_truthy(acr_qos__qos_send(from_, AcrQos__QosRGot(ref, head(front)))):
                return tail(acr_qos__qos_cs_pop(st))
            else:
                return st
        elif al_truthy(acr_qos__qoschanst_closed(st)):
            acr_qos__qos_send(from_, AcrQos__QosRItem(ref, AcrQos__QosRecvClosed()))
            return st
        elif al_truthy(block):
            return acr_qos__qos_cs_wait(st, acr_qos__make_qoswaiter(ref, from_))
        else:
            acr_qos__qos_send(from_, AcrQos__QosRItem(ref, AcrQos__QosEmpty()))
            return st

# React to a watched actor's death: the consumer's death drops queued items and wakes parked
# producers with QosDeadConsumer; a dead producer's parked puts are pruned.
# local
# !caps: (!actors !try)
def acr_qos__qos_cs_down[V](st: AcrQos__QosChanSt[V], who: Pid[AcrQos__QosChanReply[V]]) -> AcrQos__QosChanSt[V]:
    c = acr_qos__qoschanst_consumer(st)
    if ((not (c is None)) and al_equal(c, who) and (not al_truthy(acr_qos__qoschanst_dead(st)))):
        n = acr_qos__qos_wake_parked(acr_qos__qos_cs_parked(st), AcrQos__QosDeadConsumer(), acr_qos__qoschanst_watcher(st), 0)
        ctr = acr_qos__qos_bump(acr_qos__qos_bump(acr_qos__qoschanst_ctr(st), "dead_wakes", n), "dropped", acr_qos__qoschanst_depth(st))
        st1 = acr_qos__qos_cs_wait(acr_qos__qos_cs_park(acr_qos__qos_cs_items(st, None, None, 0), None, None, 0), None)
        return acr_qos__qos_cs_term(acr_qos__qos_cs_flow(st1, None, ctr), c, True, acr_qos__qoschanst_closed(st1))
    else:
        pr = acr_qos__qos_prune(acr_qos__qos_cs_parked(st), who, 0, None)
        if al_num_eq(head(pr), 0):
            return st
        else:
            return acr_qos__qos_cs_bump(acr_qos__qos_cs_park(st, tail(pr), None, al_wrap((acr_qos__qoschanst_npark(st) - head(pr)))), "pruned", head(pr))

# Close: wake parked producers with QosClosed and a blocked take with QosRecvClosed; queued items
# stay receivable and the broker exits once the FIFO is empty.
# local
# !caps: (!actors !try)
def acr_qos__qos_cs_close[V](st: AcrQos__QosChanSt[V]) -> AcrQos__QosChanSt[V]:
    acr_qos__qos_wake_parked(acr_qos__qos_cs_parked(st), AcrQos__QosClosed(), acr_qos__qoschanst_watcher(st), 0)
    acr_qos__qos_wake_waiter(acr_qos__qoschanst_waiter(st), AcrQos__QosRecvClosed())
    return acr_qos__qos_cs_term(acr_qos__qos_cs_wait(acr_qos__qos_cs_park(st, None, None, 0), None), acr_qos__qoschanst_consumer(st), acr_qos__qoschanst_dead(st), True)

# Continue the broker loop, or exit (terminating the actor and, through its link, the watcher)
# once the channel is closed and drained.
# local
# !caps: (!actors !try)
def acr_qos__qos_chan_next[V](st: AcrQos__QosChanSt[V]) -> str:
    if (al_truthy(acr_qos__qoschanst_closed(st)) and al_num_eq(acr_qos__qoschanst_depth(st), 0)):
        return sym("closed")
    else:
        return acr_qos__qos_chan_loop(st)

# Broker recv-match TCO loop.
# local
# !caps: (!actors !try)
def acr_qos__qos_chan_loop[V](st: AcrQos__QosChanSt[V]) -> str:
    __xar_msg = recv()  # recv-match
    match __xar_msg:
        case AcrQos__QosPut(ref, x, block, from_):
            return acr_qos__qos_chan_next(acr_qos__qos_cs_put(st, ref, x, block, from_))
        case AcrQos__QosPutCancel(ref, from_):
            hit = acr_qos__qos_unpark(acr_qos__qos_cs_parked(st), ref, from_, None)
            acr_qos__qos_send(from_, AcrQos__QosRCancelAck(ref, head(hit)))
            if al_truthy(head(hit)):
                acr_qos__qos_send(acr_qos__qoschanst_watcher(st), AcrQos__QosUnwatch(from_))
                return acr_qos__qos_chan_next(acr_qos__qos_cs_bump(acr_qos__qos_cs_park(st, tail(hit), None, al_wrap((acr_qos__qoschanst_npark(st) - 1))), "timeouts", 1))
            else:
                return acr_qos__qos_chan_next(st)
        case AcrQos__QosTake(ref, block, from_):
            return acr_qos__qos_chan_next(acr_qos__qos_cs_take(st, ref, block, from_))
        case AcrQos__QosTakeCancel(ref, from_):
            w = acr_qos__qoschanst_waiter(st)
            hit = (
                al_bool((not (w is None))) and
                (
                    al_bool(al_num_eq(acr_qos__qoswaiter_ref(w), ref)) and
                    al_equal(acr_qos__qoswaiter_reply_to(w), from_)
                )
            )
            acr_qos__qos_send(from_, AcrQos__QosRCancelAck(ref, hit))
            return acr_qos__qos_chan_next((acr_qos__qos_cs_bump(acr_qos__qos_cs_wait(st, None), "timeouts", 1) if al_truthy(hit) else st))
        case AcrQos__QosBind(ref, c):
            cur = acr_qos__qoschanst_consumer(st)
            if (al_truthy(acr_qos__qoschanst_dead(st)) or al_truthy(acr_qos__qoschanst_closed(st))):
                acr_qos__qos_send(c, AcrQos__QosRBind(ref, None))
                return acr_qos__qos_chan_next(st)
            elif (cur is None):
                acr_qos__qos_send(c, AcrQos__QosRBind(ref, True))
                return acr_qos__qos_chan_next(acr_qos__qos_cs_bind(st, c))
            elif al_equal(cur, c):
                acr_qos__qos_send(c, AcrQos__QosRBind(ref, True))
                return acr_qos__qos_chan_next(st)
            else:
                acr_qos__qos_send(c, AcrQos__QosRBind(ref, None))
                return acr_qos__qos_chan_next(acr_qos__qos_cs_bump(st, "bind_rejected", 1))
        case AcrQos__QosCStats(ref, from_):
            acr_qos__qos_send(from_, AcrQos__QosRStats(ref, acr_qos__qos_cs_snapshot(st)))
            return acr_qos__qos_chan_next(st)
        case AcrQos__QosCClose(ref, from_):
            st1 = acr_qos__qos_cs_close(st)
            acr_qos__qos_send(from_, AcrQos__QosRAck(ref))
            return acr_qos__qos_chan_next(st1)
        case AcrQos__QosWatchDown(who):
            return acr_qos__qos_chan_next(acr_qos__qos_cs_down(st, who))
        case _:
            return acr_qos__qos_chan_next(st)

# Unlink every watched actor.
# local
# !caps: !actors
def acr_qos__qos_unlink_all[V](ps: list[Pid[AcrQos__QosChanReply[V]]]) -> bool:
    if (ps is None):
        return True
    else:
        sup.unlink(head(ps))
        return acr_qos__qos_unlink_all(tail(ps))

# Death watcher loop: reference-counted trapped links to the consumer and parked producers report
# each death to the broker; when the broker exits the watcher unlinks everyone and exits, so a
# closed channel leaves no actor, link, or monitor behind.
# local
# !caps: (!actors !try)
def acr_qos__qos_watch_loop[V](broker: Pid[AcrQos__QosChanCmd[V]], cnt: dict[Pid[AcrQos__QosChanReply[V]], int]) -> str:
    __xar_msg = recv()  # recv-match
    match __xar_msg:
        case AcrQos__QosWatch(p):
            c = al_map_get_or(cnt, p, 0)
            if al_num_eq(c, 0):
                sup.link(p)
            return acr_qos__qos_watch_loop(broker, map_put(cnt, p, al_wrap((c + 1))))
        case AcrQos__QosUnwatch(p):
            c = al_map_get_or(cnt, p, 0)
            if (c <= 0):
                return acr_qos__qos_watch_loop(broker, cnt)
            elif al_num_eq(c, 1):
                sup.unlink(p)
                return acr_qos__qos_watch_loop(broker, map_del(cnt, p))
            else:
                return acr_qos__qos_watch_loop(broker, map_put(cnt, p, al_wrap((c - 1))))
        case [_xa_m0, q, _] if (_xa_m0 == sym("exit") and al_truthy(pidp(q))):
            if al_equal(q, broker):
                acr_qos__qos_unlink_all(map_keys(cnt))
                return sym("done")
            elif (q in cnt):
                acr_qos__qos_send(broker, AcrQos__QosWatchDown(q))
                return acr_qos__qos_watch_loop(broker, map_del(cnt, q))
            else:
                return acr_qos__qos_watch_loop(broker, cnt)
        case _:
            return acr_qos__qos_watch_loop(broker, cnt)

# Watcher entry: trap exits and link the broker (a broker that already exited reports noproc).
# local
# !caps: (!actors !try)
def acr_qos__qos_watch_start[V](broker: Pid[AcrQos__QosChanCmd[V]]) -> str:
    sup.trap_exit(True)
    sup.link(broker)
    return acr_qos__qos_watch_loop(broker, {})

# Create a bounded channel: back-pressure engages when depth reaches high (<= 0 uses
# ALIEN_ACR_MBOX_WATERMARK under rt-qos, else 1024) and releases at low (clamped below high).
# !caps: (!fs-ro !actors !try)
def acr_qos__qos_chan_new[V](high: int, low: int) -> Pid[AcrQos__QosChanCmd[V]]:
    wm = (0 if (high > 0) else acr_qos__qosconfig_mbox_watermark(acr_qos__qos_config()))
    h = (high if (high > 0) else (wm if (wm > 0) else 1024))
    l = (0 if (low < 0) else (al_wrap((h - 1)) if (low >= h) else low))
    return spawn(
        (lambda : (
            lambda me:
                (
                    lambda w:
                        acr_qos__qos_chan_loop(acr_qos__make_qoschanst(None, None, 0, h, l, None, None, None, 0, None, None, w, None, None, {}))
                )(spawn((lambda : acr_qos__qos_watch_start(me)), None))
        )(self())),
        None
    )

# Take an already-queued broker reply for ref without waiting: (pair :ok reply) or (pair :dead nil).
# local
# !caps: !actors
def acr_qos__qos_cw_drain[V](ref: int) -> tuple[str, AcrQos__QosChanReply[V] | None]:
    __xar_msg = recv_timeout(0)  # recv-match
    if __xar_msg is None:
        return cons(sym(":dead"), None)
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrQos__QosRSent(r2, x) if al_num_eq(r2, ref):
                return cons(sym(":ok"), AcrQos__QosRSent(r2, x))
            case AcrQos__QosRGot(r2, x) if al_num_eq(r2, ref):
                return cons(sym(":ok"), AcrQos__QosRGot(r2, x))
            case AcrQos__QosRCancelAck(r2, x) if al_num_eq(r2, ref):
                return cons(sym(":ok"), AcrQos__QosRCancelAck(r2, x))
            case AcrQos__QosRItem(r2, x) if al_num_eq(r2, ref):
                return cons(sym(":ok"), AcrQos__QosRItem(r2, x))
            case AcrQos__QosRStats(r2, x) if al_num_eq(r2, ref):
                return cons(sym(":ok"), AcrQos__QosRStats(r2, x))
            case AcrQos__QosRBind(r2, x) if al_num_eq(r2, ref):
                return cons(sym(":ok"), AcrQos__QosRBind(r2, x))
            case AcrQos__QosRAck(r2) if al_num_eq(r2, ref):
                return cons(sym(":ok"), AcrQos__QosRAck(r2))

# Wait for the broker's next reply to ref until deadline-ns (< 0: no deadline), probing broker
# liveness after each quiet slice; the wait rounds the remaining time up, so a sub-millisecond rest
# never spins. Returns (pair :ok reply), (pair :timeout nil) only while the broker is alive, or (pair
# :dead nil) once it is gone with nothing queued (a dead broker can admit nothing further).
# local
# !caps: (!io !actors)
def acr_qos__qos_cw_wait[V](ch: Pid[AcrQos__QosChanCmd[V]], ref: int, slice: int, deadline: int) -> tuple[str, AcrQos__QosChanReply[V] | None]:
    __xar_msg = recv_timeout(acr_qos__qos_slice_wait(slice, deadline))  # recv-match
    if __xar_msg is None:
        if ((deadline >= 0) and (sys_time_ns() >= deadline)):
            if al_truthy(acr_qos__qos_alive_p(ch)):
                return cons(sym(":timeout"), None)
            else:
                return acr_qos__qos_cw_drain(ref)
        elif al_truthy(acr_qos__qos_alive_p(ch)):
            return acr_qos__qos_cw_wait(ch, ref, acr_qos__qos_next_slice(slice), deadline)
        else:
            return acr_qos__qos_cw_drain(ref)
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrQos__QosRSent(r2, x) if al_num_eq(r2, ref):
                return cons(sym(":ok"), AcrQos__QosRSent(r2, x))
            case AcrQos__QosRGot(r2, x) if al_num_eq(r2, ref):
                return cons(sym(":ok"), AcrQos__QosRGot(r2, x))
            case AcrQos__QosRCancelAck(r2, x) if al_num_eq(r2, ref):
                return cons(sym(":ok"), AcrQos__QosRCancelAck(r2, x))
            case AcrQos__QosRItem(r2, x) if al_num_eq(r2, ref):
                return cons(sym(":ok"), AcrQos__QosRItem(r2, x))
            case AcrQos__QosRStats(r2, x) if al_num_eq(r2, ref):
                return cons(sym(":ok"), AcrQos__QosRStats(r2, x))
            case AcrQos__QosRBind(r2, x) if al_num_eq(r2, ref):
                return cons(sym(":ok"), AcrQos__QosRBind(r2, x))
            case AcrQos__QosRAck(r2) if al_num_eq(r2, ref):
                return cons(sym(":ok"), AcrQos__QosRAck(r2))

# Absolute deadline timeout-ms from now (clamped against i64 overflow), or -1 to wait without one.
# local
# !caps: !io
def acr_qos__qos_deadline(timeout_ms: int) -> int:
    if (timeout_ms < 0):
        return -1
    else:
        return al_wrap((sys_time_ns() + al_wrap((acr_qos__qos_bounded_ms(timeout_ms) * 1000000))))

# Send result carried by a reply, or QosClosed for anything else.
# local
def acr_qos__qos_sent_of[V](rep: AcrQos__QosChanReply[V] | None) -> AcrQos__QosSendResult:
    if (rep is None):
        return AcrQos__QosClosed()
    else:
        match rep:
            case AcrQos__QosRSent(_, x):
                return x
            case _:
                return AcrQos__QosClosed()

# Receive result carried by a reply, or QosRecvClosed for anything else.
# local
def acr_qos__qos_item_of[V](rep: AcrQos__QosChanReply[V] | None) -> AcrQos__QosRecvResult[V]:
    if (rep is None):
        return AcrQos__QosRecvClosed()
    else:
        match rep:
            case AcrQos__QosRGot(_, x):
                return AcrQos__QosGot(x)
            case AcrQos__QosRItem(_, x):
                return x
            case _:
                return AcrQos__QosRecvClosed()

# Settle a canceled put: wait for the broker's cancel ack (and the decision, which the broker sends
# first when it already admitted or failed the put). Returns that decision, QosTimedOut only when
# the broker confirmed the put was withdrawn, or QosClosed when it died before deciding, so a
# timed-out value is never admitted behind the caller's back.
# local
# !caps: (!io !actors)
def acr_qos__qos_send_settle[V](ch: Pid[AcrQos__QosChanCmd[V]], ref: int, got: AcrQos__QosSendResult | None, acked: bool) -> AcrQos__QosSendResult:
    w = acr_qos__qos_cw_wait(ch, ref, 25, -1)
    rep = tail(w)
    if ((not al_eq(head(w), sym(":ok"))) or (rep is None)):
        if (got is None):
            return AcrQos__QosClosed()
        else:
            return got
    else:
        match rep:
            case AcrQos__QosRSent(_, x):
                if al_truthy(acked):
                    return x
                else:
                    return acr_qos__qos_send_settle(ch, ref, x, None)
            case AcrQos__QosRCancelAck(_, canceled):
                if al_truthy(canceled):
                    return AcrQos__QosTimedOut()
                elif (not (got is None)):
                    return got
                else:
                    return acr_qos__qos_send_settle(ch, ref, None, True)
            case _:
                return acr_qos__qos_send_settle(ch, ref, got, acked)

# Settle a canceled take, like qos-send-settle: an item the broker handed over before the cancel
# is returned, never silently consumed.
# local
# !caps: (!io !actors)
def acr_qos__qos_recv_settle[V](ch: Pid[AcrQos__QosChanCmd[V]], ref: int, got: AcrQos__QosRecvResult[V] | None, acked: bool) -> AcrQos__QosRecvResult[V]:
    w = acr_qos__qos_cw_wait(ch, ref, 25, -1)
    rep = tail(w)
    if ((not al_eq(head(w), sym(":ok"))) or (rep is None)):
        if (got is None):
            return AcrQos__QosRecvClosed()
        else:
            return got
    else:
        match rep:
            case AcrQos__QosRGot(_, x):
                if al_truthy(acked):
                    return AcrQos__QosGot(x)
                else:
                    return acr_qos__qos_recv_settle(ch, ref, AcrQos__QosGot(x), None)
            case AcrQos__QosRItem(_, x):
                if al_truthy(acked):
                    return x
                else:
                    return acr_qos__qos_recv_settle(ch, ref, x, None)
            case AcrQos__QosRCancelAck(_, canceled):
                if al_truthy(canceled):
                    return AcrQos__QosRecvTimedOut()
                elif (not (got is None)):
                    return got
                else:
                    return acr_qos__qos_recv_settle(ch, ref, None, True)
            case _:
                return acr_qos__qos_recv_settle(ch, ref, got, acked)

# Bind the calling actor as the channel's only consumer (its death wakes blocked producers with
# QosDeadConsumer); t once the broker accepted, nil when another consumer is bound, the channel
# is closed or dead, or the broker is gone.
# !caps: (!io !actors)
def acr_qos__qos_chan_bind[V](ch: Pid[AcrQos__QosChanCmd[V]]) -> bool:
    me: Pid[AcrQos__QosChanReply[V]] = self()
    ref = acr_qos__qos_fresh_ref()
    send(ch, AcrQos__QosBind(ref, me))
    w = acr_qos__qos_cw_wait(ch, ref, 25, -1)
    rep = tail(w)
    if (rep is None):
        return None
    else:
        match rep:
            case AcrQos__QosRBind(_, ok):
                return ok
            case _:
                return None

# Non-blocking send: QosAccepted, QosFull while back-pressure is engaged, QosDeadConsumer, or
# QosClosed (also when the broker is gone); it never parks, so it needs no cancellation.
# !caps: (!io !actors)
def acr_qos__qos_try_send[V](ch: Pid[AcrQos__QosChanCmd[V]], x: V) -> AcrQos__QosSendResult:
    me: Pid[AcrQos__QosChanReply[V]] = self()
    ref = acr_qos__qos_fresh_ref()
    send(ch, AcrQos__QosPut(ref, x, None, me))
    return acr_qos__qos_sent_of(tail(acr_qos__qos_cw_wait(ch, ref, 25, -1)))

# Blocking send honoring back-pressure: waits (up to timeout-ms; < 0 waits forever) until the depth
# falls to the low watermark, waking immediately with QosDeadConsumer or QosClosed. QosTimedOut
# means the broker withdrew the value; a put admitted while the timeout raced reports QosAccepted.
# !caps: (!io !actors)
def acr_qos__qos_send_backpressure[V](ch: Pid[AcrQos__QosChanCmd[V]], x: V, timeout_ms: int) -> AcrQos__QosSendResult:
    me: Pid[AcrQos__QosChanReply[V]] = self()
    ref = acr_qos__qos_fresh_ref()
    send(ch, AcrQos__QosPut(ref, x, True, me))
    w = acr_qos__qos_cw_wait(ch, ref, 25, acr_qos__qos_deadline(timeout_ms))
    if al_eq(head(w), sym(":timeout")):
        send(ch, AcrQos__QosPutCancel(ref, me))
        return acr_qos__qos_send_settle(ch, ref, None, None)
    else:
        return acr_qos__qos_sent_of(tail(w))

# Receive the oldest item: timeout-ms 0 polls (QosEmpty), < 0 waits forever, otherwise waits up to
# timeout-ms (QosRecvTimedOut, only once the broker withdrew the take). The first receiver becomes
# the bound consumer; other actors get QosRecvDenied. A gone broker yields QosRecvClosed.
# !caps: (!io !actors)
def acr_qos__qos_recv[V](ch: Pid[AcrQos__QosChanCmd[V]], timeout_ms: int) -> AcrQos__QosRecvResult[V]:
    me: Pid[AcrQos__QosChanReply[V]] = self()
    ref = acr_qos__qos_fresh_ref()
    send(ch, AcrQos__QosTake(ref, al_bool((not al_num_eq(timeout_ms, 0))), me))
    w = acr_qos__qos_cw_wait(ch, ref, 25, (acr_qos__qos_deadline(timeout_ms) if (timeout_ms > 0) else -1))
    if al_eq(head(w), sym(":timeout")):
        send(ch, AcrQos__QosTakeCancel(ref, me))
        return acr_qos__qos_recv_settle(ch, ref, None, None)
    else:
        return acr_qos__qos_item_of(tail(w))

# Channel telemetry snapshot (an empty map when the broker is gone).
# !caps: (!io !actors)
def acr_qos__qos_chan_stats[V](ch: Pid[AcrQos__QosChanCmd[V]]) -> AcrQos__QosChanStats:
    me: Pid[AcrQos__QosChanReply[V]] = self()
    ref = acr_qos__qos_fresh_ref()
    send(ch, AcrQos__QosCStats(ref, me))
    rep = tail(acr_qos__qos_cw_wait(ch, ref, 25, -1))
    if (rep is None):
        return {}
    else:
        match rep:
            case AcrQos__QosRStats(_, s):
                return s
            case _:
                return {}

# Close the channel: blocked producers get QosClosed, a blocked take QosRecvClosed, later sends
# fail, queued items stay receivable, and the broker (with its watcher) exits once drained.
# t once closed (including when the broker was already gone).
# !caps: (!io !actors)
def acr_qos__qos_chan_close[V](ch: Pid[AcrQos__QosChanCmd[V]]) -> bool:
    me: Pid[AcrQos__QosChanReply[V]] = self()
    ref = acr_qos__qos_fresh_ref()
    send(ch, AcrQos__QosCClose(ref, me))
    acr_qos__qos_cw_wait(ch, ref, 25, -1)
    return True

