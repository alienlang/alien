# [Alien pure view (python) | 7 fns, 0 structs | 5 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_http_tls_buf

# export: tls-read-chunk, tls-tail, tls-gather-delim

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

# Reads decrypted TLS application data, skipping up to rem-empty zero-length application-data records
# inside one deadline. RFC 8446 5.1 permits an empty fragment: it carries no data and is NOT end of
# stream, so it must keep the reader going rather than close the request like an authenticated
# close_notify would.
# local
# !caps: !io
def acr_http_tls_buf__tls_read_chunk_loop(conn: tls.Tlsconnection, deadline_ns: int, rem_empty: int) -> P:
    rd = tls.acr_tls_read(conn, acr_http_tls_buf__tls_chunk_ms_left(deadline_ns))
    if (rd is None):
        result = None
    elif al_eq(tail(rd), sym("eof")):
        result = cons(head(rd), "")
    elif (not stringp(tail(rd))):
        result = None
    elif al_num_eq(al_len(tail(rd)), 0):
        if (rem_empty <= 0):
            _ = tls.acr_tls_close(head(rd))
            result = None
        else:
            result = acr_http_tls_buf__tls_read_chunk_loop(head(rd), deadline_ns, al_wrap((rem_empty - 1)))
    else:
        result = cons(head(rd), tail(rd))
    assert al_truthy(pair(tls.tlsconnection, str)), "ensures"
    return result

# Reads one decrypted TLS application data chunk, returning (? (pair TLSConnection str)) where ""
# means authenticated close_notify EOF (never an empty record).
# !caps: !io
def acr_http_tls_buf__tls_read_chunk(conn: tls.Tlsconnection, timeout_ms: int) -> P:
    result = acr_http_tls_buf__tls_read_chunk_loop(conn, acr_http_tls_buf__tls_chunk_deadline(timeout_ms), 16)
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

