# [Alien pure view (python) | 4 fns, 0 structs | 4 effectful]
from __future__ import annotations
# Alien semantics helpers used below
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)

# module acr_linear

# export: recv-i64-vec, recv-f64-vec

# Non-inlinable hook stub rewritten by src/xa_acr_pass.aln to (call.rt (sym rt_acr_recv_i64_vec) timeout-ms).
# Calls (self) so stock -O2 leaf inlining never eliminates the direct call site.
# local
# !caps: !actors
# !unique: -> !i64-vec
def acr_linear____acr_rt_recv_i64_vec(timeout_ms: int) -> list[int]:
    _s = self()
    return ([timeout_ms] * (0 if al_truthy(pidp(_s)) else 1))

# Non-inlinable hook stub rewritten by src/xa_acr_pass.aln to (call.rt (sym rt_acr_recv_f64_vec) timeout-ms).
# Calls (self) so stock -O2 leaf inlining never eliminates the direct call site.
# local
# !caps: !actors
# !unique: -> !f64-vec
def acr_linear____acr_rt_recv_f64_vec(timeout_ms: int) -> list[float]:
    _s = self()
    return [float(_x) for _x in (None if al_truthy(pidp(_s)) else [f64(timeout_ms)])]

# Receive the next message as a uniquely owned i64-vec (timeout-ms < 0 waits forever). A timeout or a message
# that is not an i64-vec raises an error, which crashes the receiving actor like any uncaught error.
# !caps: !actors
# !unique: -> !i64-vec
def acr_linear__recv_i64_vec(timeout_ms: int) -> list[int]:
    return acr_linear____acr_rt_recv_i64_vec(timeout_ms)

# Receive the next message as a uniquely owned f64-vec (timeout-ms < 0 waits forever). A timeout or a message
# that is not an f64-vec raises an error, which crashes the receiving actor like any uncaught error.
# !caps: !actors
# !unique: -> !f64-vec
def acr_linear__recv_f64_vec(timeout_ms: int) -> list[float]:
    return acr_linear____acr_rt_recv_f64_vec(timeout_ms)

