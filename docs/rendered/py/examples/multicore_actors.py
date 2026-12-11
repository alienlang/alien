# [Alien pure view (python) | 10 fns, 1 structs | 8 effectful]
# effects: spawn=3
from __future__ import annotations
from dataclasses import dataclass
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))

# Integer identifier assigned to each spawned Fibonacci worker actor.
type WorkerId = int

# Summary tuple carrying echoed byte count, sample byte, string, and SIMD vectors.
type EchoTuple = tuple[int, int, str, list[float], list[int]]

# Summary tuple carrying worker count, worker total, and combined total with future result.
type WorkerSummary = tuple[int, int, int]

# Summary tuple carrying echoed byte count, pointer-identity flags, and SIMD vector sums.
type ZeroCopySummary = tuple[int, bool, bool, int, int]

# Top-level result tuple returned by demo combining worker and zero-copy summaries.
type ActorDemoResult = tuple[str, WorkerSummary, ZeroCopySummary]

# Message protocol ADT exchanged between the demo parent and worker/echo actors.
@dataclass(frozen=True)
class WorkResult:
    id: WorkerId
    val: int

@dataclass(frozen=True)
class BinBatch:
    buf: str
    f32s: list[float]
    u8s: list[int]

@dataclass(frozen=True)
class EchoReply:
    nbytes: int
    b0: int
    buf: str
    f32s: list[float]
    u8s: list[int]

ActorMsg = WorkResult | BinBatch | EchoReply

# Parent mailbox protocol: ActorMsg replies plus the raw binary the demo self-sends to promote SHARED_BIN.
type ParentMsg = ActorMsg | str

# Handle to the demo parent actor, which accepts ParentMsg.
type ParentPid = Pid[ParentMsg]

# Handle to a spawned worker or echo actor, which accepts the ActorMsg protocol.
type WorkerPid = Pid[ActorMsg]

# Ordered list of spawned worker actor PIDs.
type WorkerPids = list[WorkerPid]

# Pure 0-tag compute helpers
# Tail-recursive Fibonacci accumulator run concurrently across OS-thread worker actors.
# local
def fib(n: int, a: int, b: int) -> int:
    if (n <= 0):
        return a
    else:
        return fib((n - 1), b, (a + b))

# Repeatedly self-concatenates a string k times to construct the 1 MiB zero-copy binary payload.
# local
def dbl_str(s: str, k: int) -> str:
    if (k <= 0):
        return s
    else:
        return dbl_str((s + s), (k - 1))

# Actor shell functions (!actors)
# Launches a typed (future i64) computing fib(n) concurrently alongside actor workers.
# local
# !caps: !actors
def spawn_fib_future(n: int) -> Future[int]:
    return future(fib(n, 0, 1))

# Forces a nullable future via flow-sensitive futurep narrowing, returning 0 when absent.
# local
# !caps: !actors
def await_opt_future(f: Future[int] | None) -> int:
    if al_truthy(futurep(f)):
        return force(f)
    else:
        return 0

# Actor entry point that computes fib(n) on its own thread and sends WorkResult to parent.
# local
# !caps: !actors
def worker(parent: ParentPid, id: WorkerId, n: int) -> str:
    send(parent, WorkResult(id, fib(n, 0, 1)))
    return sym("sent")

# Spawns one Fibonacci worker actor per worker id and returns their collected pids.
# local
# !caps: !actors
def spawn_fib_workers(parent: ParentPid, ids: list[WorkerId], n: int, acc: WorkerPids) -> WorkerPids:
    if (ids is None):
        return reverse(acc)
    else:
        return spawn_fib_workers(parent, tail(ids), n, cons(spawn(worker, [parent, head(ids), n]), acc))

# Selectively receives k positive-id WorkResult messages into a sum, erroring on a 5-second timeout.
# local
# !caps: !actors
def collect_results(k: int, acc: int) -> int:
    if (k <= 0):
        return acc
    else:
        __xar_msg = recv_timeout(5000)  # recv-match
        if __xar_msg is None:
            raise RuntimeError("Timed out waiting for actor worker result")
        else:
            __xar_m = __xar_msg[1]
            match __xar_m:
                case WorkResult(id, val) if (id > 0):
                    return collect_results((k - 1), (acc + val))

# Receives a BinBatch and echoes its byte length, first byte, and handles back without copying buffers.
# local
# !caps: !actors
def echo_bin(parent: ParentPid) -> str:
    __xar_msg = recv_timeout(5000)  # recv-match
    if __xar_msg is None:
        raise RuntimeError("Timed out waiting for BinBatch")
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case BinBatch(b, fv, uv):
                send(parent, EchoReply(al_len(b), al_at(b, 0), b, fv, uv))
                return sym("echoed")

# Awaits a non-empty EchoReply (5-second timeout) and unpacks its fields into a typed EchoTuple.
# local
# !caps: !actors
def recv_echo() -> EchoTuple:
    __xar_msg = recv_timeout(5000)  # recv-match
    if __xar_msg is None:
        raise RuntimeError("Timed out waiting for EchoReply")
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case EchoReply(nb, b0, buf, fv, uv) if (nb > 0):
                return [nb, b0, buf, fv, uv]

# Runs 4 parallel Fibonacci workers plus a typed (future i64) and a 2-actor zero-copy 1 MiB SHARED_BIN + SIMD check.
# !caps: !actors
def demo() -> ActorDemoResult:
    me: ParentPid = self()
    fut_fib: Future[int] = spawn_fib_future(30)
    _workers = spawn_fib_workers(me, [1, 2, 3, 4], 30, None)
    total = collect_results(4, 0)
    fut_val = await_opt_future(fut_fib)
    combine = (lambda a, b: (a + b))
    grand_total = combine(total, fut_val)
    big = dbl_str("ALIEN001", 17)
    _p_2 = send(me, big)
    sb = recv()
    fv = list([f64(1), f64(2), f64(3), f64(4)])
    uv = list([65, 76, 73, 69, 78])
    w1: WorkerPid = spawn(echo_bin, [me])
    w2: WorkerPid = spawn(echo_bin, [me])
    send(w1, BinBatch(sb, fv, uv))
    send(w2, BinBatch(sb, fv, uv))
    r1 = recv_echo()
    r2 = recv_echo()
    b1 = al_at(r1, 2)
    b2 = al_at(r2, 2)
    fv1 = al_at(r1, 3)
    uv1 = al_at(r1, 4)
    return [
        sym("actors-ok"),
        [4, total, grand_total],
        [al_at(r1, 0), al_eq(sb, b1), al_eq(b1, b2), f64_to_int(sum(fv1)), sum(uv1)]
    ]

