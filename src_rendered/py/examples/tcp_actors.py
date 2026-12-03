# [Alien pure view (python) | 6 fns, 1 structs | 4 effectful]
# effects: sys-exec=1, spawn=1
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
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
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
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_list_head_or(xs, d):  # head of list or default when empty
    if xs is None: return d
    if not isinstance(xs, (list, tuple)): raise TypeError("list-head-or: expected list")
    return d if len(xs) == 0 else xs[0]

# TCP port number used for local loopback actor node communication.
type Port = int

# Integer vector payload transmitted inside TCP actor request messages.
type PayloadVec = list[int]

# Message protocol ADT exchanged between the TCP server and client actor nodes.
@dataclass(frozen=True)
class TcpReq:
    n: Any
    values: PayloadVec

@dataclass(frozen=True)
class TcpOk:
    tag: str
    doubled: Any
    count: int

TcpMsg = TcpReq | TcpOk

# Pure 0-tag helpers
# Guards server handling by accepting only exact integers (rejecting f64) paired with a vector payload.
# local
def valid_tcp_req_p(n, vals) -> bool:
    return (numberp(n) and (al_bool((not f64p(n))) and vecp(vals)))

# Builds the TcpOk reply carrying twice the received integer and the vector's element count.
# local
def build_tcp_reply(n, vals: PayloadVec) -> TcpMsg:
    return TcpOk(sym("tcp-actors-ok"), (n * 2), al_len(vals))

# TCP / Actor shell functions
# Listens as node 1, validates one TcpReq within 2 seconds, connects to node 2, and replies with TcpOk.
# !caps: (!actors !net)
def run_server(server_port: Port, client_port: Port):
    node_listen(1, server_port)
    __xar_msg = recv_timeout(2000)  # recv-match
    if __xar_msg is None:
        raise RuntimeError("Actor server timed out")
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case TcpReq(n, vals) if al_truthy(valid_tcp_req_p(n, vals)):
                node_connect(2, "127.0.0.1", client_port)
                return send(make_pid(2, 1), build_tcp_reply(n, vals))
            case _:
                raise RuntimeError("Invalid actor request")

# Connects to node 1, sends a BigInt + vector TcpReq, and awaits the matching TcpOk within 2 seconds.
# !caps: (!actors !net)
def run_client(server_port: Port) -> list[Any]:
    node_connect(1, "127.0.0.1", server_port)
    send(make_pid(1, 1), TcpReq(1000000000000000000000000000000, [10, 20, 30, 40]))
    __xar_msg = recv_timeout(2000)  # recv-match
    if __xar_msg is None:
        raise RuntimeError("Actor client timed out")
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case TcpOk(tag, doubled, count) if al_eq(tag, sym("tcp-actors-ok")):
                return [tag, doubled, count]

# Background actor that re-execs this binary with --call run-server and forwards its exit tuple.
# !caps: (!actors !exec)
def spawn_server(parent: Pid, program: str, server_port: Port, client_port: Port):
    return send(
        parent,
        sys_exec(
            [program, "--call", "run-server", "--args", ("(" + str(server_port) + " " + str(client_port) + ")")],
            ""
        )
    )

# Picks a local port pair, listens as node 2, spawns the server process, and verifies the client round-trip.
# !caps: (!io !net !exec !actors)
def demo():
    now = sys_time_ns()
    server_port = (22000 + (al_div(now, 1000) % 10000))
    client_port = (server_port + 1)
    _ = node_listen(2, client_port)
    parent = self()
    program = al_list_head_or(sys_argv(), "")
    _worker = spawn(spawn_server, [parent, program, server_port, client_port])
    early_exit = (
        lambda __xar_msg:
            (
                None
                if (__xar_msg is None)
                else (
                    lambda __xar_m:
                        (
                            (lambda rc, _out, _err: raise_err(("Actor server exited early with code " + str(rc))))(head(__xar_m), head(tail(__xar_m)), head(tail(tail(__xar_m))))
                            if (is_pair(__xar_m) and True and (is_pair(tail(__xar_m)) and True and (is_pair(tail(tail(__xar_m))) and True and (tail(tail(tail(__xar_m))) is None))))
                            else None
                        )
                )(__xar_msg[1])
            )
    )(recv_timeout(200))
    result = (early_exit if al_truthy(early_exit) else run_client(server_port))
    server_rc = (
        lambda __xar_msg:
            (
                -1
                if (__xar_msg is None)
                else (
                    lambda __xar_m:
                        (
                            (lambda rc, _out, _err: rc)(head(__xar_m), head(tail(__xar_m)), head(tail(tail(__xar_m))))
                            if (is_pair(__xar_m) and True and (is_pair(tail(__xar_m)) and True and (is_pair(tail(tail(__xar_m))) and True and (tail(tail(tail(__xar_m))) is None))))
                            else None
                        )
                )(__xar_msg[1])
            )
    )(recv_timeout(2000))
    if (pairp(result) and al_eq(head(result), sym("tcp-actors-ok")) and al_num_eq(server_rc, 0)):
        return result
    else:
        raise RuntimeError("Actor exchange did not complete")

