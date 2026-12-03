# [Alien pure view (python) | 8 fns, 1 structs | 6 effectful]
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
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)

# Integer identifier assigned to each spawned Fibonacci worker actor.
type WorkerId = int

# Ordered list of spawned worker actor PIDs.
type WorkerPids = list[Pid]

# Summary tuple carrying echoed byte count, sample byte, string, and SIMD vectors.
type EchoTuple = list[Any]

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
# Actor entry point that computes fib(n) on its own thread and sends WorkResult to parent.
# local
# !caps: !actors
def worker(parent: Pid, id: WorkerId, n: int):
    return send(parent, WorkResult(id, fib(n, 0, 1)))

# Spawns one Fibonacci worker actor per worker id and returns their collected pids.
# local
# !caps: !actors
def spawn_fib_workers(parent: Pid, ids: list[WorkerId], n: int, acc: WorkerPids) -> WorkerPids:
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
def echo_bin(parent: Pid):
    __xar_msg = recv_timeout(5000)  # recv-match
    if __xar_msg is None:
        raise RuntimeError("Timed out waiting for BinBatch")
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case BinBatch(b, fv, uv):
                return send(parent, EchoReply(al_len(b), al_at(b, 0), b, fv, uv))

# Awaits a non-empty EchoReply (5-second timeout) and unpacks its fields for identity and sum checks.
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

# Runs 4 parallel Fibonacci workers and a 2-actor zero-copy 1 MiB SHARED_BIN + SIMD fan-out check.
# !caps: !actors
def demo():
    me = self()
    _workers = spawn_fib_workers(me, [1, 2, 3, 4], 30, None)
    total = collect_results(4, 0)
    big = dbl_str("ALIEN001", 17)
    _p = send(me, big)
    sb = recv()
    fv = list([f64(1), f64(2), f64(3), f64(4)])
    uv = list([65, 76, 73, 69, 78])
    w1 = spawn(echo_bin, [me])
    w2 = spawn(echo_bin, [me])
    send(w1, BinBatch(sb, fv, uv))
    send(w2, BinBatch(sb, fv, uv))
    r1 = recv_echo()
    r2 = recv_echo()
    b1 = nth(2, r1)
    b2 = nth(2, r2)
    fv1 = nth(3, r1)
    uv1 = nth(4, r1)
    return [
        sym("actors-ok"),
        [sym("workers"), 4, sym("fib30x4"), total],
        [
            sym("zerocopy-bytes"),
            nth(0, r1),
            sym("ptr-eq-1"),
            al_eq(sb, b1),
            sym("ptr-eq-2"),
            al_eq(b1, b2),
            sym("f32-sum"),
            f64_to_int(sum(fv1)),
            sym("u8-sum"),
            sum(uv1)
        ]
    ]

