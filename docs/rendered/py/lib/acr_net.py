# [Alien pure view (python) | 125 fns, 0 structs | 74 effectful]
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
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_net

# export: acr-tcp-listen, acr-tcp-accept, acr-tcp-connect, acr-tcp-read, acr-tcp-write, acr-tcp-close, acr-tcp-peer-addr, acr-signal-arm, acr-signal-wait, acr-tcp6-listen, acr-tcp6-connect, acr-net-sendfile, acr-net-sendfile-with-head, acr-net-sendfile-status, acr-udp-bind, acr-udp-send-to, acr-udp-recv-from, acr-udp-close, acr-net-splice, acr-net-uring-probe, acr-net-uring-shards, acr-tcp-listen-opt, acr-tcp-accept-opt, acr-tcp-connect-opt, acr-tcp-read-opt, acr-tcp-write-opt, acr-tcp-listen-reuseport, acr-tcp-listen-reuseport-opt, acr-tcp6-listen-opt, acr-tcp6-connect-opt, acr-tcp6-listen-reuseport, acr-tcp6-listen-reuseport-opt, acr-udp-bind-opt, acr-udp-send-to-opt, acr-udp-recv-from-opt, udp-recv-batch, udp-send-batch, acr-udp-set-gro, acr-udp-send-gso, acr-udp-recv-gro, acr-dns-query-server, acr-dns-resolve, acr-monotonic-ns, acr-tcp-owner-cas

# Bound socket descriptor and port pair returned by TCP/UDP listen and bind calls.
type AcrNet__FdPort = tuple[int, int]

# UDP datagram list carrying payload string, peer IP string, and peer port integer.
type AcrNet__UdpDatagram = tuple[str, tuple[str, list[int]]]

# Numeric scanner result pairing next byte offset (or run start) with parsed value (or run length).
type AcrNet__ParsePosVal = tuple[int, int]

# Parsed RFC-1035 DNS answer section pairing next byte offset with resolved IP strings.
type AcrNet__DnsAnswersRes = tuple[int, list[str]]

# Parsed RFC-1035 DNS response pairing status symbol 'ok with resolved IP strings.
type AcrNet__DnsParsedResp = tuple[str, list[str]]

# Expand to the exact gradual `compat` wrapper body for one hook call, preserving its dead branch.
# macro
def acr_net__acr_net_compat(call):
    return [sym("let"), [[sym("v#"), [sym("if"), [sym("fx="), 0, 1], [sym("quote"), sym("compat")], call]]], sym("v#")]

# Expand to the exact `if` hook stub body, adding the caller's extra nil condition when given.
# Splicing sys-time-ns dynamically keeps the builtin name unqualified in the expanded AST.
# macro
def acr_net__acr_net_hook_if(extra, success):
    if (extra is None):
        return [sym("let"), [[sym("_t#"), [string_to_symbol("sys-time-ns")]]], [sym("if"), [sym("fx="), sym("_t#"), 0], None, success]]
    else:
        return [sym("let"), [[sym("_t#"), [string_to_symbol("sys-time-ns")]]], [sym("if"), [sym("or"), [sym("fx="), sym("_t#"), 0], extra], None, success]]

# Expand to the exact `cond` hook stub body, guarding the success value and falling back otherwise.
# Splicing sys-time-ns dynamically keeps the builtin name unqualified in the expanded AST.
# macro
def acr_net__acr_net_hook_cond(guard, success, failure):
    return [sym("let"), [[sym("_t#"), [string_to_symbol("sys-time-ns")]]], [sym("cond"), [[sym("fx="), sym("_t#"), 0], None], [guard, success], [True, failure]]]

# Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_listen) port).
# Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
# local
# !caps: !io
def acr_net____acr_rt_tcp_listen(port: int) -> AcrNet__FdPort | None:
    return acr_net__acr_net_hook_if(None, cons(port, 0))

# Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_accept) lfd timeout-ms).
# Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
# local
# !caps: !io
def acr_net____acr_rt_tcp_accept(lfd: int, timeout_ms: int) -> int | None:
    return acr_net__acr_net_hook_cond(al_bool((timeout_ms < 0)), lfd, 0)

# Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_connect) host port timeout-ms).
# Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
# local
# !caps: !io
def acr_net____acr_rt_tcp_connect(host: str, port: int, timeout_ms: int) -> int | None:
    return acr_net__acr_net_hook_cond((stringp(host) and al_bool((timeout_ms >= -1))), port, 0)

# Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_read) fd max-bytes timeout-ms).
# Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
# local
# !caps: !io
def acr_net____acr_rt_tcp_read(fd: int, max_bytes: int, timeout_ms: int) -> str | None:
    return acr_net__acr_net_hook_cond((al_bool((fd >= 0)) and (al_bool((max_bytes >= 0)) and al_bool((timeout_ms >= -1)))), "", None)

# Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_write) fd data timeout-ms).
# Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
# local
# !caps: !io
def acr_net____acr_rt_tcp_write(fd: int, data: str | AcrNet__XferSpec, timeout_ms: int) -> int | None:
    return acr_net__acr_net_hook_cond((al_bool((fd >= 0)) and (stringp(data) and al_bool((timeout_ms >= -1)))), 0, None)

# Non-inlinable file transfer hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_sendfile) fd
# spec timeout-ms). It opens paths, so acr-pass requires it (and so every caller) to hold !io and !fs-ro.
# local
# !caps: (!io !fs-ro)
def acr_net____acr_rt_tcp_sendfile(fd: int, spec: AcrNet__XferSpec, timeout_ms: int) -> int | None:
    return acr_net__acr_net_hook_cond((al_bool((fd >= 0)) and (al_bool(al_num_eq(al_at(spec, 0), 1)) and al_bool((timeout_ms >= -1)))), 0, None)

# Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_close) fd).
# Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
# local
# !caps: !io
def acr_net____acr_rt_tcp_close(fd: int) -> bool:
    return acr_net__acr_net_hook_if(None, al_bool((fd >= 0)))

# Late-bound address lookup. Keep the effectful call site available to ACR; stock fails closed.
# local
# !caps: !io
def acr_net____acr_rt_tcp_peer_addr(_fd: int) -> str | None:
    _clock = sys_time_ns()
    return None

# Late-bound opt-in signal handling. Stock never changes process signal dispositions.
# local
# !caps: !io
def acr_net____acr_rt_signal_arm() -> bool:
    _clock = sys_time_ns()
    return None

# Late-bound cooperative wait. Stock has no ACR timer and returns nil without waiting.
# local
# !caps: !io
def acr_net____acr_rt_signal_wait(_timeout_ms: int) -> int | None:
    _clock = sys_time_ns()
    return None

# Non-inlinable runtime hook. Without ACR it fails closed rather than claiming an unchecked owner epoch.
# local
# !caps: !io
def acr_net____acr_rt_tcp_owner_cas(fd: int, lane: int, expect: int, new: int) -> bool:
    return acr_net__acr_net_hook_cond((al_bool((fd < -1)) and (al_bool(al_num_eq(lane, 9)) and al_bool(al_num_eq(expect, new)))), True, None)

# Non-inlinable clock hook rewritten to the ACR CLOCK_MONOTONIC runtime routine.
# local
# !caps: !io
def acr_net____acr_rt_monotonic_ns(unused: int) -> int:
    return al_wrap((sys_time_ns() + unused))

# Returns monotonic nanoseconds for idle expiry and deadlines, never wall-clock time.
# !caps: !io
def acr_net__acr_monotonic_ns() -> int:
    return acr_net____acr_rt_monotonic_ns(0)

# Return the remote IP and port of a live ACR TCP handle, or nil if no IP peer is available.
# !caps: !io
def acr_net__acr_tcp_peer_addr(fd: int) -> str | None:
    return acr_net____acr_rt_tcp_peer_addr(fd)

# Opt in process-wide to collecting SIGINT and SIGTERM until process exit. Call before advertising readiness.
# !caps: !io
def acr_net__acr_signal_arm() -> bool:
    return acr_net____acr_rt_signal_arm()

# Consume a pending SIGINT (2) or SIGTERM (15), waiting cooperatively if needed.
# Negative waits indefinitely, zero polls, and expiration or error returns nil.
# !caps: !io
def acr_net__acr_signal_wait(timeout_ms: int) -> int | None:
    return acr_net____acr_rt_signal_wait(timeout_ms)

# Non-inlinable hook stub for SO_REUSEPORT IPv4 TCP listen.
# local
# !caps: !io
def acr_net____acr_rt_tcp_listen_reuseport(port: int) -> AcrNet__FdPort | None:
    return acr_net__acr_net_hook_if(None, cons(port, 0))

# Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp6_listen) port).
# Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
# local
# !caps: !io
def acr_net____acr_rt_tcp6_listen(port: int) -> AcrNet__FdPort | None:
    return acr_net__acr_net_hook_if(None, cons(port, 0))

# Non-inlinable hook stub for SO_REUSEPORT IPv6 TCP listen.
# local
# !caps: !io
def acr_net____acr_rt_tcp6_listen_reuseport(port: int) -> AcrNet__FdPort | None:
    return acr_net__acr_net_hook_if(None, cons(port, 0))

# Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp6_connect) host port timeout-ms).
# Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
# local
# !caps: !io
def acr_net____acr_rt_tcp6_connect(host: str, port: int, timeout_ms: int) -> int | None:
    return acr_net__acr_net_hook_cond((stringp(host) and al_bool((timeout_ms >= -1))), port, 0)

# Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_bind) host port).
# Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
# local
# !caps: !io
def acr_net____acr_rt_udp_bind(host: str, port: int) -> AcrNet__FdPort | None:
    return acr_net__acr_net_hook_if(al_bool((not stringp(host))), cons(port, 0))

# Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_send_to) fd host port data timeout-ms).
# Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
# local
# !caps: !io
def acr_net____acr_rt_udp_send_to(fd: int, host: str, port: int, data: str, timeout_ms: int) -> int | None:
    return acr_net__acr_net_hook_cond((
        al_bool((fd >= 0)) and
        (stringp(host) and (al_bool((port > 0)) and (stringp(data) and al_bool((timeout_ms >= -1)))))
    ), 0, None)

# Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_recv_from) fd max-bytes timeout-ms).
# Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
# local
# !caps: !io
def acr_net____acr_rt_udp_recv_from(fd: int, max_bytes: int, timeout_ms: int) -> AcrNet__UdpDatagram | None:
    return acr_net__acr_net_hook_cond((al_bool((fd >= 0)) and (al_bool((max_bytes >= 0)) and al_bool((timeout_ms >= -1)))), cons("", cons("", cons(0, None))), None)

# Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_recv_batch) fd max-bytes max-count timeout-ms).
# Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
# local
# !caps: !io
def acr_net____acr_rt_udp_recv_batch(fd: int, max_bytes: int, max_count: int, timeout_ms: int) -> list[AcrNet__UdpDatagram]:
    return acr_net__acr_net_hook_cond((
        al_bool((fd >= 0)) and
        (al_bool((max_bytes >= 0)) and (al_bool((max_count > 0)) and al_bool((timeout_ms >= -1))))
    ), cons(cons("", cons("", cons(0, None))), None), None)

# Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_send_batch) fd host port pkts timeout-ms).
# Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
# local
# !caps: !io
def acr_net____acr_rt_udp_send_batch(fd: int, host: str, port: int, pkts: list[str], timeout_ms: int) -> int:
    _t = sys_time_ns()
    if (al_num_eq(_t, 0) or (fd < 0) or (not stringp(host)) or (port <= 0) or (timeout_ms < -1)):
        return -1
    elif (pkts is None):
        return 0
    else:
        return 1

# Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_set_gro) fd enable).
# local
# !caps: !io
def acr_net____acr_rt_udp_set_gro(fd: int, enable: bool) -> bool:
    return acr_net__acr_net_hook_if(enable, al_bool((fd >= 0)))

# Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_send_gso) fd host port data seg-size timeout-ms).
# local
# !caps: !io
def acr_net____acr_rt_udp_send_gso(fd: int, host: str, port: int, data: str, seg_size: int, timeout_ms: int) -> int:
    _t = sys_time_ns()
    if (al_num_eq(_t, 0) or
        (fd < 0) or
        (not stringp(host)) or
        (port <= 0) or
        (not stringp(data)) or
        (seg_size <= 0) or
        (timeout_ms < -1)):
        return -22
    else:
        return al_len(data)

# Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_recv_gro) fd max-bytes timeout-ms).
# local
# !caps: !io
def acr_net____acr_rt_udp_recv_gro(fd: int, max_bytes: int, timeout_ms: int) -> list[AcrNet__UdpDatagram]:
    return acr_net__acr_net_hook_cond((al_bool((fd >= 0)) and (al_bool((max_bytes > 0)) and al_bool((timeout_ms >= -1)))), cons(cons("", cons("", cons(0, None))), None), None)

# Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_udp_close) fd).
# Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
# local
# !caps: !io
def acr_net____acr_rt_udp_close(fd: int) -> bool:
    return acr_net__acr_net_hook_if(None, al_bool((fd >= 0)))

# Listen on IPv4 TCP 127.0.0.1:port (or 0.0.0.0:abs(port) when port < 0; 0 picks an ephemeral port).
# Strict Wave-T7 nullable variant returning (? (pair i64 i64)).
# !caps: !io
def acr_net__acr_tcp_listen_opt(port: int) -> AcrNet__FdPort | None:
    return acr_net____acr_rt_tcp_listen(port)

# Accept one IPv4/IPv6 TCP client on listener fd lfd with timeout-ms (< 0 waits indefinitely).
# Strict Wave-T7 nullable variant returning (? i64).
# !caps: !io
def acr_net__acr_tcp_accept_opt(lfd: int, timeout_ms: int) -> int | None:
    return acr_net____acr_rt_tcp_accept(lfd, timeout_ms)

# Connect non-blockingly to IPv4 dotted address (or "localhost") host:port with timeout-ms (< 0 infinite).
# Strict Wave-T7 nullable variant returning (? i64).
# !caps: !io
def acr_net__acr_tcp_connect_opt(host: str, port: int, timeout_ms: int) -> int | None:
    return acr_net____acr_rt_tcp_connect(host, port, timeout_ms)

# Read up to max-bytes from TCP socket fd with timeout-ms (< 0 infinite).
# Strict Wave-T7 nullable variant returning (? str) ("" on EOF, nil on timeout/error).
# !caps: !io
def acr_net__acr_tcp_read_opt(fd: int, max_bytes: int, timeout_ms: int) -> str | None:
    return acr_net____acr_rt_tcp_read(fd, max_bytes, timeout_ms)

# Write all bytes of data to TCP socket fd with timeout-ms (< 0 infinite), suppressing SIGPIPE.
# Strict Wave-T7 nullable variant returning (? i64).
# !caps: !io
def acr_net__acr_tcp_write_opt(fd: int, data: str, timeout_ms: int) -> int | None:
    return acr_net____acr_rt_tcp_write(fd, data, timeout_ms)

# Listen on IPv4 TCP with SO_REUSEPORT, allowing multiple sockets on the same port.
# Strict Wave-T7 nullable variant returning (? (pair i64 i64)).
# !caps: !io
def acr_net__acr_tcp_listen_reuseport_opt(port: int) -> AcrNet__FdPort | None:
    return acr_net____acr_rt_tcp_listen_reuseport(port)

# Listen on IPv4 TCP with SO_REUSEPORT (gradual result).
# !caps: !io
def acr_net__acr_tcp_listen_reuseport[R](port: int) -> R:
    return acr_net__acr_net_compat(acr_net____acr_rt_tcp_listen_reuseport(port))

# Listen on IPv6 TCP [::1]:port (or [::]:abs(port) when port < 0; 0 picks an ephemeral port).
# Strict Wave-T7 nullable variant returning (? (pair i64 i64)).
# !caps: !io
def acr_net__acr_tcp6_listen_opt(port: int) -> AcrNet__FdPort | None:
    return acr_net____acr_rt_tcp6_listen(port)

# Connect non-blockingly to IPv6 literal (or "localhost" -> ::1) host:port with timeout-ms (< 0 infinite).
# Strict Wave-T7 nullable variant returning (? i64).
# !caps: !io
def acr_net__acr_tcp6_connect_opt(host: str, port: int, timeout_ms: int) -> int | None:
    return acr_net____acr_rt_tcp6_connect(host, port, timeout_ms)

# Listen on IPv6 TCP with SO_REUSEPORT, allowing multiple sockets on the same port.
# Strict Wave-T7 nullable variant.
# !caps: !io
def acr_net__acr_tcp6_listen_reuseport_opt(port: int) -> AcrNet__FdPort | None:
    return acr_net____acr_rt_tcp6_listen_reuseport(port)

# Listen on IPv6 TCP with SO_REUSEPORT (gradual result).
# !caps: !io
def acr_net__acr_tcp6_listen_reuseport[R](port: int) -> R:
    return acr_net__acr_net_compat(acr_net____acr_rt_tcp6_listen_reuseport(port))

# Bind a non-blocking IPv4/IPv6 UDP socket on host:port ("" -> 0.0.0.0; port 0 picks an ephemeral port).
# Strict Wave-T7 nullable variant returning (? (pair i64 i64)).
# !caps: !io
def acr_net__acr_udp_bind_opt(host: str, port: int) -> AcrNet__FdPort | None:
    return acr_net____acr_rt_udp_bind(host, port)

# Send one UDP datagram to host:port on socket fd with timeout-ms (< 0 infinite).
# Strict Wave-T7 nullable variant returning (? i64).
# !caps: !io
def acr_net__acr_udp_send_to_opt(fd: int, host: str, port: int, data: str, timeout_ms: int) -> int | None:
    return acr_net____acr_rt_udp_send_to(fd, host, port, data, timeout_ms)

# Receive one UDP datagram up to max-bytes on socket fd with timeout-ms (< 0 infinite).
# Strict Wave-T7 nullable variant returning (? (pair str (pair str (list i64)))).
# !caps: !io
def acr_net__acr_udp_recv_from_opt(fd: int, max_bytes: int, timeout_ms: int) -> AcrNet__UdpDatagram | None:
    return acr_net____acr_rt_udp_recv_from(fd, max_bytes, timeout_ms)

# Receive up to max-count (1..64) UDP datagrams in one recvmmsg(2) syscall (recvfrom fallback on non-Linux).
# Returns datagrams in arrival order as (list (list payload peer-ip peer-port)), or nil on timeout/error.
# !caps: !io
def acr_net__udp_recv_batch(fd: int, max_bytes: int, max_count: int, timeout_ms: int) -> list[AcrNet__UdpDatagram]:
    return acr_net____acr_rt_udp_recv_batch(fd, max_bytes, max_count, timeout_ms)

# Send a list of UDP datagram payloads to host:port via sendmmsg(2) (sendto fallback on non-Linux).
# Returns the count of datagrams transmitted (>= 0), or -1 on invalid socket/address.
# !caps: !io
def acr_net__udp_send_batch(fd: int, host: str, port: int, pkts: list[str], timeout_ms: int) -> int:
    return acr_net____acr_rt_udp_send_batch(fd, host, port, pkts, timeout_ms)

# Enable or disable Linux UDP_GRO (SOL_UDP=17, UDP_GRO=104) on socket fd; nil when unsupported.
# !caps: !io
def acr_net__acr_udp_set_gro(fd: int, enable: bool) -> bool:
    return acr_net____acr_rt_udp_set_gro(fd, enable)

# Send a coalesced UDP GSO payload via sendmsg(2) with UDP_SEGMENT=seg-size; returns bytes sent or negative errno.
# !caps: !io
def acr_net__acr_udp_send_gso(fd: int, host: str, port: int, data: str, seg_size: int, timeout_ms: int) -> int:
    return acr_net____acr_rt_udp_send_gso(fd, host, port, data, seg_size, timeout_ms)

# Receive one UDP datagram or coalesced UDP_GRO super-datagram, splitting segments into arrival-order UdpDatagrams.
# !caps: !io
def acr_net__acr_udp_recv_gro(fd: int, max_bytes: int, timeout_ms: int) -> list[AcrNet__UdpDatagram]:
    return acr_net____acr_rt_udp_recv_gro(fd, max_bytes, timeout_ms)

# Listen on IPv4 TCP 127.0.0.1:port (or 0.0.0.0:abs(port) when port < 0; 0 picks an ephemeral port).
# Returns (cons listener-fd bound-port) on success, or nil on error.
# !caps: !io
def acr_net__acr_tcp_listen[R](port: int) -> R:
    return acr_net__acr_net_compat(acr_net____acr_rt_tcp_listen(port))

# Accept one IPv4/IPv6 TCP client on listener fd lfd with timeout-ms (< 0 waits indefinitely).
# Returns client fd on success, or nil on timeout/error.
# !caps: !io
def acr_net__acr_tcp_accept[R](lfd: int, timeout_ms: int) -> R:
    return acr_net__acr_net_compat(acr_net____acr_rt_tcp_accept(lfd, timeout_ms))

# Connect non-blockingly to IPv4 dotted address (or "localhost") host:port with timeout-ms (< 0 infinite).
# Returns connected client fd on success, or nil on timeout/error.
# !caps: !io
def acr_net__acr_tcp_connect[R](host: str, port: int, timeout_ms: int) -> R:
    return acr_net__acr_net_compat(acr_net____acr_rt_tcp_connect(host, port, timeout_ms))

# Read up to max-bytes from TCP socket fd with timeout-ms (< 0 infinite).
# Returns a string ("" on EOF), or nil on timeout/error.
# !caps: !io
def acr_net__acr_tcp_read[R](fd: int, max_bytes: int, timeout_ms: int) -> R:
    return acr_net__acr_net_compat(acr_net____acr_rt_tcp_read(fd, max_bytes, timeout_ms))

# Write all bytes of data to TCP socket fd with timeout-ms (< 0 infinite), suppressing SIGPIPE.
# Returns total bytes written on success, or nil on timeout/error.
# !caps: !io
def acr_net__acr_tcp_write[R](fd: int, data: str, timeout_ms: int) -> R:
    return acr_net__acr_net_compat(acr_net____acr_rt_tcp_write(fd, data, timeout_ms))

# Atomically claim, split or retire the socket epoch. Lane 0 is the original owner; lanes 1 (TX) and 2 (RX)
# are reserved for owners after a duplex handoff. Stale or invalid transitions return nil.
# !caps: !io
def acr_net__acr_tcp_owner_cas(fd: int, lane: int, expect: int, new: int) -> bool:
    return acr_net____acr_rt_tcp_owner_cas(fd, lane, expect, new)

# Remove TCP socket fd from the reactor and close it, returning t on success or nil on invalid fd.
# !caps: !io
def acr_net__acr_tcp_close(fd: int) -> bool:
    return acr_net____acr_rt_tcp_close(fd)

# Listen on IPv6 TCP [::1]:port (or [::]:abs(port) when port < 0; 0 picks an ephemeral port).
# Returns (cons listener-fd bound-port) on success, or nil on error.
# !caps: !io
def acr_net__acr_tcp6_listen[R](port: int) -> R:
    return acr_net__acr_net_compat(acr_net____acr_rt_tcp6_listen(port))

# Connect non-blockingly to IPv6 literal (or "localhost" -> ::1) host:port with timeout-ms (< 0 infinite).
# Returns connected client fd on success, or nil on timeout/error.
# !caps: !io
def acr_net__acr_tcp6_connect[R](host: str, port: int, timeout_ms: int) -> R:
    return acr_net__acr_net_compat(acr_net____acr_rt_tcp6_connect(host, port, timeout_ms))

# Bind a non-blocking IPv4/IPv6 UDP socket on host:port ("" -> 0.0.0.0; port 0 picks an ephemeral port).
# Returns (cons fd bound-port) on success, or nil on error.
# !caps: !io
def acr_net__acr_udp_bind[R](host: str, port: int) -> R:
    return acr_net__acr_net_compat(acr_net____acr_rt_udp_bind(host, port))

# Send one UDP datagram to host:port on socket fd with timeout-ms (< 0 infinite).
# Returns bytes sent on success, or nil on timeout/error.
# !caps: !io
def acr_net__acr_udp_send_to[R](fd: int, host: str, port: int, data: str, timeout_ms: int) -> R:
    return acr_net__acr_net_compat(acr_net____acr_rt_udp_send_to(fd, host, port, data, timeout_ms))

# Receive one UDP datagram up to max-bytes on socket fd with timeout-ms (< 0 infinite).
# Returns (list payload-str peer-ip-str peer-port) on success, or nil on timeout/error.
# !caps: !io
def acr_net__acr_udp_recv_from[R](fd: int, max_bytes: int, timeout_ms: int) -> R:
    return acr_net__acr_net_compat(acr_net____acr_rt_udp_recv_from(fd, max_bytes, timeout_ms))

# Remove UDP socket fd from the reactor and close it, returning t on success or nil on invalid fd.
# !caps: !io
def acr_net__acr_udp_close(fd: int) -> bool:
    return acr_net____acr_rt_udp_close(fd)

# Scan dotted-decimal IPv4 octets in s[pos..end) without allocating intermediate pairs.
# local
def acr_net__ipv4_lit_scan(s: str, pos: int, end: int, oct: int, acc: int, nd: int) -> bool:
    if (pos >= end):
        return (al_bool(al_num_eq(oct, 3)) and al_bool((nd > 0)))
    else:
        c = al_at(s, pos)
        if ((c >= 48) and (c <= 57)):
            nv = al_wrap((al_wrap((acc * 10)) + al_wrap((c - 48))))
            if ((nv > 255) or (nd >= 3)):
                return None
            else:
                return acr_net__ipv4_lit_scan(s, al_wrap((pos + 1)), end, oct, nv, al_wrap((nd + 1)))
        elif (al_num_eq(c, 46) and (nd > 0) and (oct < 3)):
            return acr_net__ipv4_lit_scan(s, al_wrap((pos + 1)), end, al_wrap((oct + 1)), 0, 0)
        else:
            return None

# Return t iff s[start..end) is a valid dotted-decimal IPv4 literal without allocating substrings.
# local
def acr_net__ipv4_lit_range_p(s: str, start: int, end: int) -> bool:
    n = al_wrap((end - start))
    if ((n < 7) or (n > 15)):
        return None
    else:
        return acr_net__ipv4_lit_scan(s, start, end, 0, 0, 0)

# Return t iff already-validated IPv4 literal s has no leading zeros in any octet (already canonical).
# local
def acr_net__ipv4_canonical_p(s: str, pos: int, n: int, at_start: bool) -> bool:
    if (pos >= n):
        return True
    else:
        c = al_at(s, pos)
        if al_num_eq(c, 46):
            return acr_net__ipv4_canonical_p(s, al_wrap((pos + 1)), n, True)
        elif (al_truthy(at_start) and
            al_num_eq(c, 48) and
            (al_wrap((pos + 1)) < n) and
            (not al_num_eq(al_at(s, al_wrap((pos + 1))), 46))):
            return None
        else:
            return acr_net__ipv4_canonical_p(s, al_wrap((pos + 1)), n, None)

# Return t iff s contains any ASCII uppercase letter A..Z.
# local
def acr_net__dns_has_upper_p(s: str, pos: int, n: int) -> bool:
    if (pos >= n):
        return None
    else:
        c = al_at(s, pos)
        if ((c >= 65) and (c <= 90)):
            return True
        else:
            return acr_net__dns_has_upper_p(s, al_wrap((pos + 1)), n)

# Return t iff s is a valid dotted-decimal IPv4 literal (e.g. "127.0.0.1").
# local
def acr_net__ipv4_literal_p(s: str) -> bool:
    return acr_net__ipv4_lit_range_p(s, 0, al_len(s))

# Parse one decimal IPv4 octet starting at pos, returning (cons next-pos val) or nil.
# local
def acr_net__ipv4_parse_oct(s: str, pos: int, n: int, acc: int, nd: int) -> AcrNet__ParsePosVal | None:
    if (pos >= n):
        if (nd > 0):
            return cons(pos, acc)
        else:
            return None
    else:
        c = al_at(s, pos)
        if ((c >= 48) and (c <= 57)):
            nv = al_wrap((al_wrap((acc * 10)) + al_wrap((c - 48))))
            if ((nv > 255) or (nd >= 3)):
                return None
            else:
                return acr_net__ipv4_parse_oct(s, al_wrap((pos + 1)), n, nv, al_wrap((nd + 1)))
        elif (nd > 0):
            return cons(pos, acc)
        else:
            return None

# Return t iff byte c is an ASCII hexadecimal digit.
# local
def acr_net__hex_digit_p(c: int) -> bool:
    return (
        (al_bool((c >= 48)) and al_bool((c <= 57))) or
        ((al_bool((c >= 97)) and al_bool((c <= 102))) or (al_bool((c >= 65)) and al_bool((c <= 70))))
    )

# Scan 1..4 ASCII hex digits in s[pos..end), returning the next byte offset or -1 if invalid.
# local
def acr_net__ipv6_scan_hex_end(s: str, pos: int, end: int, nd: int) -> int:
    if (pos >= end):
        if (nd > 0):
            return pos
        else:
            return -1
    elif al_truthy(acr_net__hex_digit_p(al_at(s, pos))):
        if (nd >= 4):
            return -1
        else:
            return acr_net__ipv6_scan_hex_end(s, al_wrap((pos + 1)), end, al_wrap((nd + 1)))
    elif (nd > 0):
        return pos
    else:
        return -1

# Validate IPv6 groups in s[pos..end) with ng groups seen and has-dc tracking "::", zero allocations.
# local
def acr_net__ipv6_lit_loop(s: str, pos: int, end: int, ng: int, has_dc: bool) -> bool:
    if (pos >= end):
        if al_truthy(has_dc):
            return al_bool((ng < 8))
        else:
            return al_bool(al_num_eq(ng, 8))
    elif (ng >= 8):
        return None
    else:
        npos = acr_net__ipv6_scan_hex_end(s, pos, end, 0)
        if (npos < 0):
            return None
        elif ((npos < end) and al_num_eq(al_at(s, npos), 46)):
            return (
                (
                    (
                        (
                            al_bool((al_wrap((ng + 2)) < 8))
                            if al_truthy(has_dc)
                            else al_bool(al_num_eq(al_wrap((ng + 2)), 8))
                        )
                        if al_truthy(acr_net__ipv4_lit_range_p(s, pos, end))
                        else None
                    )
                    if (ng <= 6)
                    else None
                )
                if al_truthy((True if (ng > 0) else has_dc))
                else None
            )
        elif al_num_eq(npos, end):
            if al_truthy(has_dc):
                return al_bool((al_wrap((ng + 1)) < 8))
            else:
                return al_bool(al_num_eq(al_wrap((ng + 1)), 8))
        elif (not al_num_eq(al_at(s, npos), 58)):
            return None
        elif al_num_eq(al_wrap((npos + 1)), end):
            return None
        elif al_num_eq(al_at(s, al_wrap((npos + 1))), 58):
            if al_truthy(has_dc):
                return None
            else:
                return acr_net__ipv6_lit_loop(s, al_wrap((npos + 2)), end, al_wrap((ng + 1)), True)
        else:
            return acr_net__ipv6_lit_loop(s, al_wrap((npos + 1)), end, al_wrap((ng + 1)), has_dc)

# Return t iff s[start..end) is a valid IPv6 literal without allocating substrings.
# local
def acr_net__ipv6_lit_range_p(s: str, start: int, end: int) -> bool:
    n = al_wrap((end - start))
    if ((n < 2) or (n > 45)):
        return None
    elif al_num_eq(al_at(s, start), 58):
        if al_num_eq(al_at(s, al_wrap((start + 1))), 58):
            return acr_net__ipv6_lit_loop(s, al_wrap((start + 2)), end, 0, True)
        else:
            return None
    else:
        return acr_net__ipv6_lit_loop(s, start, end, 0, None)

# Return t iff s is a valid IPv6 literal (full, compressed ::, or IPv4-mapped).
# local
def acr_net__ipv6_literal_p(s: str) -> bool:
    return acr_net__ipv6_lit_range_p(s, 0, al_len(s))

# Collect the decimal octet values of a validated dotted-decimal IPv4 literal s[pos..n).
# local
def acr_net__ipv4_octets(s: str, pos: int, n: int, acc: list[int]) -> list[int]:
    r = acr_net__ipv4_parse_oct(s, pos, n, 0, 0)
    if (r is None):
        return reverse(acc)
    else:
        npos = head(r)
        acc1 = cons(tail(r), acc)
        if (npos < n):
            return acr_net__ipv4_octets(s, al_wrap((npos + 1)), n, acc1)
        else:
            return reverse(acc1)

# Safely read a file via ACR dirty-pool read-file, returning "" on I/O error.
# local
# !caps: (!fs-ro !try)
def acr_net__dns_read_file_safe(path: str) -> str:
    r = xa_try((lambda : read_file(path)))
    if (vecp(r) and al_eq(al_at(r, 0), sym("ok")) and stringp(al_at(r, 1))):
        return al_at(r, 1)
    else:
        return ""

# Return t iff byte c is horizontal whitespace (space, tab, or CR).
# local
def acr_net__dns_ws_p(c: int) -> bool:
    return (al_bool(al_num_eq(c, 32)) or (al_bool(al_num_eq(c, 9)) or al_bool(al_num_eq(c, 13))))

# Skip horizontal whitespace in s[pos..end).
# local
def acr_net__dns_skip_ws(s: str, pos: int, end: int) -> int:
    if ((pos >= end) or (not al_truthy(acr_net__dns_ws_p(al_at(s, pos))))):
        return pos
    else:
        return acr_net__dns_skip_ws(s, al_wrap((pos + 1)), end)

# Scan one non-whitespace token in s[pos..end).
# local
def acr_net__dns_scan_tok(s: str, pos: int, end: int) -> int:
    if ((pos >= end) or al_truthy(acr_net__dns_ws_p(al_at(s, pos)))):
        return pos
    else:
        return acr_net__dns_scan_tok(s, al_wrap((pos + 1)), end)

# Find the comment cutoff (# or optionally ;) within s[pos..end).
# local
def acr_net__dns_strip_comment(s: str, pos: int, end: int, semi_p: bool) -> int:
    if (pos >= end):
        return end
    else:
        c = al_at(s, pos)
        if (al_num_eq(c, 35) or (al_truthy(semi_p) and al_num_eq(c, 59))):
            return pos
        else:
            return acr_net__dns_strip_comment(s, al_wrap((pos + 1)), end, semi_p)

# Find the next newline byte (10) in s[pos..n), returning n if none.
# local
def acr_net__dns_find_nl(s: str, pos: int, n: int) -> int:
    idx = bytes_find_byte(s, pos, 10)
    if (idx < 0):
        return n
    else:
        return idx

# Return t iff string x already appears in xs.
# local
def acr_net__dns_str_mem_p(x: str, xs: list[str]) -> bool:
    if (xs is None):
        return None
    elif al_equal(x, head(xs)):
        return True
    else:
        return acr_net__dns_str_mem_p(x, tail(xs))

# Return t iff s[pos..pos+tlen) equals already-lowercased target-lc ASCII case-insensitively.
# local
def acr_net__dns_ascii_eq_lc_p(s: str, pos: int, target_lc: str, ti: int, tlen: int) -> bool:
    if (ti >= tlen):
        return True
    else:
        c0 = al_at(s, al_wrap((pos + ti)))
        c = (al_wrap((c0 + 32)) if ((c0 >= 65) and (c0 <= 90)) else c0)
        if al_num_eq(c, al_at(target_lc, ti)):
            return acr_net__dns_ascii_eq_lc_p(s, pos, target_lc, al_wrap((ti + 1)), tlen)
        else:
            return None

# Scan whitespace-separated hostname tokens in txt[pos..lim) for an ASCII case-insensitive match to target-lc.
# local
def acr_net__dns_hosts_line_match_p(txt: str, pos: int, lim: int, target_lc: str, tlen: int) -> bool:
    p0 = acr_net__dns_skip_ws(txt, pos, lim)
    if (p0 >= lim):
        return None
    else:
        p1 = acr_net__dns_scan_tok(txt, p0, lim)
        if (al_num_eq(al_wrap((p1 - p0)), tlen) and
            al_truthy(acr_net__dns_ascii_eq_lc_p(txt, p0, target_lc, 0, tlen))):
            return True
        else:
            return acr_net__dns_hosts_line_match_p(txt, p1, lim, target_lc, tlen)

# Scan /etc/hosts lines collecting all IP addresses matching target-lc without allocating on skipped lines.
# local
def acr_net__dns_hosts_loop(txt: str, pos: int, n: int, target_lc: str, tlen: int, acc: list[str]) -> list[str]:
    if (pos >= n):
        return reverse(acc)
    else:
        nl = acr_net__dns_find_nl(txt, pos, n)
        lim = acr_net__dns_strip_comment(txt, pos, nl, None)
        next_pos = (al_wrap((nl + 1)) if (nl < n) else n)
        ip0 = acr_net__dns_skip_ws(txt, pos, lim)
        if (ip0 >= lim):
            return acr_net__dns_hosts_loop(txt, next_pos, n, target_lc, tlen, acc)
        else:
            ip1 = acr_net__dns_scan_tok(txt, ip0, lim)
            if ((ip1 < lim) and
                al_truthy(acr_net__dns_hosts_line_match_p(txt, ip1, lim, target_lc, tlen)) and
                (al_truthy(acr_net__ipv4_lit_range_p(txt, ip0, ip1)) or
                    al_truthy(acr_net__ipv6_lit_range_p(txt, ip0, ip1)))):
                ip = al_sub(txt, ip0, ip1)
                if al_truthy(acr_net__dns_str_mem_p(ip, acc)):
                    return acr_net__dns_hosts_loop(txt, next_pos, n, target_lc, tlen, acc)
                else:
                    return acr_net__dns_hosts_loop(txt, next_pos, n, target_lc, tlen, cons(ip, acc))
            else:
                return acr_net__dns_hosts_loop(txt, next_pos, n, target_lc, tlen, acc)

# Look up host in /etc/hosts via ACR dirty read-file, returning matching IP strings or nil.
# local
# !caps: (!fs-ro !try)
def acr_net__dns_lookup_hosts(host: str) -> list[str]:
    txt = acr_net__dns_read_file_safe("/etc/hosts")
    if al_num_eq(al_len(txt), 0):
        return None
    else:
        hlen = al_len(host)
        lc = (string_downcase(host) if al_truthy(acr_net__dns_has_upper_p(host, 0, hlen)) else host)
        return acr_net__dns_hosts_loop(txt, 0, al_len(txt), lc, hlen, None)

# Scan /etc/resolv.conf lines collecting valid nameserver IP strings without allocating on skipped lines.
# local
def acr_net__dns_resolv_loop(txt: str, pos: int, n: int, acc: list[str]) -> list[str]:
    if (pos >= n):
        return reverse(acc)
    else:
        nl = acr_net__dns_find_nl(txt, pos, n)
        lim = acr_net__dns_strip_comment(txt, pos, nl, True)
        next_pos = (al_wrap((nl + 1)) if (nl < n) else n)
        k0 = acr_net__dns_skip_ws(txt, pos, lim)
        if (k0 >= lim):
            return acr_net__dns_resolv_loop(txt, next_pos, n, acc)
        else:
            k1 = acr_net__dns_scan_tok(txt, k0, lim)
            if (al_num_eq(al_wrap((k1 - k0)), 10) and al_truthy(string_eq_at(txt, k0, "nameserver"))):
                v0 = acr_net__dns_skip_ws(txt, k1, lim)
                if (v0 >= lim):
                    return acr_net__dns_resolv_loop(txt, next_pos, n, acc)
                else:
                    v1 = acr_net__dns_scan_tok(txt, v0, lim)
                    if (al_truthy(acr_net__ipv4_lit_range_p(txt, v0, v1)) or
                        al_truthy(acr_net__ipv6_lit_range_p(txt, v0, v1))):
                        ip = al_sub(txt, v0, v1)
                        if al_truthy(acr_net__dns_str_mem_p(ip, acc)):
                            return acr_net__dns_resolv_loop(txt, next_pos, n, acc)
                        else:
                            return acr_net__dns_resolv_loop(txt, next_pos, n, cons(ip, acc))
                    else:
                        return acr_net__dns_resolv_loop(txt, next_pos, n, acc)
            else:
                return acr_net__dns_resolv_loop(txt, next_pos, n, acc)

# Parse nameserver IPs from /etc/resolv.conf via ACR dirty read-file.
# local
# !caps: (!fs-ro !try)
def acr_net__dns_parse_resolv_conf() -> list[str]:
    txt = acr_net__dns_read_file_safe("/etc/resolv.conf")
    if al_num_eq(al_len(txt), 0):
        return None
    else:
        return acr_net__dns_resolv_loop(txt, 0, al_len(txt), None)

# Read an unsigned 16-bit big-endian integer from pkt at byte offset off.
# local
def acr_net__dns_read_u16(pkt: str, off: int) -> int:
    return (al_wrap((al_at(pkt, off) << 8)) | al_at(pkt, al_wrap((off + 1))))

# Return t iff s[pos..end) contains no NUL, ASCII control characters, whitespace, or DEL.
# local
def acr_net__dns_bytes_clean_p(s: str, pos: int, end: int) -> bool:
    if (pos >= end):
        return True
    else:
        c = al_at(s, pos)
        if ((c <= 32) or al_num_eq(c, 127)):
            return None
        else:
            return acr_net__dns_bytes_clean_p(s, al_wrap((pos + 1)), end)

# Encode dot-separated hostname labels into RFC-1035 wire QNAME chunks, rejecting empty or control bytes.
# local
def acr_net__dns_encode_labels(s: str, pos: int, n: int, acc: list[str]) -> str | None:
    if (pos >= n):
        return bytes_concat(reverse(cons(bytes_byte(0), acc)))
    else:
        dot0 = bytes_find_byte(s, pos, 46)
        dot = (dot0 if ((dot0 >= 0) and (dot0 < n)) else -1)
        end = (n if (dot < 0) else dot)
        llen = al_wrap((end - pos))
        if ((llen <= 0) or (llen > 63) or (not al_truthy(acr_net__dns_bytes_clean_p(s, pos, end)))):
            return None
        else:
            acc1 = cons(al_sub(s, pos, end), cons(bytes_byte(llen), acc))
            if (dot < 0):
                return bytes_concat(reverse(cons(bytes_byte(0), acc1)))
            else:
                return acr_net__dns_encode_labels(s, al_wrap((dot + 1)), n, acc1)

# Encode host into an RFC-1035 wire QNAME, returning nil on invalid hostname, empty labels, or control bytes.
# local
def acr_net__dns_encode_qname(host: str) -> str | None:
    n0 = al_len(host)
    n = (al_wrap((n0 - 1)) if ((n0 > 0) and al_num_eq(al_at(host, al_wrap((n0 - 1))), 46)) else n0)
    if ((n <= 0) or (n > 253) or al_num_eq(al_at(host, al_wrap((n - 1))), 46)):
        return None
    else:
        return acr_net__dns_encode_labels(host, 0, n, None)

# Build a complete RFC-1035 standard recursive DNS query packet (RD=1, QDCOUNT=1) from an encoded qname.
# local
def acr_net__dns_build_query_qname(txid: int, qname: str, qtype: int) -> str:
    hdr0 = bytes_u32((((txid >> 8) & 255) | (al_wrap(((txid & 255) << 8)) | 65536)))
    hdr1 = bytes_u64(256)
    tail_2 = bytes_u32((((qtype >> 8) & 255) | (al_wrap(((qtype & 255) << 8)) | 16777216)))
    return (hdr0 + hdr1 + qname + tail_2)

# Validate a DNS name chain at off with segment lower bound base, cumulative wire length nlen <= 255,
# and strictly backward compression pointers (12 <= ptr < base, max 16 hops) preventing loops and forward jumps.
# local
def acr_net__dns_validate_name(pkt: str, off: int, base: int, plen: int, nlen: int, jumps: int) -> bool:
    if ((off < 12) or (off >= plen) or (jumps > 16)):
        return None
    else:
        b = al_at(pkt, off)
        if al_num_eq(b, 0):
            return al_bool((al_wrap((nlen + 1)) <= 255))
        elif al_num_eq((b & 192), 192):
            if (al_wrap((off + 1)) >= plen):
                return None
            else:
                ptr = (al_wrap(((b & 63) << 8)) | al_at(pkt, al_wrap((off + 1))))
                if ((ptr < 12) or (ptr >= base)):
                    return None
                else:
                    return acr_net__dns_validate_name(pkt, ptr, ptr, plen, nlen, al_wrap((jumps + 1)))
        elif al_num_eq((b & 192), 0):
            nlen1 = al_wrap((al_wrap((nlen + 1)) + b))
            next = al_wrap((al_wrap((off + 1)) + b))
            if ((nlen1 > 254) or (next >= plen)):
                return None
            else:
                return acr_net__dns_validate_name(pkt, next, base, plen, nlen1, jumps)
        else:
            return None

# Skip an RFC-1035 domain name starting at off (segment start base, cumulative wire length nlen <= 255),
# rejecting forward/header/looping compression pointers and truncated labels. Returns next offset or -1.
# local
def acr_net__dns_skip_name(pkt: str, off: int, base: int, plen: int, nlen: int) -> int:
    if ((off < 12) or (off >= plen)):
        return -1
    else:
        b = al_at(pkt, off)
        if al_num_eq(b, 0):
            if (al_wrap((nlen + 1)) <= 255):
                return al_wrap((off + 1))
            else:
                return -1
        elif al_num_eq((b & 192), 192):
            if (al_wrap((off + 1)) >= plen):
                return -1
            else:
                ptr = (al_wrap(((b & 63) << 8)) | al_at(pkt, al_wrap((off + 1))))
                if ((ptr < 12) or (ptr >= base)):
                    return -1
                elif al_truthy(acr_net__dns_validate_name(pkt, ptr, ptr, plen, nlen, 1)):
                    return al_wrap((off + 2))
                else:
                    return -1
        elif al_num_eq((b & 192), 0):
            nlen1 = al_wrap((al_wrap((nlen + 1)) + b))
            next = al_wrap((al_wrap((off + 1)) + b))
            if ((nlen1 > 254) or (next >= plen)):
                return -1
            else:
                return acr_net__dns_skip_name(pkt, next, base, plen, nlen1)
        else:
            return -1

# Compare rem label bytes in pkt[po..) and qname[qo..) ASCII case-insensitively.
# local
def acr_net__dns_label_eq_ci_p(pkt: str, po: int, qname: str, qo: int, rem: int) -> bool:
    if (rem <= 0):
        return True
    else:
        a0 = al_at(pkt, po)
        b0 = al_at(qname, qo)
        a = (al_wrap((a0 + 32)) if ((a0 >= 65) and (a0 <= 90)) else a0)
        b = (al_wrap((b0 + 32)) if ((b0 >= 65) and (b0 <= 90)) else b0)
        if al_num_eq(a, b):
            return acr_net__dns_label_eq_ci_p(pkt, al_wrap((po + 1)), qname, al_wrap((qo + 1)), al_wrap((rem - 1)))
        else:
            return None

# Verify that the uncompressed Question QNAME at pkt[off..plen) matches wire qname case-insensitively.
# Returns the byte offset immediately after the Question QNAME, or -1 on mismatch or truncation.
# local
def acr_net__dns_match_qname(pkt: str, off: int, plen: int, qname: str, qoff: int, qlen: int) -> int:
    if ((qoff >= qlen) or (off >= plen)):
        return -1
    else:
        qb = al_at(qname, qoff)
        pb = al_at(pkt, off)
        if (not al_num_eq(qb, pb)):
            return -1
        elif al_num_eq(qb, 0):
            if al_num_eq(al_wrap((qoff + 1)), qlen):
                return al_wrap((off + 1))
            else:
                return -1
        elif ((al_wrap((al_wrap((qoff + 1)) + qb)) > qlen) or (al_wrap((al_wrap((off + 1)) + pb)) >= plen)):
            return -1
        elif (not al_truthy(acr_net__dns_label_eq_ci_p(pkt, al_wrap((off + 1)), qname, al_wrap((qoff + 1)), qb))):
            return -1
        else:
            return acr_net__dns_match_qname(pkt, al_wrap((al_wrap((off + 1)) + pb)), plen, qname, al_wrap((al_wrap((qoff + 1)) + qb)), qlen)

# Format 4 bytes of A-record RDATA at pkt[off..off+4) as dotted-decimal IPv4 string.
# local
def acr_net__dns_fmt_ipv4_rdata(pkt: str, off: int) -> str:
    return (str(al_at(pkt, off)) + "." + str(al_at(pkt, al_wrap((off + 1)))) + "." + str(al_at(pkt, al_wrap((off + 2)))) + "." + str(al_at(pkt, al_wrap((off + 3)))))

# Map a 4-bit nibble 0..15 to its lowercase ASCII hex byte code.
# local
def acr_net__dns_hex_nib(nib: int) -> int:
    if (nib < 10):
        return al_wrap((48 + nib))
    else:
        return al_wrap((87 + nib))

# Format a 16-bit integer v in lowercase hexadecimal without leading zeros using at most one slice.
# local
def acr_net__dns_hex16(v: int) -> str:
    if (v < 16):
        return bytes_byte(acr_net__dns_hex_nib(v))
    else:
        c0 = acr_net__dns_hex_nib(((v >> 12) & 15))
        c1 = acr_net__dns_hex_nib(((v >> 8) & 15))
        c2 = acr_net__dns_hex_nib(((v >> 4) & 15))
        c3 = acr_net__dns_hex_nib((v & 15))
        w4 = bytes_u32((c0 | (al_wrap((c1 << 8)) | (al_wrap((c2 << 16)) | al_wrap((c3 << 24))))))
        if (v >= 4096):
            return w4
        elif (v >= 256):
            return al_sub(w4, 1, 4)
        else:
            return al_sub(w4, 2, 4)

# Drop k leading elements from a list of 16-bit words.
# local
def acr_net__dns_drop_words(ws: list[int], k: int) -> list[int]:
    if ((k <= 0) or (ws is None)):
        return ws
    else:
        return acr_net__dns_drop_words(tail(ws), al_wrap((k - 1)))

# Extract the 8 big-endian 16-bit groups of an AAAA record at pkt[off..off+16).
# local
def acr_net__dns_ipv6_words(pkt: str, off: int, i: int, acc: list[int]) -> list[int]:
    if (i >= 8):
        return reverse(acc)
    else:
        return acr_net__dns_ipv6_words(pkt, off, al_wrap((i + 1)), cons(acr_net__dns_read_u16(pkt, al_wrap((off + al_wrap((i * 2))))), acc))

# Find the longest zero-word run of length >= 2 in ws, returning (cons best-pos best-len).
# local
def acr_net__dns_ipv6_best_run(ws: list[int], i: int, cur_pos: int, cur_len: int, best_pos: int, best_len: int) -> AcrNet__ParsePosVal:
    if (ws is None):
        return cons(best_pos, best_len)
    elif al_num_eq(head(ws), 0):
        cp = (i if (cur_pos < 0) else cur_pos)
        cl = al_wrap((cur_len + 1))
        better = (al_bool((cl >= 2)) and al_bool((cl > best_len)))
        return acr_net__dns_ipv6_best_run(tail(ws), al_wrap((i + 1)), cp, cl, (cp if al_truthy(better) else best_pos), (cl if al_truthy(better) else best_len))
    else:
        return acr_net__dns_ipv6_best_run(tail(ws), al_wrap((i + 1)), -1, 0, best_pos, best_len)

# Emit canonical RFC-5952 IPv6 text chunks from remaining 16-bit groups starting at index i.
# local
def acr_net__dns_fmt_ipv6_loop(ws: list[int], i: int, bpos: int, blen: int, acc: list[str]) -> str:
    if ((i >= 8) or (ws is None)):
        return bytes_concat(reverse(acc))
    elif ((blen >= 2) and al_num_eq(i, bpos)):
        return acr_net__dns_fmt_ipv6_loop(acr_net__dns_drop_words(ws, blen), al_wrap((i + blen)), bpos, blen, cons("::", acc))
    else:
        need_sep = (al_bool((i > 0)) and al_bool((not ((blen >= 2) and al_num_eq(i, al_wrap((bpos + blen)))))))
        grp = acr_net__dns_hex16(head(ws))
        acc1 = (cons(grp, cons(":", acc)) if al_truthy(need_sep) else cons(grp, acc))
        return acr_net__dns_fmt_ipv6_loop(tail(ws), al_wrap((i + 1)), bpos, blen, acc1)

# Format 16 bytes of AAAA-record RDATA at pkt[off..off+16) as a canonical IPv6 string.
# local
def acr_net__dns_fmt_ipv6_rdata(pkt: str, off: int) -> str:
    ws = acr_net__dns_ipv6_words(pkt, off, 0, None)
    br = acr_net__dns_ipv6_best_run(ws, 0, -1, 0, -1, 0)
    return acr_net__dns_fmt_ipv6_loop(ws, 0, head(br), tail(br), None)

# Skip and validate rem Authority/Additional RRs starting at off, returning next offset or -1 on error.
# local
def acr_net__dns_skip_rrs(pkt: str, off: int, plen: int, rem: int) -> int:
    if (rem <= 0):
        return off
    else:
        off1 = acr_net__dns_skip_name(pkt, off, off, plen, 0)
        if ((off1 < 0) or (al_wrap((off1 + 10)) > plen)):
            return -1
        else:
            rdlen = acr_net__dns_read_u16(pkt, al_wrap((off1 + 8)))
            next = al_wrap((al_wrap((off1 + 10)) + rdlen))
            if (next > plen):
                return -1
            else:
                return acr_net__dns_skip_rrs(pkt, next, plen, al_wrap((rem - 1)))

# Parse rem DNS answer RRs starting at off, returning (cons next-off ips) or nil on any malformed RR.
# Rejects truncated RRs, bad names, and IN A / AAAA records with invalid RDLENGTH.
# local
def acr_net__dns_parse_answers(pkt: str, off: int, plen: int, rem: int, want_qtype: int, acc: list[str]) -> AcrNet__DnsAnswersRes | None:
    if (rem <= 0):
        return cons(off, reverse(acc))
    else:
        off1 = acr_net__dns_skip_name(pkt, off, off, plen, 0)
        if ((off1 < 0) or (al_wrap((off1 + 10)) > plen)):
            return None
        else:
            rtype = acr_net__dns_read_u16(pkt, off1)
            rclass = acr_net__dns_read_u16(pkt, al_wrap((off1 + 2)))
            rdlen = acr_net__dns_read_u16(pkt, al_wrap((off1 + 8)))
            rdata = al_wrap((off1 + 10))
            next = al_wrap((rdata + rdlen))
            if (next > plen):
                return None
            elif (al_num_eq(rclass, 1) and al_num_eq(rtype, 1) and (not al_num_eq(rdlen, 4))):
                return None
            elif (al_num_eq(rclass, 1) and al_num_eq(rtype, 28) and (not al_num_eq(rdlen, 16))):
                return None
            else:
                acc1 = ((
                    lambda ip:
                        (acc if al_truthy(acr_net__dns_str_mem_p(ip, acc)) else cons(ip, acc))
                )(acr_net__dns_fmt_ipv4_rdata(pkt, rdata)) if (al_num_eq(rclass, 1) and
                    al_num_eq(rtype, 1) and
                    (al_num_eq(want_qtype, 0) or al_num_eq(want_qtype, 1))) else ((
                    lambda ip:
                        (acc if al_truthy(acr_net__dns_str_mem_p(ip, acc)) else cons(ip, acc))
                )(acr_net__dns_fmt_ipv6_rdata(pkt, rdata)) if (al_num_eq(rclass, 1) and
                    al_num_eq(rtype, 28) and
                    (al_num_eq(want_qtype, 0) or al_num_eq(want_qtype, 28))) else acc))
                return acr_net__dns_parse_answers(pkt, next, plen, al_wrap((rem - 1)), want_qtype, acc1)

# Parse an RFC-1035 DNS response packet, returning (cons 'ok ips) on matching txid or nil on mismatch.
# Rejects non-zero OPCODE/RCODE, TC=1, QDCOUNT > 1, mismatched questions, impossible header counts,
# and truncated or malformed Answer, Authority, or Additional RRs.
# local
def acr_net__dns_parse_response(pkt: str, expected_txid: int, expected_qname: str, want_qtype: int) -> AcrNet__DnsParsedResp | None:
    plen = al_len(pkt)
    if (plen < 12):
        return None
    else:
        txid = acr_net__dns_read_u16(pkt, 0)
        flags = acr_net__dns_read_u16(pkt, 2)
        if ((not al_num_eq(txid, expected_txid)) or al_num_eq((flags & 32768), 0)):
            return None
        elif ((not al_num_eq((flags & 30720), 0)) or
            (not al_num_eq((flags & 15), 0)) or
            (not al_num_eq((flags & 512), 0))):
            return cons(sym("ok"), None)
        else:
            qdcount = acr_net__dns_read_u16(pkt, 4)
            ancount = acr_net__dns_read_u16(pkt, 6)
            nscount = acr_net__dns_read_u16(pkt, 8)
            arcount = acr_net__dns_read_u16(pkt, 10)
            aoff = (
                (
                    lambda qend:
                        (
                            -1
                            if ((qend < 0) or (al_wrap((qend + 4)) > plen))
                            else (
                                lambda qtype, qclass:
                                    (
                                        al_wrap((qend + 4))
                                        if (al_num_eq(qclass, 1) and (al_num_eq(want_qtype, 0) or al_num_eq(qtype, want_qtype)))
                                        else -1
                                    )
                            )(acr_net__dns_read_u16(pkt, qend), acr_net__dns_read_u16(pkt, al_wrap((qend + 2))))
                        )
                )(acr_net__dns_match_qname(pkt, 12, plen, expected_qname, 0, al_len(expected_qname)))
                if al_num_eq(qdcount, 1)
                else -1
            )
            total_rrs = al_wrap((ancount + al_wrap((nscount + arcount))))
            if ((aoff < 0) or (al_wrap((total_rrs * 11)) > al_wrap((plen - aoff)))):
                return cons(sym("ok"), None)
            else:
                ans = acr_net__dns_parse_answers(pkt, aoff, plen, ancount, want_qtype, None)
                if (ans is None):
                    return cons(sym("ok"), None)
                elif (acr_net__dns_skip_rrs(pkt, head(ans), plen, al_wrap((nscount + arcount))) < 0):
                    return cons(sym("ok"), None)
                else:
                    return cons(sym("ok"), tail(ans))

# Parse one hexadecimal value in s[pos..end) into an i64.
# local
def acr_net__dns_parse_hex_val(s: str, pos: int, end: int, acc: int) -> int:
    if (pos >= end):
        return acc
    else:
        c = al_at(s, pos)
        d = (al_wrap((c - 48)) if ((c >= 48) and (c <= 57)) else (al_wrap((c - 87)) if ((c >= 97) and (c <= 102)) else al_wrap((c - 55))))
        return acr_net__dns_parse_hex_val(s, al_wrap((pos + 1)), end, (al_wrap((acc << 4)) | d))

# Prepend n zero 16-bit words onto acc.
# local
def acr_net__dns_prepend_zeros(n: int, acc: list[int]) -> list[int]:
    if (n <= 0):
        return acc
    else:
        return acr_net__dns_prepend_zeros(al_wrap((n - 1)), cons(0, acc))

# Parse a dotted-decimal IPv4 tail starting at pos into two 16-bit big-endian words.
# local
def acr_net__dns_parse_ipv4_words(s: str, pos: int, n: int) -> list[int]:
    r0 = acr_net__ipv4_parse_oct(s, pos, n, 0, 0)
    if (r0 is None):
        return [0, 0]
    else:
        r1 = acr_net__ipv4_parse_oct(s, al_wrap((head(r0) + 1)), n, 0, 0)
        if (r1 is None):
            return [0, 0]
        else:
            r2 = acr_net__ipv4_parse_oct(s, al_wrap((head(r1) + 1)), n, 0, 0)
            if (r2 is None):
                return [0, 0]
            else:
                r3 = acr_net__ipv4_parse_oct(s, al_wrap((head(r2) + 1)), n, 0, 0)
                if (r3 is None):
                    return [0, 0]
                else:
                    return [(al_wrap((tail(r0) << 8)) | tail(r1)), (al_wrap((tail(r2) << 8)) | tail(r3))]

# Parse colon-separated IPv6 groups in s[pos..n) into (cons head-words-rev tail-words-rev).
# local
def acr_net__dns_parse_ipv6_groups(s: str, pos: int, n: int, in_tail: bool, head_2: list[int], tail_2: list[int]) -> tuple[list[int], list[int]]:
    if (pos >= n):
        return cons(head_2, tail_2)
    else:
        npos = acr_net__ipv6_scan_hex_end(s, pos, n, 0)
        if (npos < 0):
            return cons(head_2, tail_2)
        elif ((npos < n) and al_num_eq(al_at(s, npos), 46)):
            ws = acr_net__dns_parse_ipv4_words(s, pos, n)
            w0 = nth(0, ws)
            w1 = nth(1, ws)
            if al_truthy(in_tail):
                return cons(head_2, cons(w1, cons(w0, tail_2)))
            else:
                return cons(cons(w1, cons(w0, head_2)), tail_2)
        else:
            w = acr_net__dns_parse_hex_val(s, pos, npos, 0)
            head1 = (head_2 if al_truthy(in_tail) else cons(w, head_2))
            tail1 = (cons(w, tail_2) if al_truthy(in_tail) else tail_2)
            if (npos >= n):
                return cons(head1, tail1)
            elif ((al_wrap((npos + 1)) < n) and al_num_eq(al_at(s, al_wrap((npos + 1))), 58)):
                return acr_net__dns_parse_ipv6_groups(s, al_wrap((npos + 2)), n, True, head1, tail1)
            else:
                return acr_net__dns_parse_ipv6_groups(s, al_wrap((npos + 1)), n, in_tail, head1, tail1)

# Canonicalize a validated nameserver literal into rt_acr_fmt_ipv4 / rt_acr_fmt_ipv6 form
# without re-validating or allocating when already canonical (e.g. "127.0.0.1", "::1", "::").
# local
def acr_net__dns_canonical_ip(ip: str, is_v4: bool, is_v6: bool) -> str:
    if al_equal(ip, "localhost"):
        return "127.0.0.1"
    elif al_truthy(is_v4):
        n = al_len(ip)
        if al_truthy(acr_net__ipv4_canonical_p(ip, 0, n, True)):
            return ip
        else:
            os = acr_net__ipv4_octets(ip, 0, n, None)
            return (str(nth(0, os)) + "." + str(nth(1, os)) + "." + str(nth(2, os)) + "." + str(nth(3, os)))
    elif (not al_truthy(is_v6)):
        return ip
    elif (al_equal(ip, "::1") or al_equal(ip, "::")):
        return ip
    else:
        n = al_len(ip)
        starts_dc = (
            al_bool((n >= 2)) and
            (al_bool(al_num_eq(al_at(ip, 0), 58)) and al_bool(al_num_eq(al_at(ip, 1), 58)))
        )
        parsed = (
            acr_net__dns_parse_ipv6_groups(ip, 2, n, True, None, None)
            if al_truthy(starts_dc)
            else acr_net__dns_parse_ipv6_groups(ip, 0, n, None, None, None)
        )
        head_2 = reverse(head(parsed))
        tail_2 = reverse(tail(parsed))
        zcnt = al_wrap((8 - al_wrap((al_len(head_2) + al_len(tail_2)))))
        ws = append(head_2, acr_net__dns_prepend_zeros(zcnt, tail_2))
        br = acr_net__dns_ipv6_best_run(ws, 0, -1, 0, -1, 0)
        return acr_net__dns_fmt_ipv6_loop(ws, 0, head(br), tail(br), None)

# Clamp a positive millisecond timeout to [1, 86400000] (24h) so ns conversion never overflows 61-bit fixnums.
# local
def acr_net__dns_clamp_timeout(timeout_ms: int, default_ms: int) -> int:
    if (timeout_ms <= 0):
        return default_ms
    elif (timeout_ms > 86400000):
        return 86400000
    else:
        return timeout_ms

# Receive loop on UDP fd waiting for a matching DNS response before deadline-ns.
# Accepts only datagrams from server-ip:server-port; counts skips-left only on bad packets from
# the queried server so spoofed traffic from unrelated ports cannot abort the query early.
# local
# !caps: !io
def acr_net__dns_recv_loop(fd: int, txid: int, qname: str, qtype: int, server_ip: str, server_port: int, deadline_ns: int, skips_left: int) -> list[str]:
    now = sys_time_ns()
    rem_ns = al_wrap((deadline_ns - now))
    if ((rem_ns <= 0) or (skips_left <= 0)):
        return None
    else:
        rem_ms0 = al_wrap((al_wrap((rem_ns + 999999)) // 1000000))
        rem_ms = (1 if (rem_ms0 < 1) else rem_ms0)
        rec = acr_net__acr_udp_recv_from_opt(fd, 4096, rem_ms)
        if (rec is None):
            return None
        else:
            peer_ip = nth(1, rec)
            peer_port = nth(2, rec)
            if ((not al_equal(peer_ip, server_ip)) or (not al_num_eq(peer_port, server_port))):
                return acr_net__dns_recv_loop(fd, txid, qname, qtype, server_ip, server_port, deadline_ns, skips_left)
            else:
                parsed = acr_net__dns_parse_response(head(rec), txid, qname, qtype)
                if pairp(parsed):
                    return tail(parsed)
                else:
                    return acr_net__dns_recv_loop(fd, txid, qname, qtype, server_ip, server_port, deadline_ns, al_wrap((skips_left - 1)))

# Send one non-blocking RFC-1035 DNS query (qtype 1=A, 28=AAAA) to server-ip:server-port over UDP.
# Returns a list of resolved IP strings, or nil on timeout/NXDOMAIN/malformed input or response.
# !caps: !io
def acr_net__acr_dns_query_server(host: str, server_ip: str, server_port: int, qtype: int, timeout_ms: int) -> list[str]:
    if ((server_port < 1) or (server_port > 65535) or (qtype < 0) or (qtype > 65535)):
        return None
    else:
        is_v4 = acr_net__ipv4_literal_p(server_ip)
        is_v6 = (None if al_truthy(is_v4) else acr_net__ipv6_literal_p(server_ip))
        srv_ok = (
            is_v4
            if al_truthy(is_v4)
            else (is_v6 if al_truthy(is_v6) else al_equal(server_ip, "localhost"))
        )
        if (not al_truthy(srv_ok)):
            return None
        else:
            qname = acr_net__dns_encode_qname(host)
            if (qname is None):
                return None
            else:
                tmo = acr_net__dns_clamp_timeout(timeout_ms, 2000)
                now = sys_time_ns()
                txid0 = (((now >> 4) | (now >> 20)) & 65535)
                txid = (1 if al_num_eq(txid0, 0) else txid0)
                pkt = acr_net__dns_build_query_qname(txid, qname, qtype)
                canon_srv = acr_net__dns_canonical_ip(server_ip, is_v4, is_v6)
                bind_host = ("::" if al_truthy(is_v6) else "0.0.0.0")
                bp = acr_net__acr_udp_bind_opt(bind_host, 0)
                if (bp is None):
                    return None
                else:
                    fd = head(bp)
                    sent = acr_net__acr_udp_send_to_opt(fd, canon_srv, server_port, pkt, tmo)
                    if ((sent is None) or (not al_num_eq(sent, al_len(pkt)))):
                        acr_net__acr_udp_close(fd)
                        return None
                    else:
                        res = acr_net__dns_recv_loop(fd, txid, qname, qtype, canon_srv, server_port, al_wrap((sys_time_ns() + al_wrap((tmo * 1000000)))), 256)
                        acr_net__acr_udp_close(fd)
                        return res

# Collect elements of ys not present in xs or acc (in reverse order).
# local
def acr_net__dns_merge_filter(xs: list[str], ys: list[str], acc: list[str]) -> list[str]:
    if (ys is None):
        return reverse(acc)
    elif (al_truthy(acr_net__dns_str_mem_p(head(ys), xs)) or
        al_truthy(acr_net__dns_str_mem_p(head(ys), acc))):
        return acr_net__dns_merge_filter(xs, tail(ys), acc)
    else:
        return acr_net__dns_merge_filter(xs, tail(ys), cons(head(ys), acc))

# Append elements of ys not already in xs (preserving order in linear time).
# local
def acr_net__dns_merge_ips(xs: list[str], ys: list[str]) -> list[str]:
    if (ys is None):
        return xs
    elif (xs is None):
        return acr_net__dns_merge_filter(None, ys, None)
    else:
        extra = acr_net__dns_merge_filter(xs, ys, None)
        if (extra is None):
            return xs
        else:
            return append(xs, extra)

# Split remaining budget rem-ns evenly across slots without overflowing 61-bit fixnums.
# local
def acr_net__dns_slot_timeout_ms(rem_ns: int, slots: int) -> int:
    rem_ms = al_wrap((al_wrap((rem_ns + 999999)) // 1000000))
    s = (1 if (slots < 1) else slots)
    per = al_wrap((al_wrap((rem_ms + al_wrap((s - 1)))) // s))
    if (per < 1):
        return 1
    else:
        return per

# Query a list of /etc/resolv.conf nameservers for A and AAAA records until one succeeds,
# splitting the remaining timeout budget across all remaining servers so failover can proceed.
# local
# !caps: !io
def acr_net__dns_try_servers(host: str, servers: list[str], deadline_ns: int) -> list[str]:
    if (servers is None):
        return None
    else:
        rem_ns = al_wrap((deadline_ns - sys_time_ns()))
        if (rem_ns <= 0):
            return None
        else:
            nsrv = al_len(servers)
            slots4 = al_wrap((nsrv * 2))
            per_ms = acr_net__dns_slot_timeout_ms(rem_ns, slots4)
            srv = head(servers)
            ips4 = acr_net__acr_dns_query_server(host, srv, 53, 1, per_ms)
            rem2_ns = al_wrap((deadline_ns - sys_time_ns()))
            slots6 = al_wrap((slots4 - 1))
            ips6 = (
                acr_net__acr_dns_query_server(host, srv, 53, 28, acr_net__dns_slot_timeout_ms(rem2_ns, slots6))
                if (rem2_ns > 0)
                else None
            )
            merged = acr_net__dns_merge_ips(ips4, ips6)
            if pairp(merged):
                return merged
            else:
                return acr_net__dns_try_servers(host, tail(servers), deadline_ns)

# Resolve host to a list of IPv4/IPv6 address strings without blocking OS worker threads.
# Checks: (1) direct IPv4/IPv6 literal, (2) /etc/hosts, (3) RFC-1035 UDP queries to /etc/resolv.conf.
# !caps: (!io !fs-ro !try)
def acr_net__acr_dns_resolve(host: str, timeout_ms: int) -> list[str]:
    hlen = al_len(host)
    if ((hlen <= 0) or (hlen > 254) or (not al_truthy(acr_net__dns_bytes_clean_p(host, 0, hlen)))):
        return None
    elif (al_truthy(acr_net__ipv4_literal_p(host)) or al_truthy(acr_net__ipv6_literal_p(host))):
        return [host]
    else:
        from_hosts = acr_net__dns_lookup_hosts(host)
        if pairp(from_hosts):
            return from_hosts
        else:
            servers = acr_net__dns_parse_resolv_conf()
            if (servers is None):
                return None
            else:
                tmo = acr_net__dns_clamp_timeout(timeout_ms, 3000)
                return acr_net__dns_try_servers(host, servers, al_wrap((sys_time_ns() + al_wrap((tmo * 1000000)))))

# Zero-copy transfer spec #(op path a b head): __acr_rt_tcp_sendfile takes op 1 (write head, then
# sendfile b bytes of path from offset a); __acr_rt_tcp_write accepts op 2 (splice b bytes from TCP
# handle a) and op 3 (probe io_uring) in place of bytes.
type AcrNet__XferSpec = tuple[int, str, int, int, str]

# Zero-copy send of count bytes (count < 0 = to EOF) of regular file path from byte offset onto TCP
# socket fd via sendfile(2), with one timeout-ms deadline for the whole transfer (< 0 infinite).
# Returns bytes sent (fewer only if the file shrank meanwhile), or nil when path cannot be opened as a
# regular file holding count bytes past offset (nothing is sent then), or the socket fails, times
# out or the actor is killed. FIFOs and devices are rejected without blocking; cold files may still
# block the worker on disk reads, as with any sendfile(2) server.
# !caps: (!io !fs-ro)
def acr_net__acr_net_sendfile(fd: int, path: str, offset: int, count: int, timeout_ms: int) -> int | None:
    return acr_net__acr_net_sendfile_with_head(fd, "", path, offset, count, timeout_ms)

# Like acr-net-sendfile, but first writes head (e.g. HTTP response headers) corked with MSG_MORE so
# it shares packets with the file bytes. head is only written once path proved to be a regular file
# holding count bytes past offset. Returns head length plus file bytes sent, or nil.
# !caps: (!io !fs-ro)
def acr_net__acr_net_sendfile_with_head(fd: int, head_2: str, path: str, offset: int, count: int, timeout_ms: int) -> int | None:
    r = acr_net__acr_net_sendfile_status(fd, head_2, path, offset, count, timeout_ms)
    if ((not (r is None)) and (r < 0)):
        return None
    else:
        return r

# Like acr-net-sendfile-with-head, but tells a file that cannot be served apart from a socket failure:
# returns head length plus file bytes sent, -1 when path is not a regular file holding count bytes past
# offset (or the total would not fit a fixnum) and nothing was written, so the caller may still send an
# error response, or nil when the socket fails, times out or the actor is killed.
# !caps: (!io !fs-ro)
def acr_net__acr_net_sendfile_status(fd: int, head_2: str, path: str, offset: int, count: int, timeout_ms: int) -> int | None:
    if ((offset < 0) or al_num_eq(al_len(path), 0)):
        return -1
    else:
        return acr_net____acr_rt_tcp_sendfile(fd, [1, path, offset, count, head_2], timeout_ms)

# Zero-copy relay of up to count bytes (count < 0 = until EOF) from TCP socket src-fd onto TCP socket
# dst-fd through a kernel pipe via splice(2), with one timeout-ms deadline for the whole relay (< 0
# infinite). Closing either socket ends the relay. Returns bytes delivered (fewer when src-fd reached
# EOF first), or nil on error, timeout or a kill of the relaying actor.
# !caps: !io
def acr_net__acr_net_splice(src_fd: int, dst_fd: int, count: int, timeout_ms: int) -> int | None:
    if al_num_eq(src_fd, dst_fd):
        return None
    else:
        return acr_net____acr_rt_tcp_write(dst_fd, [2, "", src_fd, count, ""], timeout_ms)

# Probe whether the kernel grants io_uring rings to this process: 1 when it does, else the negative
# errno io_uring_setup(2) returned (-38 ENOSYS, -1 EPERM under a sysctl/seccomp policy, ...).
# This does not select the backend; use acr-net-uring-shards to check what is running.
# !caps: !io
def acr_net__acr_net_uring_probe() -> int:
    r = acr_net____acr_rt_tcp_write(0, [3, "", 0, 0, ""], 0)
    if (r is None):
        return -38
    else:
        return r

# Count active io_uring shards without initializing the reactor (0 = inactive or all epoll).
# !caps: !io
def acr_net__acr_net_uring_shards() -> int:
    r = acr_net____acr_rt_tcp_write(0, [4, "", 0, 0, ""], 0)
    if (r is None):
        return 0
    else:
        return r

