# [Alien pure view (python) | 8 fns, 0 structs | 6 effectful]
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
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_http_tls_buf

# export: tls-read-chunk, tls-read-chunk-dl, tls-tail, tls-gather-delim

import acr_tls as tls

# Absolute monotonic deadline for a timeout in milliseconds (a negative timeout waits indefinitely).
# local
# !caps: !io
def acr_http_tls_buf__tls_chunk_deadline(timeout_ms: int) -> int:
    if (timeout_ms < 0):
        return -1
    else:
        return al_wrap((sys_time_ns() + al_wrap(((86400000 if (timeout_ms > 86400000) else timeout_ms) * 1000000))))

# Milliseconds left before deadline-ns: -1 waits forever, 0 once it has expired.
# local
# !caps: !io
def acr_http_tls_buf__tls_chunk_ms_left(deadline_ns: int) -> int:
    if (deadline_ns < 0):
        return -1
    else:
        left = al_wrap((deadline_ns - sys_time_ns()))
        if (left <= 0):
            return 0
        else:
            return al_wrap((al_wrap((left // 1000000)) + 1))

# Skip legal empty application records under one deadline. TLS reports every terminal failure as nil,
# so classify expiry by the clock and never read again from a state whose read returned nil.
# local
# !caps: !io
def acr_http_tls_buf__tls_read_chunk_loop(conn: tls.Tlsconnection, deadline_ns: int, rem_empty: int, poll: bool) -> tuple[str, tls.Tlsconnection, str]:
    ms = acr_http_tls_buf__tls_chunk_ms_left(deadline_ns)
    rd = (None if (al_num_eq(ms, 0) and (not al_truthy(poll))) else tls.acr_tls_read(conn, ms))
    if (rd is None):
        return [
            (
                sym("timeout")
                if al_num_eq(acr_http_tls_buf__tls_chunk_ms_left(deadline_ns), 0)
                else sym("err")
            ),
            conn,
            ""
        ]
    elif al_eq(tail(rd), sym("eof")):
        return [sym("ok"), head(rd), ""]
    elif (not stringp(tail(rd))):
        return [sym("err"), head(rd), ""]
    elif (al_len(tail(rd)) > 0):
        return [sym("ok"), head(rd), tail(rd)]
    elif (rem_empty > 0):
        return acr_http_tls_buf__tls_read_chunk_loop(head(rd), deadline_ns, al_wrap((rem_empty - 1)), poll)
    else:
        _ = tls.acr_tls_close(head(rd))
        return [sym("err"), head(rd), ""]

# Read one TLS chunk under an absolute deadline; negative deadlines are already expired, not infinite.
# !caps: !io
def acr_http_tls_buf__tls_read_chunk_dl(conn: tls.Tlsconnection, deadline_ns: int) -> tuple[str, tls.Tlsconnection, str]:
    if (deadline_ns < 0):
        return [sym("timeout"), conn, ""]
    else:
        return acr_http_tls_buf__tls_read_chunk_loop(conn, deadline_ns, 16, None)

# Legacy chunk result collapsing timeout and error to nil; zero timeout permits a nonblocking read.
# !caps: !io
def acr_http_tls_buf__tls_read_chunk(conn: tls.Tlsconnection, timeout_ms: int) -> P:
    r = acr_http_tls_buf__tls_read_chunk_loop(conn, acr_http_tls_buf__tls_chunk_deadline(timeout_ms), 16, al_bool(al_num_eq(timeout_ms, 0)))
    if al_eq(al_at(r, 0), sym("ok")):
        result = cons(al_at(r, 1), al_at(r, 2))
    else:
        result = None
    assert al_truthy(pair(tls.tlsconnection, str)), "ensures"
    return result

# The last n bytes of s (all of s when shorter): the only bytes where a delimiter split across records can start.
def acr_http_tls_buf__tls_tail(s: str, n: int) -> str:
    m = al_len(s)
    if (m <= n):
        return s
    else:
        return al_sub(s, al_wrap((m - n)), m)

# Pushes s on a stack of pieces (newest on top, each at least twice as long as the one above), merging while the
# top is shorter than twice the merged piece: at most log2(n) + 1 pieces and O(n log n) copying for any record sizes.
# local
def acr_http_tls_buf__tls_piece_push(pieces: list[str], s: str) -> list[str]:
    if ((not (pieces is None)) and (al_len(head(pieces)) < al_wrap((2 * al_len(s))))):
        return acr_http_tls_buf__tls_piece_push(tail(pieces), (head(pieces) + s))
    else:
        return cons(s, pieces)

# Gathers decrypted records after the total bytes held in pieces until delim appears, searching only each new record
# and the tail before it, so a peer sending 1-byte records costs neither quadratic copying nor a heap object per
# byte. Returns #(tag conn joined idx): 'ok with the delimiter offset, 'cap once cap bytes hold no delimiter,
# 'timeout or 'eof (idx is then the byte count held, 0 for a clean EOF).
# !caps: !io
def acr_http_tls_buf__tls_gather_delim(conn: tls.Tlsconnection, pieces: list[str], total: int, tail_2: str, delim: str, cap: int, timeout_ms: int) -> tuple[str, tls.Tlsconnection, str, int]:
    rd = acr_http_tls_buf__tls_read_chunk(conn, timeout_ms)
    if (rd is None):
        return [sym("timeout"), conn, "", total]
    elif al_num_eq(al_len(tail(rd)), 0):
        return [sym("eof"), head(rd), "", total]
    else:
        data = tail(rd)
        probe = (data if al_num_eq(al_len(tail_2), 0) else (tail_2 + data))
        k = string_find(probe, delim, 0)
        n = al_wrap((total + al_len(data)))
        if (k >= 0):
            return [
                sym("ok"),
                head(rd),
                (data if (pieces is None) else bytes_concat(reverse(cons(data, pieces)))),
                al_wrap((al_wrap((total - al_len(tail_2))) + k))
            ]
        elif (n >= cap):
            return [sym("cap"), head(rd), "", n]
        else:
            return acr_http_tls_buf__tls_gather_delim(head(rd), acr_http_tls_buf__tls_piece_push(pieces, data), n, acr_http_tls_buf__tls_tail(probe, al_wrap((al_len(delim) - 1))), delim, cap, timeout_ms)

