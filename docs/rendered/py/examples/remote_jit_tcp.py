# [Alien pure view (python) | 19 fns, 1 structs | 12 effectful]
# effects: sys-exec=4, xa-jit-call=1, spawn=1
from __future__ import annotations
from dataclasses import dataclass
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
class AlienError(RuntimeError): pass
def raise_err(message): raise AlienError(message)
def al_str(x): return "nil" if x is None or x is False else ("t" if x is True else str(x))  # str: nil and t keep their Alien spelling, never None or True
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_int(x):  # int: integers unchanged, f64 truncated toward zero, strings parsed leniently (leading space/tab/CR/LF skipped; "12abc" -> 12, "abc" -> 0)
    if type(x) is int: return x
    if type(x) is float:
        if x != x or x == float("inf") or x == float("-inf"): raise ValueError("int of a non-finite float")
        return int(x)
    if type(x) is str:
        i, n = 0, len(x)
        while i < n and x[i] in " \t\n\r": i += 1
        j = i + 1 if i < n and x[i] in "+-" else i
        k = j
        while k < n and "0" <= x[k] <= "9": k += 1
        return int(x[i:k]) if k > j else 0
    raise TypeError("int: unsupported operand")
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# TCP port number used for local loopback actor node communication.
type Port = int

# Iterative AST-validator worklist item pairing a subexpression with its nesting depth.
type AstWorkItem = tuple[Any, int]

# Explicit stack of pending `AstWorkItem` nodes for bounded AST validation.
type AstWorkStack = list[AstWorkItem]

# Symbol-keyed map holding untrusted remote request arguments.
type PayloadMap = dict[str, Any]

# Message protocol ADT exchanged between remote JIT TCP client and sandboxed server nodes.
# The code/payload/ans fields stay gradual any: they carry untrusted remote ASTs and sandbox results that
# no type describes, so this file is deliberately not `--strict-types` clean. The arbitrary-precision
# integers it also carries would now fit the exact `int` type, but the AST and result fields would not.
@dataclass(frozen=True)
class JitReq:
    reply_pid: JitPid
    reply_port: Port
    code: list[Any]
    fn_name: str
    payload: PayloadMap

@dataclass(frozen=True)
class JitResp:
    tag: str
    worker: JitPid
    ans: Any

@dataclass(frozen=True)
class JitBye:
    pass

JitMsg = JitReq | JitResp | JitBye

# Handle to a node speaking the JitMsg protocol, making every request and reply send statically checked.
type JitPid = Pid[JitMsg]

# sys-exec reply list: the server exit code followed by its captured stdout and stderr.
type ExecResult = list[int | str]

# Handle to the actor collecting the launched server's ExecResult.
type ExecPid = Pid[ExecResult]

# Pure 0-tag helpers
# Pushes vector elements paired with depth d as (tuple any i64) onto the traversal stack for ast-bounded-loop.
# local
def ast_push_vec(v: list[Any], i: int, n: int, d: int, stk: AstWorkStack) -> AstWorkStack:
    if (i >= n):
        return stk
    else:
        return ast_push_vec(v, al_wrap((i + 1)), n, d, cons([al_at(v, i), d], stk))

# Iterative worklist validator rejecting remote ASTs exceeding node budget, nesting depth, or 64 KiB strings.
# local
def ast_bounded_loop(stk: AstWorkStack, rem: int, max_depth: int) -> bool:
    if (rem < 0):
        return None
    elif (stk is None):
        return True
    else:
        item = head(stk)
        rest = tail(stk)
        node = al_at(item, 0)
        d = al_at(item, 1)
        if (d > max_depth):
            return None
        elif pairp(node):
            return ast_bounded_loop(cons([head(node), al_wrap((d + 1))], cons([tail(node), d], rest)), al_wrap((rem - 1)), max_depth)
        elif vecp(node):
            n = al_len(node)
            if (n > rem):
                return None
            else:
                return ast_bounded_loop(ast_push_vec(node, 0, n, al_wrap((d + 1)), rest), al_wrap((rem - 1)), max_depth)
        elif stringp(node):
            if (al_len(node) > 65536):
                return None
            else:
                return ast_bounded_loop(rest, al_wrap((rem - 1)), max_depth)
        else:
            return ast_bounded_loop(rest, al_wrap((rem - 1)), max_depth)

# Checks that an untrusted remote AST obeys strict node-count, depth, and string-length bounds.
# local
def ast_bounded_p(form, max_nodes: int, max_depth: int) -> bool:
    return ast_bounded_loop([[form, 0]], max_nodes, max_depth)

# Validates incoming JitReq fields (unprivileged reply port, bounded AST, and entry name <= 128 bytes)
# so malformed requests are dropped before reaching the JIT sandbox. Parameters stay gradual on purpose:
# a peer can put any value on the wire (field guards run at construction, not on receive), so an annotation
# here would trap where this returns nil. `fixnump` proves the 61-bit range before the `fx` port comparisons.
# local
def valid_req_fields_p(reply_pid, reply_port, code, fn_name) -> bool:
    return (
        (
            (
                (
                    (
                        (
                            (stringp(fn_name) and (al_bool((al_len(fn_name) > 0)) and al_bool((al_len(fn_name) <= 128))))
                            if al_truthy(ast_bounded_p(code, 4096, 64))
                            else None
                        )
                        if pairp(code)
                        else None
                    )
                    if (reply_port <= 65535)
                    else None
                )
                if (reply_port >= 1024)
                else None
            )
            if al_truthy(fixnump(reply_port))
            else None
        )
        if al_truthy(pidp(reply_pid))
        else None
    )

# Strips trailing CR/LF characters from sys-exec stdout strings such as mktemp paths and ports.
# local
def rstrip_nl_loop(s: str, end: int) -> str:
    if (end <= 0):
        return ""
    else:
        cc = al_at(s, al_wrap((end - 1)))
        if (al_num_eq(cc, 10) or al_num_eq(cc, 13)):
            return rstrip_nl_loop(s, al_wrap((end - 1)))
        else:
            return al_sub(s, 0, end)

# Returns a distinct (server-port, client-port) pair as multiple return values in 20000..31999.
# local
def parse_port_pair(p1: Port, p2_raw: Port) -> tuple[Port, Port]:
    return (p1, ((al_wrap((p1 + 1)) if (p1 < 31999) else 20000) if al_num_eq(p2_raw, p1) else p2_raw))

# Server & Client shell functions with explicit minimal effect tags
# Receives validated JitReq messages, executes their AST inside a zero-cap sandbox (1 MiB / 100k steps),
# and replies with JitResp until JitBye or a 5-second idle timeout.
# !caps: (!actors !net !jit !try)
def srv_loop():
    __xar_msg = recv_timeout(5000)  # recv-match
    if __xar_msg is None:
        return sym("timeout")
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case JitBye():
                return sym("bye")
            case JitReq(reply_pid, reply_port, code, fn_name, payload) if al_truthy(valid_req_fields_p(reply_pid, reply_port, code, fn_name)):
                sb_res = xa_jit_sandbox(code, fn_name, [payload], "none", 1048576, 100000)
                jit_ans = (
                    al_at(sb_res, 1)
                    if (vecp(sb_res) and al_eq(al_at(sb_res, 0), sym("ok")))
                    else [sym("sandbox-err"), sb_res]
                )
                xa_try((lambda : (node_connect(2, "127.0.0.1", reply_port), send(reply_pid, JitResp(sym("remote-jit-ok"), self(), jit_ans)))[-1]))
                return srv_loop()
            case _:
                return srv_loop()

# Starts the authenticated server, then publishes readiness before entering the sandboxed JIT loop.
# !caps: (!actors !net !jit !try !fs)
def run_server(port: Port, ready: str):
    node_listen(1, port)
    write_file(ready, "ready")
    return srv_loop()

# Connects to node 1, ships a sample AST and payload in JitReq, awaits JitResp, and sends JitBye.
# !caps: (!actors !net)
def run_client(srv_port: Port, cli_port: Port) -> list[Any]:
    node_connect(1, "127.0.0.1", srv_port)
    remote_main: JitPid = make_pid(1, 1)
    code = [
        [
            sym("def"),
            sym("agent-task"),
            [sym("m")],
            [
                sym("list"),
                [sym("get"), sym("m"), [sym("quote"), sym("kind")]],
                [sym("*"), [sym("get"), sym("m"), [sym("quote"), sym("n")]], 2],
                [sym("len"), [sym("get"), sym("m"), [sym("quote"), sym("v")]]]
            ]
        ]
    ]
    m: PayloadMap = {
        sym("kind"): sym("shipped-ast"),
        sym("n"): 1000000000000000000000000000000,
        sym("v"): [10, 20, 30, 40]
    }
    _s = send(remote_main, JitReq(self(), cli_port, code, "agent-task", m))
    ans = (
        lambda __xar_msg:
            (
                raise_err("Remote JIT client timed out")
                if (__xar_msg is None)
                else (
                    lambda __xar_m:
                        (
                            (lambda tag, worker, res: [tag, worker, res])(__xar_m.tag, __xar_m.worker, __xar_m.ans)
                            if isinstance(__xar_m, JitResp)
                            else None
                        )
                )(__xar_msg[1])
            )
    )(recv_timeout(5000))
    send(remote_main, JitBye())
    return ans

# Launches the separate JIT server process and reports its exit tuple to the parent.
# !caps: (!actors !exec)
def spawn_srv(parent: ExecPid, comp: str, srv_lp: str, port: Port, ready: str):
    return send(
        parent,
        sys_exec(
            [comp, "--jit-aln", srv_lp, "--call", "run-server", "--args", format_sexp([port, ready])],
            ""
        )
    )

# Waits for the server's readiness marker, or reports early server exit or a bounded startup timeout.
# local
# !caps: (!actors !io !fs-ro !try)
def wait_srv_ready(ready: str, deadline: int):
    if (not (sys_lstat(ready) is None)):
        return True
    elif (sys_time_ns() >= deadline):
        raise RuntimeError("remote JIT server did not become ready within 10 seconds")
    else:
        __xar_msg = recv_timeout(20)  # recv-match
        if __xar_msg is None:
            return wait_srv_ready(ready, deadline)
        else:
            __xar_m = __xar_msg[1]
            match __xar_m:
                case [rc, _out, err]:
                    return server_exit_error(rc, err)

# Attempts to create a private 0700 temp directory (umask 077), returning nil on failure.
# local
# !caps: !exec
def try_mk_priv_dir() -> str | None:
    ex = sys_exec(
        [
            "/bin/sh",
            "-c",
            "PATH=/usr/bin:/bin; umask 077; mktemp -d \"${TMPDIR:-/tmp}/alien_tcp_srv.XXXXXXXX\""
        ],
        ""
    )
    rc = nth(0, ex)
    td = rstrip_nl_loop(nth(1, ex), al_len(nth(1, ex)))
    if (al_num_eq(rc, 0) and (al_len(td) > 0) and al_num_eq(al_at(td, 0), 47)):
        return td
    else:
        return None

# Creates a private 0700 temp directory for staging the server script, narrowing (? str) or erroring.
# local
# !caps: !exec
def mk_priv_dir() -> str:
    td = try_mk_priv_dir()
    if (not (td is None)):
        return td
    else:
        raise RuntimeError("failed to create private temp dir")

# Draws a random port in 20000..31999 from the kernel CSPRNG, returning nil on command failure.
# local
# !caps: !exec
def try_random_port() -> Port | None:
    r = sys_exec(
        [
            "/bin/sh",
            "-c",
            "PATH=/usr/bin:/bin; echo $((20000 + $(od -An -N2 -tu2 /dev/urandom | tr -d ' ') % 12000))"
        ],
        ""
    )
    out = rstrip_nl_loop(nth(1, r), al_len(nth(1, r)))
    if (al_num_eq(nth(0, r), 0) and (al_len(out) > 0)):
        return al_int(out)
    else:
        return None

# Random port in 20000..31999 from the kernel CSPRNG, narrowing (? Port) or erroring.
# local
# !caps: !exec
def random_port() -> Port:
    p = try_random_port()
    if (not (p is None)):
        return p
    else:
        raise RuntimeError("no random port")

# Report the launched server's exit status and stderr instead of a backend-specific client error.
# local
def server_exit_error(rc: int, err: str):
    raise RuntimeError(("Remote JIT server exited (rc=" + al_str(rc) + "): " + err))

# Invokes a client callback against server and client ports while tracking its static effect set.
# local
# !caps: (!actors !net)
def run_client_fn(f: Callable[[Port, Port], list[Any]], p1: Port, p2: Port) -> list[Any]:
    return f(p1, p2)

# Runs the client only after the staged server has bound the listener, reporting early server exits cleanly.
# local
# !caps: (!actors !io !net !fs !exec !try)
def run_demo(compiler_bin: str, td: str, p1: Port, p2: Port) -> list[Any]:
    srv_lp = (td + "/srv.aln")
    ready = (td + "/ready")
    _w = bytes_write_file(read_file("examples/remote_jit_tcp.aln"), srv_lp, 384)
    _l = node_listen(2, p2)
    _bg = spawn(spawn_srv, [self(), compiler_bin, srv_lp, p1, ready])
    _wait = wait_srv_ready(ready, (sys_time_ns() + 10000000000))
    attempt = xa_try((lambda : run_client_fn((lambda sp, cp: run_client(sp, cp)), p1, p2)))
    __xar_msg = recv_timeout(2000)  # recv-match
    if __xar_msg is None:
        None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case [rc, _out, err]:
                if al_num_eq(rc, 0):
                    None
                else:
                    server_exit_error(rc, err)
    if al_eq(al_at(attempt, 0), sym("ok")):
        return al_at(attempt, 1)
    else:
        raise RuntimeError(al_at(attempt, 1))

# Orchestrates the two-process demo and removes its private staging directory on success or error.
# !caps: (!actors !io !net !fs !exec !try)
def demo(compiler_bin: str) -> list[Any]:
    p1, p2 = parse_port_pair(random_port(), random_port())
    td = mk_priv_dir()
    res = xa_try((lambda : run_demo(compiler_bin, td, p1, p2)))
    cleanup = sys_exec(["/bin/rm", "-rf", "--", td], "")
    if (not al_eq(al_at(res, 0), sym("ok"))):
        raise RuntimeError(al_at(res, 1))
    elif (not al_num_eq(head(cleanup), 0)):
        raise RuntimeError(("Could not remove remote JIT scratch directory: " + td))
    else:
        return al_at(res, 1)

