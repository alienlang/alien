# [Alien pure view (python) | 9 fns, 1 structs | 7 effectful]
# effects: sys-exec=1, spawn=1
from __future__ import annotations
from dataclasses import dataclass
from typing import Annotated
from typing import Literal
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_str(x): return "nil" if x is None or x is False else ("t" if x is True else str(x))  # str: nil and t keep their Alien spelling, never None or True
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_div(a, b):  # integers: floored division; floats: IEEE 754 division; mixing int and float is an error
    if type(a) is int and type(b) is int: return a // b
    if type(a) is float and type(b) is float:
        if b == 0.0:
            if a == 0.0 or a != a: return float("nan")
            return float("-inf") if ((a < 0.0) != (str(b) == "-0.0")) else float("inf")
        return a / b
    raise TypeError("Cannot mix integer and float operands")
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_list_head_or(xs, d):  # head of list or default when empty
    if xs is None: return d
    if not isinstance(xs, (list, tuple)): raise TypeError("list-head-or: expected list")
    return d if len(xs) == 0 else xs[0]

# Valid TCP port number (1..65535) used for local loopback actor node communication.
type Port = Annotated[int, "refine p: (and (>= p 1) (<= p 65535))"]

# Closed singleton reply tag carried by verified TcpOk messages.
type TcpOkTag = Literal["tcp-actors-ok"]

# Integer vector payload transmitted inside TCP actor request messages.
type PayloadVec = list[int]

# Reply fields carry the doubled value as an exact `int`, which no 61-bit `i64` guard would admit.
type TcpReplyTuple = tuple[str, int, int]

# Demo result list of the TcpOk fields. `(or sym int)` closes the union only because `int` is exact at
# every width: the same union over `i64` would reject the BigInt this exchange carries.
type TcpReplyList = list[str | int]

# Message protocol ADT exchanged between the TCP server and client actor nodes.
# The n/doubled payloads are exact `int`: the wire carries arbitrary-precision integers that an
# i64 guard, and therefore any closed union over i64, would reject.
@dataclass(frozen=True)
class TcpReq:
    n: int
    values: PayloadVec

@dataclass(frozen=True)
class TcpOk:
    tag: TcpOkTag
    doubled: int
    count: int

TcpMsg = TcpReq | TcpOk

# Handle to a peer actor node speaking the TcpMsg protocol, making every send statically checked.
type TcpPid = Pid[TcpMsg]

# sys-exec reply list: the child exit code followed by its captured stdout and stderr.
type ExecResult = list[int | str]

# Handle to the actor collecting the launched server's ExecResult.
type ExecPid = Pid[ExecResult]

# Pure 0-tag helpers
# Builds the TcpOk reply carrying twice the received integer and the vector's element count.
# local
def build_tcp_reply(n: int, vals: PayloadVec) -> TcpMsg:
    return TcpOk(sym("tcp-actors-ok"), (n * 2), al_len(vals))

# Derives an adjacent (server-port, client-port) pair from a monotonic nanosecond timestamp.
# local
def choose_ports(now: int) -> tuple[Port, Port]:
    server_port = (22000 + (al_div(now, 1000) % 10000))
    return (server_port, (server_port + 1))

# TCP / Actor shell functions
# Listens as node 1, validates one TcpReq within 2 seconds, connects to node 2, and replies with TcpOk.
# The shape test is inline rather than a typed helper: a peer can put any value on the wire (field guards
# run at construction, not on receive), so a helper's `int` parameter guard would trap where this drops.
# !caps: (!actors !net)
def run_server(server_port: Port, client_port: Port) -> bool:
    node_listen(1, server_port)
    __xar_msg = recv_timeout(2000)  # recv-match
    if __xar_msg is None:
        raise RuntimeError("Actor server timed out")
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case TcpReq(n, vals) if (numberp(n) and (not f64p(n)) and vecp(vals)):
                node_connect(2, "127.0.0.1", client_port)
                peer: TcpPid = make_pid(2, 1)
                send(peer, build_tcp_reply(n, vals))
                return True
            case _:
                raise RuntimeError("Invalid actor request")

# Connects to node 1, sends a BigInt + vector TcpReq, and returns the verified TcpOk fields as a tuple.
# !caps: (!actors !net)
def run_client(server_port: Port) -> TcpReplyTuple:
    node_connect(1, "127.0.0.1", server_port)
    server: TcpPid = make_pid(1, 1)
    send(server, TcpReq(1000000000000000000000000000000, [10, 20, 30, 40]))
    __xar_msg = recv_timeout(2000)  # recv-match
    if __xar_msg is None:
        raise RuntimeError("Actor client timed out")
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case TcpOk(tag, doubled, count) if al_eq(tag, sym("tcp-actors-ok")):
                return [tag, doubled, count]

# Waits up to timeout-ms for the background server actor exit code, returning nil on timeout.
# local
# !caps: !actors
def await_server_exit(timeout_ms: int) -> int | None:
    __xar_msg = recv_timeout(timeout_ms)  # recv-match
    if __xar_msg is None:
        return None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case [rc, _out, _err]:
                return rc

# Invokes an effect-annotated client runner against server-port without requiring !dyn.
# local
# !caps: (!actors !net)
def call_client(f: Callable[[Port], TcpReplyTuple], server_port: Port) -> TcpReplyTuple:
    return f(server_port)

# Background actor that launches a server command and forwards its exit tuple.
# !caps: (!actors !exec)
def spawn_server(parent: ExecPid, argv: list[str], server_port: Port, client_port: Port) -> bool:
    send(
        parent,
        sys_exec(
            append(
                argv,
                ["--call", "run-server", "--args", ("(" + al_str(server_port) + " " + al_str(client_port) + ")")]
            ),
            ""
        )
    )
    return True

# Runs the loopback exchange with either a compiled server or an evaluator command prefix.
# !caps: (!io !net !exec !actors)
def demo_with_server(argv: list[str]) -> TcpReplyList:
    server_port, client_port = choose_ports(sys_time_ns())
    _ = node_listen(2, client_port)
    parent: ExecPid = self()
    _worker = spawn(spawn_server, [parent, argv, server_port, client_port])
    early_rc = await_server_exit(200)
    if (not (early_rc is None)):
        raise RuntimeError(("Actor server exited early with code " + al_str(early_rc)))
    else:
        reply = call_client((lambda p: run_client(p)), server_port)
        server_rc = await_server_exit(2000)
        if (al_eq(al_at(reply, 0), sym("tcp-actors-ok")) and
            (not (server_rc is None)) and
            al_num_eq(server_rc, 0)):
            return [al_at(reply, 0), al_at(reply, 1), al_at(reply, 2)]
        else:
            raise RuntimeError("Actor exchange did not complete")

# Re-executes the current native program as the server, preserving the default demo entry point.
# !caps: (!io !net !exec !actors)
def demo() -> TcpReplyList:
    return demo_with_server([al_list_head_or(sys_argv(), "")])

