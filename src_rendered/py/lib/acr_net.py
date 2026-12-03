# [Alien pure view (python) | 12 fns, 0 structs | 12 effectful]
from __future__ import annotations
# Alien semantics helpers used below
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)

# module acr_net

# export: acr-tcp-listen, acr-tcp-accept, acr-tcp-connect, acr-tcp-read, acr-tcp-write, acr-tcp-close

# Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_listen) port).
# Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
# local
# !caps: !io
def acr_net____acr_rt_tcp_listen(port):
    _t = sys_time_ns()
    if al_num_eq(_t, 0):
        return None
    else:
        return cons(port, 0)

# Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_accept) lfd timeout-ms).
# Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
# local
# !caps: !io
def acr_net____acr_rt_tcp_accept(lfd, timeout_ms):
    _t = sys_time_ns()
    if al_num_eq(_t, 0):
        return None
    elif (timeout_ms < 0):
        return lfd
    else:
        return 0

# Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_connect) host port timeout-ms).
# Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
# local
# !caps: !io
def acr_net____acr_rt_tcp_connect(host, port, timeout_ms):
    _t = sys_time_ns()
    if al_num_eq(_t, 0):
        return None
    elif (stringp(host) and (timeout_ms >= -1)):
        return port
    else:
        return 0

# Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_read) fd max-bytes timeout-ms).
# Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
# local
# !caps: !io
def acr_net____acr_rt_tcp_read(fd, max_bytes, timeout_ms):
    _t = sys_time_ns()
    if al_num_eq(_t, 0):
        return None
    elif ((fd >= 0) and (max_bytes >= 0) and (timeout_ms >= -1)):
        return ""
    else:
        return None

# Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_write) fd data timeout-ms).
# Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
# local
# !caps: !io
def acr_net____acr_rt_tcp_write(fd, data, timeout_ms):
    _t = sys_time_ns()
    if al_num_eq(_t, 0):
        return None
    elif ((fd >= 0) and stringp(data) and (timeout_ms >= -1)):
        return 0
    else:
        return None

# Non-inlinable hook stub rewritten by acr-pass.aln to (call.rt (sym rt_acr_tcp_close) fd).
# Calls (sys-time-ns) so stock -O2 leaf inlining never eliminates the direct call site.
# local
# !caps: !io
def acr_net____acr_rt_tcp_close(fd):
    _t = sys_time_ns()
    if al_num_eq(_t, 0):
        return None
    else:
        return al_bool((fd >= 0))

# Listen on IPv4 TCP 127.0.0.1:port (or 0.0.0.0:abs(port) when port < 0; 0 picks an ephemeral port).
# Returns (cons listener-fd bound-port) on success, or nil on error.
# !caps: !io
def acr_net__acr_tcp_listen(port: int):
    return acr_net____acr_rt_tcp_listen(port)

# Accept one IPv4 TCP client on listener fd lfd with timeout-ms (< 0 waits indefinitely).
# Returns client fd on success, or nil on timeout/error.
# !caps: !io
def acr_net__acr_tcp_accept(lfd: int, timeout_ms: int):
    return acr_net____acr_rt_tcp_accept(lfd, timeout_ms)

# Connect non-blockingly to IPv4 dotted address (or "localhost") host:port with timeout-ms (< 0 infinite).
# Returns connected client fd on success, or nil on timeout/error.
# !caps: !io
def acr_net__acr_tcp_connect(host: str, port: int, timeout_ms: int):
    return acr_net____acr_rt_tcp_connect(host, port, timeout_ms)

# Read up to max-bytes from TCP socket fd with timeout-ms (< 0 infinite).
# Returns a string ("" on EOF), or nil on timeout/error.
# !caps: !io
def acr_net__acr_tcp_read(fd: int, max_bytes: int, timeout_ms: int):
    return acr_net____acr_rt_tcp_read(fd, max_bytes, timeout_ms)

# Write all bytes of data to TCP socket fd with timeout-ms (< 0 infinite), suppressing SIGPIPE.
# Returns total bytes written on success, or nil on timeout/error.
# !caps: !io
def acr_net__acr_tcp_write(fd: int, data: str, timeout_ms: int):
    return acr_net____acr_rt_tcp_write(fd, data, timeout_ms)

# Remove TCP socket fd from the reactor and close it, returning t on success or nil on invalid fd.
# !caps: !io
def acr_net__acr_tcp_close(fd: int):
    return acr_net____acr_rt_tcp_close(fd)

