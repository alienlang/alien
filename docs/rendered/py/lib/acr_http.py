# [Alien pure view (python) | 189 fns, 9 structs | 105 effectful]
# effects: spawn=10
from __future__ import annotations
from dataclasses import dataclass
from typing import Generic, TypeVar
V = TypeVar("V")
W = TypeVar("W")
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
def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_equal(a, b):  # equal: structural (bool != int, int != float, type-exact dict keys); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if a == b else None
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
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_http

# export: acr-http-start, acr-http-listen, acr-http-serve, acr-http-serve-multi, acr-http-stop, acr-http-port, acr-http-response, acr-http-json, acr-http-text, acr-http-stream-start, acr-http-stream-chunk, acr-http-stream-end, acr-http-send-file, acr-http-router, acr-http-router-typed, acr-http-route, acr-http-route-prefix, route, acr-http-request, acr-http-get, acr-http-post, acr-http-pool-start, acr-http-pool-request, acr-http-pool-stats, acr-http-pool-stop, httppoolcmd, httpssession, acr-https-serve, acr-https-serve-opts, acr-https-serve-routes, acr-https-serve-routes-opts, acr-https-fetch-pinned, acr-https-connect-pinned, acr-https-session-request, acr-https-session-close

import acr_net as net

import acr_supervisor as sup

import acr_tls as tls

# Reader result #(tag value rest): tag is 'ok or an error tag, value the bytes read (or the error
# detail), and rest the bytes already buffered past them.
type AcrHttp__RdRes = tuple[str, str, str]

# Parsed request line #(tag method path query version); an 'err result carries its detail as method.
type AcrHttp__ReqLine = tuple[str, str, str, str, str]

# Parsed status line #(tag version status reason); an 'err result carries its detail as version.
type AcrHttp__StatusLine = tuple[str, str, int, str]

# Header serialization state #(reversed-chunks has-content-length has-connection has-te has-host).
type AcrHttp__HdrState = tuple[list[str], bool, bool, bool, bool]

# Result of reading an HTTP header block over TLS 1.3 (threading latest TLSConnection).
@dataclass(frozen=True)
class AcrHttp__TlsHdrOk:
    conn: tls.Tlsconnection
    block: str
    rest: str

@dataclass(frozen=True)
class AcrHttp__TlsHdrErr:
    conn: tls.Tlsconnection
    tag: str
    detail: str

AcrHttp__TlsHdrRes = AcrHttp__TlsHdrOk | AcrHttp__TlsHdrErr

# Result of reading a body/chunked body/line over TLS 1.3 (threading latest TLSConnection).
@dataclass(frozen=True)
class AcrHttp__TlsBufOk:
    conn: tls.Tlsconnection
    data: str
    rest: str

@dataclass(frozen=True)
class AcrHttp__TlsBufTooLarge:
    conn: tls.Tlsconnection
    detail: str

@dataclass(frozen=True)
class AcrHttp__TlsBufErr:
    conn: tls.Tlsconnection
    detail: str

AcrHttp__TlsBufRes = AcrHttp__TlsBufOk | AcrHttp__TlsBufTooLarge | AcrHttp__TlsBufErr

# Messages sent to the per-stream TLS writer actor backing chunked/SSE responses over HTTPS.
@dataclass(frozen=True)
class AcrHttp__TlsStreamWrite:
    reply_to: Pid[AcrHttp__TlsStreamAns]
    wire: str

@dataclass(frozen=True)
class AcrHttp__TlsStreamFinish:
    reply_to: Pid[AcrHttp__TlsStreamAns]
    wire: str

@dataclass(frozen=True)
class AcrHttp__TlsStreamFinishAck:
    pass

@dataclass(frozen=True)
class AcrHttp__TlsStreamCancel:
    pass

AcrHttp__TlsStreamCmd = AcrHttp__TlsStreamWrite | AcrHttp__TlsStreamFinish | AcrHttp__TlsStreamFinishAck | AcrHttp__TlsStreamCancel

# Replies from the per-stream TLS writer actor, plus the marker acr-http-stream-start leaves in its
# caller's mailbox the moment it hands that connection's TLSConnection to a stream writer actor.
# From then on the caller's own copy of the TLS state is stale: encrypting with it would reuse an
# AEAD sequence number, so https-conn-serve-loop checks for this marker before writing a response.
# TlsStreamGone is the self-addressed stand-in for the stream writer's one down notice (the writer is monitored
# once, at stream start), left by whichever stream wait consumed that notice. TlsStreamProxyWrite and
# TlsStreamProxyFinish carry replies from the one-shot linked proxy used by non-starter callers.
@dataclass(frozen=True)
class AcrHttp__TlsStreamWriteRes:
    from_: Pid[AcrHttp__TlsStreamCmd]
    ok: bool

@dataclass(frozen=True)
class AcrHttp__TlsStreamFinishRes:
    from_: Pid[AcrHttp__TlsStreamCmd]
    ok: bool
    conn: tls.Tlsconnection | None

@dataclass(frozen=True)
class AcrHttp__TlsStreamTaken:
    writer: Pid[AcrHttp__TlsStreamCmd]

@dataclass(frozen=True)
class AcrHttp__TlsStreamGone:
    writer: Pid[AcrHttp__TlsStreamCmd]

@dataclass(frozen=True)
class AcrHttp__TlsStreamProxyWrite:
    from_: Pid[AcrHttp__TlsStreamAns]
    ok: bool

@dataclass(frozen=True)
class AcrHttp__TlsStreamProxyFinish:
    from_: Pid[AcrHttp__TlsStreamAns]
    ok: bool
    conn: tls.Tlsconnection | None

AcrHttp__TlsStreamAns = AcrHttp__TlsStreamWriteRes | AcrHttp__TlsStreamFinishRes | AcrHttp__TlsStreamTaken | AcrHttp__TlsStreamGone | AcrHttp__TlsStreamProxyWrite | AcrHttp__TlsStreamProxyFinish

# Mailbox protocol of a per-connection HTTP/HTTPS actor: the reaper only monitors and kills it, so no
# module message is ever sent to the handle. The marker names that empty protocol and closes the reaper
# alias chain; no value of it is built or sent.
@dataclass(frozen=True)
class AcrHttp__HttpConnUnmodelled:
    pass

AcrHttp__HttpConnMsg = AcrHttp__HttpConnUnmodelled

# Handles the HTTPS reaper tracks in its active map: per-connection actors and the per-stream TLS
# writers registered by 'track-writer, which it likewise only monitors and kills.
type AcrHttp__HttpsTracked = AcrHttp__HttpConnMsg | AcrHttp__TlsStreamCmd

# Messages accepted by the HTTPS reaper: (list 'accept-fd client-fd), (list 'track-writer wpid),
# (list 'closed conn-pid), (list 'drained acceptor), (list 'drain n reply-to) and (list 'stop reply-to).
# The accept loop hands over a raw accepted socket; its TLS handshake runs inside the per-connection actor
# the reaper spawns.
type AcrHttp__HttpsReaperMsg = list[str | int | Pid[AcrHttp__HttpsTracked] | Pid[AcrHttp__TlsStreamCmd] | Pid[sup.Supnotice] | sup.Suppid]

# Messages accepted by the plain-HTTP connection reaper: a bare accepted client fd, or one of the
# list commands (list 'accept fd), (list 'closed conn-pid), (list 'drained acceptor), (list 'drain n reply-to)
# and (list 'stop reply-to). Typed senders build those commands with cons so the wire list keeps one
# closed-union element type.
type AcrHttp__HttpReaperMsg = int | list[str | int | Pid[AcrHttp__HttpConnMsg] | Pid[sup.Supnotice] | sup.Suppid]

# The manager transfers idle sockets; callers perform all connect/write/read operations.
@dataclass(frozen=True)
class AcrHttp__HttpPoolCheckout:
    reply_to: Pid[AcrHttp__HttpPoolReply]
    nonce: int
    key: str
    deadline: int

@dataclass(frozen=True)
class AcrHttp__HttpPoolClaim:
    reply_to: Pid[AcrHttp__HttpPoolReply]
    claim_nonce: int

@dataclass(frozen=True)
class AcrHttp__HttpPoolRelease:
    reply_to: Pid[AcrHttp__HttpPoolReply]
    claim_nonce: int

@dataclass(frozen=True)
class AcrHttp__HttpPoolCheckin:
    reply_to: Pid[AcrHttp__HttpPoolReply]
    nonce: int
    key: str
    fd: int | None
    hit: bool
    miss: bool

@dataclass(frozen=True)
class AcrHttp__HttpPoolStats:
    reply_to: Pid[AcrHttp__HttpPoolReply]
    nonce: int

@dataclass(frozen=True)
class AcrHttp__HttpPoolStop:
    reply_to: Pid[AcrHttp__HttpPoolReply]
    nonce: int

AcrHttp__HttpPoolCmd = AcrHttp__HttpPoolCheckout | AcrHttp__HttpPoolClaim | AcrHttp__HttpPoolRelease | AcrHttp__HttpPoolCheckin | AcrHttp__HttpPoolStats | AcrHttp__HttpPoolStop

# A client response has textual fields, a numeric status, and normalized response headers.
type AcrHttp__HttpResponseValue = str | int | dict[str, str | list[str]]

# Replies are correlated with the pool PID so independent pools can share a caller mailbox.
@dataclass(frozen=True)
class AcrHttp__HttpPoolSocket:
    from_: Pid[AcrHttp__HttpPoolCmd]
    nonce: int
    claim_nonce: int
    fd: int | None

@dataclass(frozen=True)
class AcrHttp__HttpPoolReturned:
    from_: Pid[AcrHttp__HttpPoolCmd]
    nonce: int

@dataclass(frozen=True)
class AcrHttp__HttpPoolCounts:
    from_: Pid[AcrHttp__HttpPoolCmd]
    nonce: int
    counts: dict[str, int]

@dataclass(frozen=True)
class AcrHttp__HttpPoolStopped:
    from_: Pid[AcrHttp__HttpPoolCmd]
    nonce: int

AcrHttp__HttpPoolReply = AcrHttp__HttpPoolSocket | AcrHttp__HttpPoolReturned | AcrHttp__HttpPoolCounts | AcrHttp__HttpPoolStopped

# Persistent keep-alive pinned HTTPS client session (thread latest returned value per request).
@dataclass(frozen=True)
class AcrHttp__HttpsSession:
    conn: tls.Tlsconnection
    host: str
    port: int
    buf: str

# Extract the underlying raw TCP file descriptor from an opaque TLSConnection without touching acr_tls.
# The pattern lists every TLSConnection field (fd first, then keys, sequences, traffic secrets, KeyUpdate flag).
# local
def acr_http__tls_conn_fd(conn: tls.Tlsconnection) -> int:
    __xar_m = conn
    if False:
        return fd
    else:
        return None

# Request, response, stream and server records are heterogeneous maps keyed by symbols. Under
# --strict-types their value type is a type parameter: a record is built as a mixed literal, then
# widened here at zero cost (the constant-false join only steers the type checker).
# local
def acr_http__hrec[U, V](m: dict[str, U]) -> dict[str, V]:
    e = (sym("hrec") if al_num_eq(0, 1) else m)
    return e

# Returns t if ASCII byte b is HTTP optional whitespace (SP, HTAB, CR, LF).
# local
def acr_http__ows_byte_p(b: int) -> bool:
    return (
        al_bool(al_num_eq(b, 32)) or
        (al_bool(al_num_eq(b, 9)) or (al_bool(al_num_eq(b, 13)) or al_bool(al_num_eq(b, 10))))
    )

# Scans forward from i to find the first uppercase ASCII letter 'A'..'Z', or returns n.
# local
def acr_http__find_upper_loop(s: str, i: int, n: int) -> int:
    if (i >= n):
        return n
    elif al_truthy((lambda b: (al_bool((b >= 65)) and al_bool((b <= 90))))(al_at(s, i))):
        return i
    else:
        return acr_http__find_upper_loop(s, al_wrap((i + 1)), n)

# Builds lowercased byte chunks for s[i..n), copying unchanged runs as slices.
# local
def acr_http__lower_chunks_loop(s: str, i: int, n: int, acc: list[str]) -> str:
    if (i >= n):
        return bytes_concat(reverse(acc))
    else:
        u = acr_http__find_upper_loop(s, i, n)
        if (u >= n):
            return bytes_concat(reverse((cons(al_sub(s, i, n), acc) if (n > i) else acc)))
        else:
            acc1 = (cons(al_sub(s, i, u), acc) if (u > i) else acc)
            lb = bytes_byte(al_wrap((al_at(s, u) + 32)))
            return acr_http__lower_chunks_loop(s, al_wrap((u + 1)), n, cons(lb, acc1))

# Converts ASCII uppercase letters in s to lowercase, returning s zero-copy if already lowercase.
# local
def acr_http__ascii_lower(s: str) -> str:
    n = al_len(s)
    u = acr_http__find_upper_loop(s, 0, n)
    if (u >= n):
        return s
    else:
        return acr_http__lower_chunks_loop(s, 0, n, None)

# Advances index i past leading HTTP optional whitespace.
# local
def acr_http__trim_left_idx(s: str, i: int, n: int) -> int:
    if ((i >= n) or (not al_truthy(acr_http__ows_byte_p(al_at(s, i))))):
        return i
    else:
        return acr_http__trim_left_idx(s, al_wrap((i + 1)), n)

# Retreats index hi past trailing HTTP optional whitespace.
# local
def acr_http__trim_right_idx(s: str, lo: int, hi: int) -> int:
    if ((hi <= lo) or (not al_truthy(acr_http__ows_byte_p(al_at(s, al_wrap((hi - 1))))))):
        return hi
    else:
        return acr_http__trim_right_idx(s, lo, al_wrap((hi - 1)))

# Trims leading and trailing HTTP optional whitespace from s.
# local
def acr_http__trim_ows(s: str) -> str:
    n = al_len(s)
    lo = acr_http__trim_left_idx(s, 0, n)
    hi = acr_http__trim_right_idx(s, lo, n)
    if (al_num_eq(lo, 0) and al_num_eq(hi, n)):
        return s
    else:
        return al_sub(s, lo, hi)

# Parses non-empty ASCII decimal digits into a non-negative i64, or returns -1 on error.
# Rejects any value above the 61-bit fixnum maximum 1152921504606846975 instead of wrapping.
# local
def acr_http__parse_uint_loop(s: str, i: int, n: int, acc: int) -> int:
    if (i >= n):
        return acc
    else:
        b = al_at(s, i)
        if ((b < 48) or (b > 57)):
            return -1
        else:
            d = al_wrap((b - 48))
            if ((acc > 115292150460684697) or (al_num_eq(acc, 115292150460684697) and (d > 5))):
                return -1
            else:
                return acr_http__parse_uint_loop(s, al_wrap((i + 1)), n, al_wrap((al_wrap((acc * 10)) + d)))

# Parses a trimmed non-negative decimal integer string, returning -1 on invalid input.
# local
def acr_http__parse_nonneg_int(raw: str) -> int:
    s = acr_http__trim_ows(raw)
    n = al_len(s)
    if al_num_eq(n, 0):
        return -1
    else:
        return acr_http__parse_uint_loop(s, 0, n, 0)

# Converts an ASCII hex digit byte to 0..15, or returns -1 if not a hex digit.
# local
def acr_http__hex_digit_val(b: int) -> int:
    if ((b >= 48) and (b <= 57)):
        return al_wrap((b - 48))
    elif ((b >= 97) and (b <= 102)):
        return al_wrap((b - 87))
    elif ((b >= 65) and (b <= 70)):
        return al_wrap((b - 55))
    else:
        return -1

# Returns t if byte b is a control byte other than HTAB (never valid in field values or chunk extensions).
# local
def acr_http__ctl_byte_p(b: int) -> bool:
    return ((al_bool((b < 32)) and al_bool((not al_num_eq(b, 9)))) or al_bool(al_num_eq(b, 127)))

# Fast-path four visible ASCII bytes at once; anything else goes through the exact CTL check.
# With all input high bits clear, neither subtracting 0x20 after setting the high bits nor
# adding 1 can carry between byte lanes. The two tests require each lane to be in [32, 126].
# local
def acr_http__visible_ascii_word_p(w: int) -> bool:
    high = 2155905152
    return (
        al_bool(al_num_eq((w & high), 0)) and
        (
            al_bool(al_num_eq((al_wrap(((w | high) - 538976288)) & high), high)) and
            al_bool(al_num_eq((al_wrap((w + 16843009)) & high), 0))
        )
    )

# Returns t if s[i..n) holds no control bytes other than HTAB (obs-text remains valid).
# local
def acr_http__no_ctl_loop(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return True
    elif ((al_wrap((i + 4)) <= n) and al_truthy(acr_http__visible_ascii_word_p(bytes_u32_at(s, i)))):
        return acr_http__no_ctl_loop(s, al_wrap((i + 4)), n)
    elif al_truthy(acr_http__ctl_byte_p(al_at(s, i))):
        return None
    else:
        return acr_http__no_ctl_loop(s, al_wrap((i + 1)), n)

# Validates the text after chunk-size digits: end of line, or optional SP/HTAB then a ';' extension.
# Trailing whitespace without an extension and any junk byte are rejected (RFC 9112 7.1).
# local
def acr_http__chunk_ext_ok_p(s: str, i: int, n: int, saw_ws: bool) -> bool:
    if (i >= n):
        return al_bool((not al_truthy(saw_ws)))
    else:
        b = al_at(s, i)
        if (al_num_eq(b, 32) or al_num_eq(b, 9)):
            return acr_http__chunk_ext_ok_p(s, al_wrap((i + 1)), n, True)
        elif al_num_eq(b, 59):
            return acr_http__no_ctl_loop(s, al_wrap((i + 1)), n)
        else:
            return None

# Parses leading ASCII hex digits of a chunk-size line, returning -1 on invalid framing or a size
# above 2^60-1 so a lenient front end and this parser can never disagree on chunk boundaries.
# local
def acr_http__parse_hex_loop(s: str, i: int, n: int, acc: int, digits: int) -> int:
    if (i >= n):
        if (digits > 0):
            return acc
        else:
            return -1
    else:
        v = acr_http__hex_digit_val(al_at(s, i))
        if (v >= 0):
            if (acc > 72057594037927935):
                return -1
            else:
                return acr_http__parse_hex_loop(s, al_wrap((i + 1)), n, al_wrap((al_wrap((acc * 16)) + v)), al_wrap((digits + 1)))
        elif ((digits > 0) and al_truthy(acr_http__chunk_ext_ok_p(s, i, n, None))):
            return acc
        else:
            return -1

# Parses an HTTP/1.1 chunk-size line strictly (1*HEXDIG with an optional ';ext'), returning -1 on error.
# local
def acr_http__parse_hex_int(s: str) -> int:
    n = al_len(s)
    if al_num_eq(n, 0):
        return -1
    else:
        return acr_http__parse_hex_loop(s, 0, n, 0, 0)

# Encodes a single 0..15 nibble into its lowercase ASCII hex byte string.
# local
def acr_http__nibble_to_hex(d: int) -> str:
    return bytes_byte((al_wrap((48 + d)) if (d < 10) else al_wrap((87 + d))))

# Builds reversed lowercase hex digit chunks for positive integer n.
# local
def acr_http__int_to_hex_loop(n: int, acc: list[str]) -> str:
    if al_num_eq(n, 0):
        return bytes_concat(acc)
    else:
        return acr_http__int_to_hex_loop(al_div(n, 16), cons(acr_http__nibble_to_hex((n % 16)), acc))

# Formats a non-negative integer as a lowercase hexadecimal string.
# local
def acr_http__int_to_hex(n: int) -> str:
    if (n <= 0):
        return "0"
    else:
        return acr_http__int_to_hex_loop(n, None)

# Returns t if string s begins with prefix.
# local
def acr_http__starts_with_p(s: str, prefix: str) -> bool:
    ns = al_len(s)
    np = al_len(prefix)
    return (string_eq_at(s, 0, prefix) if (np <= ns) else None)

# Returns the standard HTTP/1.1 reason phrase for status code.
# local
def acr_http__status_reason(code: int) -> str:
    __xar_case_k = code
    if al_equal(__xar_case_k, 200):
        return "OK"
    elif al_equal(__xar_case_k, 201):
        return "Created"
    elif al_equal(__xar_case_k, 202):
        return "Accepted"
    elif al_equal(__xar_case_k, 204):
        return "No Content"
    elif al_equal(__xar_case_k, 301):
        return "Moved Permanently"
    elif al_equal(__xar_case_k, 302):
        return "Found"
    elif al_equal(__xar_case_k, 304):
        return "Not Modified"
    elif al_equal(__xar_case_k, 307):
        return "Temporary Redirect"
    elif al_equal(__xar_case_k, 308):
        return "Permanent Redirect"
    elif al_equal(__xar_case_k, 400):
        return "Bad Request"
    elif al_equal(__xar_case_k, 401):
        return "Unauthorized"
    elif al_equal(__xar_case_k, 403):
        return "Forbidden"
    elif al_equal(__xar_case_k, 404):
        return "Not Found"
    elif al_equal(__xar_case_k, 405):
        return "Method Not Allowed"
    elif al_equal(__xar_case_k, 408):
        return "Request Timeout"
    elif al_equal(__xar_case_k, 409):
        return "Conflict"
    elif al_equal(__xar_case_k, 413):
        return "Content Too Large"
    elif al_equal(__xar_case_k, 422):
        return "Unprocessable Content"
    elif al_equal(__xar_case_k, 429):
        return "Too Many Requests"
    elif al_equal(__xar_case_k, 431):
        return "Request Header Fields Too Large"
    elif al_equal(__xar_case_k, 500):
        return "Internal Server Error"
    elif al_equal(__xar_case_k, 501):
        return "Not Implemented"
    elif al_equal(__xar_case_k, 502):
        return "Bad Gateway"
    elif al_equal(__xar_case_k, 503):
        return "Service Unavailable"
    elif al_equal(__xar_case_k, 504):
        return "Gateway Timeout"
    else:
        return "OK"

# Returns a pre-formatted HTTP/1.1 status line for common status codes, or formats one on demand.
# local
def acr_http__format_status_line(code: int) -> str:
    __xar_case_k = code
    if al_equal(__xar_case_k, 200):
        return "HTTP/1.1 200 OK\r\n"
    elif al_equal(__xar_case_k, 201):
        return "HTTP/1.1 201 Created\r\n"
    elif al_equal(__xar_case_k, 202):
        return "HTTP/1.1 202 Accepted\r\n"
    elif al_equal(__xar_case_k, 204):
        return "HTTP/1.1 204 No Content\r\n"
    elif al_equal(__xar_case_k, 301):
        return "HTTP/1.1 301 Moved Permanently\r\n"
    elif al_equal(__xar_case_k, 302):
        return "HTTP/1.1 302 Found\r\n"
    elif al_equal(__xar_case_k, 304):
        return "HTTP/1.1 304 Not Modified\r\n"
    elif al_equal(__xar_case_k, 400):
        return "HTTP/1.1 400 Bad Request\r\n"
    elif al_equal(__xar_case_k, 401):
        return "HTTP/1.1 401 Unauthorized\r\n"
    elif al_equal(__xar_case_k, 403):
        return "HTTP/1.1 403 Forbidden\r\n"
    elif al_equal(__xar_case_k, 404):
        return "HTTP/1.1 404 Not Found\r\n"
    elif al_equal(__xar_case_k, 405):
        return "HTTP/1.1 405 Method Not Allowed\r\n"
    elif al_equal(__xar_case_k, 413):
        return "HTTP/1.1 413 Content Too Large\r\n"
    elif al_equal(__xar_case_k, 431):
        return "HTTP/1.1 431 Request Header Fields Too Large\r\n"
    elif al_equal(__xar_case_k, 500):
        return "HTTP/1.1 500 Internal Server Error\r\n"
    elif al_equal(__xar_case_k, 503):
        return "HTTP/1.1 503 Service Unavailable\r\n"
    else:
        return ("HTTP/1.1 " + str(code) + " " + acr_http__status_reason(code) + "\r\n")

# Extracts an integer option from opts map or returns default-val (non-integer values fall back too).
# local
def acr_http__opt_i64[U](opts: dict[str, U] | None, key: str, default_val: int) -> int:
    if (mapp(opts) and (key in opts)):
        v = (sym("opt") if al_num_eq(0, 1) else opts.get(key))
        if (numberp(v) and (not f64p(v))):
            return v
        else:
            return default_val
    else:
        return default_val

# Case-insensitive ASCII equality check of raw[lo..hi) against lowercase literal target.
# local
def acr_http__eq_ci_slice_loop(raw: str, lo: int, target: str, i: int, n: int) -> bool:
    if (i >= n):
        return True
    else:
        b0 = al_at(raw, al_wrap((lo + i)))
        b = (al_wrap((b0 + 32)) if ((b0 >= 65) and (b0 <= 90)) else b0)
        if al_num_eq(b, al_at(target, i)):
            return acr_http__eq_ci_slice_loop(raw, lo, target, al_wrap((i + 1)), n)
        else:
            return None

# Returns t if raw[lo..hi) equals lowercase ASCII string target case-insensitively.
# local
def acr_http__eq_ci_slice_p(raw: str, lo: int, hi: int, target: str) -> bool:
    n = al_len(target)
    return (
        al_or(string_eq_at(raw, lo, target), lambda: acr_http__eq_ci_slice_loop(raw, lo, target, 0, n))
        if al_num_eq(al_wrap((hi - lo)), n)
        else None
    )

# Canonicalizes common HTTP header names from raw[lo..hi) without allocating lowercase copies.
# local
def acr_http__intern_header_name(raw: str, lo: int, hi: int) -> str:
    n = al_wrap((hi - lo))
    if al_num_eq(n, 4):
        if al_truthy(acr_http__eq_ci_slice_p(raw, lo, hi, "host")):
            return "host"
        else:
            return acr_http__ascii_lower(al_sub(raw, lo, hi))
    elif al_num_eq(n, 6):
        if al_truthy(acr_http__eq_ci_slice_p(raw, lo, hi, "accept")):
            return "accept"
        else:
            return acr_http__ascii_lower(al_sub(raw, lo, hi))
    elif al_num_eq(n, 10):
        if al_truthy(acr_http__eq_ci_slice_p(raw, lo, hi, "connection")):
            return "connection"
        elif al_truthy(acr_http__eq_ci_slice_p(raw, lo, hi, "user-agent")):
            return "user-agent"
        elif al_truthy(acr_http__eq_ci_slice_p(raw, lo, hi, "set-cookie")):
            return "set-cookie"
        else:
            return acr_http__ascii_lower(al_sub(raw, lo, hi))
    elif al_num_eq(n, 12):
        if al_truthy(acr_http__eq_ci_slice_p(raw, lo, hi, "content-type")):
            return "content-type"
        else:
            return acr_http__ascii_lower(al_sub(raw, lo, hi))
    elif al_num_eq(n, 14):
        if al_truthy(acr_http__eq_ci_slice_p(raw, lo, hi, "content-length")):
            return "content-length"
        else:
            return acr_http__ascii_lower(al_sub(raw, lo, hi))
    elif al_num_eq(n, 15):
        if al_truthy(acr_http__eq_ci_slice_p(raw, lo, hi, "accept-encoding")):
            return "accept-encoding"
        else:
            return acr_http__ascii_lower(al_sub(raw, lo, hi))
    elif al_num_eq(n, 17):
        if al_truthy(acr_http__eq_ci_slice_p(raw, lo, hi, "transfer-encoding")):
            return "transfer-encoding"
        else:
            return acr_http__ascii_lower(al_sub(raw, lo, hi))
    else:
        return acr_http__ascii_lower(al_sub(raw, lo, hi))

# Returns t if byte b is an RFC 9110 tchar (field-name and method token constituent).
# local
def acr_http__tchar_p(b: int) -> bool:
    return (
        (al_bool((b >= 97)) and al_bool((b <= 122))) or
        (
            (al_bool((b >= 65)) and al_bool((b <= 90))) or
            (
                (al_bool((b >= 48)) and al_bool((b <= 57))) or
                (
                    al_bool(al_num_eq(b, 45)) or
                    (
                        al_bool(al_num_eq(b, 95)) or
                        (
                            al_bool(al_num_eq(b, 46)) or
                            (
                                al_bool(al_num_eq(b, 33)) or
                                (
                                    al_bool(al_num_eq(b, 35)) or
                                    (
                                        al_bool(al_num_eq(b, 36)) or
                                        (
                                            al_bool(al_num_eq(b, 37)) or
                                            (
                                                al_bool(al_num_eq(b, 38)) or
                                                (
                                                    al_bool(al_num_eq(b, 39)) or
                                                    (
                                                        al_bool(al_num_eq(b, 42)) or
                                                        (
                                                            al_bool(al_num_eq(b, 43)) or
                                                            (
                                                                al_bool(al_num_eq(b, 94)) or
                                                                (al_bool(al_num_eq(b, 96)) or (al_bool(al_num_eq(b, 124)) or al_bool(al_num_eq(b, 126))))
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Returns t if every byte of s[i..n) is a tchar.
# local
def acr_http__token_loop(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return True
    elif al_truthy(acr_http__tchar_p(al_at(s, i))):
        return acr_http__token_loop(s, al_wrap((i + 1)), n)
    else:
        return None

# Returns t if s[lo..hi) is a non-empty RFC 9110 token.
# local
def acr_http__token_range_p(s: str, lo: int, hi: int) -> bool:
    return (acr_http__token_loop(s, lo, hi) if (lo < hi) else None)

# Returns t if s[i..n) has no byte that could split a request line (SP, HTAB, CTL, or DEL).
# local
def acr_http__atom_loop(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return True
    elif al_truthy((lambda b: (al_bool((b <= 32)) or al_bool(al_num_eq(b, 127))))(al_at(s, i))):
        return None
    else:
        return acr_http__atom_loop(s, al_wrap((i + 1)), n)

# Returns t if s is non-empty and safe to place between spaces of an HTTP request line or in Host.
# local
def acr_http__wire_atom_p(s: str) -> bool:
    return ((acr_http__atom_loop(s, 0, al_len(s)) if (al_len(s) > 0) else None) if stringp(s) else None)

# Returns t if every LF found in s at or after pos is directly preceded by CR.
# local
def acr_http__lf_paired_loop(s: str, pos: int) -> bool:
    i = bytes_find_byte(s, pos, 10)
    if (i < 0):
        return True
    elif (al_num_eq(i, 0) or (not al_num_eq(al_at(s, al_wrap((i - 1))), 13))):
        return None
    else:
        return acr_http__lf_paired_loop(s, al_wrap((i + 1)))

# Returns t if every CR found in s[pos..n) is directly followed by LF.
# local
def acr_http__cr_paired_loop(s: str, pos: int, n: int) -> bool:
    i = bytes_find_byte(s, pos, 13)
    if (i < 0):
        return True
    elif ((al_wrap((i + 1)) >= n) or (not al_num_eq(al_at(s, al_wrap((i + 1))), 10))):
        return None
    else:
        return acr_http__cr_paired_loop(s, al_wrap((i + 1)), n)

# Returns t if a request head has no NUL byte and no bare CR or bare LF, so every recipient that
# honors bare LF line ends or NUL truncation sees exactly the same field lines as this parser.
# local
def acr_http__head_framing_ok_p(blk: str) -> bool:
    return (
        (
            acr_http__lf_paired_loop(blk, 0)
            if al_truthy(acr_http__cr_paired_loop(blk, 0, al_len(blk)))
            else None
        )
        if (bytes_find_byte(blk, 0, 0) < 0)
        else None
    )

# Prefixes ", " separators onto duplicate field values given newest-first, yielding arrival order.
# local
def acr_http__dup_chunks_loop(rev_extras: list[str], acc: list[str]) -> list[str]:
    if (rev_extras is None):
        return acc
    else:
        return acr_http__dup_chunks_loop(tail(rev_extras), cons(", ", cons(head(rev_extras), acc)))

# Rewrites each duplicated field in acc to its values joined by ", " in arrival order; Set-Cookie becomes
# a list instead, since a cookie's Expires attribute holds a comma (RFC 9110 5.3).
# local
def acr_http__merge_dups_loop[V](acc0: dict[str, V], dups: dict[str, list[str]], keys: list[str]) -> dict[str, V]:
    acc = (sym("acc") if al_num_eq(0, 1) else acc0)
    if (keys is None):
        return acc
    else:
        k = head(keys)
        nv = (
            cons(acc.get(k), reverse(dups.get(k)))
            if al_equal(k, "set-cookie")
            else bytes_concat(cons(acc.get(k), acr_http__dup_chunks_loop(dups.get(k), None)))
        )
        return acr_http__merge_dups_loop(map_put(acc, k, nv), dups, tail(keys))

# Parses header lines from raw[pos..n) into a map keyed by interned lowercase names, joining repeated
# fields as merge-dups-loop does (repeats are buffered newest-first in dups so joining stays linear).
# Strict mode (requests) returns nil on obs-fold, a missing colon, a non-token name (including
# whitespace before the colon), a control byte in a value, or duplicate Host; lenient mode
# (client responses) skips lines without a colon and trims whitespace around names.
# local
def acr_http__parse_headers_loop(raw: str, pos: int, n: int, acc: dict[str, str], dups: dict[str, list[str]], ndups: int, strict: bool) -> dict[str, str] | None:
    if (pos >= n):
        if al_num_eq(ndups, 0):
            return acc
        else:
            return acr_http__merge_dups_loop(acc, dups, map_keys(dups))
    else:
        crlf = string_find(raw, "\r\n", pos)
        eol = (crlf if (crlf >= 0) else n)
        next_pos = (al_wrap((crlf + 2)) if (crlf >= 0) else n)
        if al_num_eq(eol, pos):
            return acr_http__parse_headers_loop(raw, next_pos, n, acc, dups, ndups, strict)
        else:
            colon = bytes_find_byte(raw, pos, 58)
            if (al_truthy(strict) and
                ((colon < 0) or
                    (colon >= eol) or
                    (not al_truthy(acr_http__token_range_p(raw, pos, colon))) or
                    (not al_truthy(acr_http__no_ctl_loop(raw, al_wrap((colon + 1)), eol))))):
                return None
            elif ((colon < 0) or (colon >= eol)):
                return acr_http__parse_headers_loop(raw, next_pos, n, acc, dups, ndups, strict)
            else:
                klo = (pos if al_truthy(strict) else acr_http__trim_left_idx(raw, pos, colon))
                khi = (colon if al_truthy(strict) else acr_http__trim_right_idx(raw, klo, colon))
                if (khi <= klo):
                    return acr_http__parse_headers_loop(raw, next_pos, n, acc, dups, ndups, strict)
                else:
                    k = acr_http__intern_header_name(raw, klo, khi)
                    vlo = acr_http__trim_left_idx(raw, al_wrap((colon + 1)), eol)
                    vhi = acr_http__trim_right_idx(raw, vlo, eol)
                    v = (al_sub(raw, vlo, vhi) if (vlo < vhi) else "")
                    if (k in acc):
                        if (al_truthy(strict) and al_equal(k, "host")):
                            return None
                        else:
                            return acr_http__parse_headers_loop(raw, next_pos, n, acc, map_put(dups, k, cons(v, (dups.get(k) if (k in dups) else None))), al_wrap((ndups + 1)), strict)
                    else:
                        return acr_http__parse_headers_loop(raw, next_pos, n, map_put(acc, k, v), dups, ndups, strict)

# Returns a canonical static method string when raw[lo..hi) matches a common HTTP method.
# local
def acr_http__intern_method(raw: str, lo: int, hi: int) -> str:
    n = al_wrap((hi - lo))
    if (al_num_eq(n, 3) and al_truthy(string_eq_at(raw, lo, "GET"))):
        return "GET"
    elif (al_num_eq(n, 4) and al_truthy(string_eq_at(raw, lo, "POST"))):
        return "POST"
    elif (al_num_eq(n, 4) and al_truthy(string_eq_at(raw, lo, "HEAD"))):
        return "HEAD"
    elif (al_num_eq(n, 3) and al_truthy(string_eq_at(raw, lo, "PUT"))):
        return "PUT"
    elif (al_num_eq(n, 6) and al_truthy(string_eq_at(raw, lo, "DELETE"))):
        return "DELETE"
    else:
        return al_sub(raw, lo, hi)

# Returns a canonical static HTTP version string when raw[lo..hi) matches HTTP/1.1 or HTTP/1.0.
# local
def acr_http__intern_version(raw: str, lo: int, hi: int) -> str:
    n = al_wrap((hi - lo))
    if (al_num_eq(n, 8) and al_truthy(string_eq_at(raw, lo, "HTTP/1.1"))):
        return "HTTP/1.1"
    elif (al_num_eq(n, 8) and al_truthy(string_eq_at(raw, lo, "HTTP/1.0"))):
        return "HTTP/1.0"
    else:
        return al_sub(raw, lo, hi)

# Returns t if raw[lo..hi) is "HTTP/1." followed by a single minor-version digit.
# local
def acr_http__http1_version_range_p(raw: str, lo: int, hi: int) -> bool:
    return (
        (
            (lambda d: (al_bool((d >= 48)) and al_bool((d <= 57))))(al_at(raw, al_wrap((lo + 7))))
            if al_truthy(string_eq_at(raw, lo, "HTTP/1."))
            else None
        )
        if al_num_eq(al_wrap((hi - lo)), 8)
        else None
    )

# Parses a request line in place, recognizing literal GET/HEAD without scanning their method token.
# Other methods still require a token, and all targets and versions receive the same checks.
# local
def acr_http__parse_request_line_range(raw: str, start: int, n: int) -> AcrHttp__ReqLine:
    known = ("GET" if al_truthy(string_eq_at(raw, start, "GET ")) else ("HEAD" if al_truthy(string_eq_at(raw, start, "HEAD ")) else None))
    sp1 = (bytes_find_byte(raw, start, 32) if (known is None) else al_wrap((start + al_len(known))))
    if ((sp1 <= start) or (sp1 >= n)):
        return [sym("err"), "bad request line", "", "", ""]
    else:
        sp2 = bytes_find_byte(raw, al_wrap((sp1 + 1)), 32)
        if ((sp2 <= al_wrap((sp1 + 1))) or (al_wrap((sp2 + 1)) >= n)):
            return [sym("err"), "bad request line", "", "", ""]
        else:
            tlo = al_wrap((sp1 + 1))
            if (not (((not (known is None)) or al_truthy(acr_http__token_range_p(raw, start, sp1))) and
                al_truthy(acr_http__atom_loop(raw, tlo, sp2)) and
                al_truthy(acr_http__http1_version_range_p(raw, al_wrap((sp2 + 1)), n)))):
                return [sym("err"), "bad request line", "", "", ""]
            else:
                method = (acr_http__intern_method(raw, start, sp1) if (known is None) else known)
                qidx = bytes_find_byte(raw, tlo, 63)
                has_q = (al_bool((qidx >= tlo)) and al_bool((qidx < sp2)))
                path = (al_sub(raw, tlo, qidx) if al_truthy(has_q) else al_sub(raw, tlo, sp2))
                query = (al_sub(raw, al_wrap((qidx + 1)), sp2) if al_truthy(has_q) else "")
                version = acr_http__intern_version(raw, al_wrap((sp2 + 1)), n)
                return [sym("ok"), method, path, query, version]

# Parses an HTTP/1.1 status line into #('ok version status reason) or #('err detail 0 "").
# local
def acr_http__parse_status_line(line: str) -> AcrHttp__StatusLine:
    n = al_len(line)
    sp1 = bytes_find_byte(line, 0, 32)
    if (sp1 <= 0):
        return [sym("err"), "bad status line", 0, ""]
    else:
        version = al_sub(line, 0, sp1)
        sp2 = bytes_find_byte(line, al_wrap((sp1 + 1)), 32)
        code_str = (al_sub(line, al_wrap((sp1 + 1)), sp2) if (sp2 >= 0) else al_sub(line, al_wrap((sp1 + 1)), n))
        reason = (al_sub(line, al_wrap((sp2 + 1)), n) if ((sp2 >= 0) and (al_wrap((sp2 + 1)) < n)) else "")
        code = acr_http__parse_nonneg_int(code_str)
        if ((code < 100) or (code > 999)):
            return [sym("err"), "invalid status code", 0, ""]
        else:
            return [sym("ok"), version, code, reason]

# Scans comma-separated HTTP header tokens in val[pos..n) for an exact case-insensitive match to target-lower.
# local
def acr_http__header_has_token_ci_loop(val: str, pos: int, n: int, target_lower: str) -> bool:
    if (pos >= n):
        return None
    else:
        comma = bytes_find_byte(val, pos, 44)
        seg_end = (comma if (comma >= 0) else n)
        lo = acr_http__trim_left_idx(val, pos, seg_end)
        hi = acr_http__trim_right_idx(val, lo, seg_end)
        if al_truthy(acr_http__eq_ci_slice_p(val, lo, hi, target_lower)):
            return True
        elif (comma < 0):
            return None
        else:
            return acr_http__header_has_token_ci_loop(val, al_wrap((comma + 1)), n, target_lower)

# Returns t if comma-separated HTTP header value val contains exact token target-lower (case-insensitive).
# local
def acr_http__header_has_token_ci_p(val: str, target_lower: str) -> bool:
    return acr_http__header_has_token_ci_loop(val, 0, al_len(val), target_lower)

# Determines whether an HTTP connection should be kept alive given version and lowercased headers.
# local
def acr_http__should_keep_alive_p(version: str, headers: dict[str, str]) -> bool:
    conn = (headers.get("connection") if ("connection" in headers) else "")
    if al_num_eq(al_len(conn), 0):
        return al_bool((not al_equal(version, "HTTP/1.0")))
    elif (al_equal(conn, "keep-alive") or al_equal(conn, "Keep-Alive")):
        return True
    elif (al_equal(conn, "close") or al_equal(conn, "Close")):
        return None
    elif al_truthy(acr_http__header_has_token_ci_p(conn, "close")):
        return None
    elif al_equal(version, "HTTP/1.0"):
        return acr_http__header_has_token_ci_p(conn, "keep-alive")
    else:
        return True

# Accepts URI unreserved and sub-delimiter bytes; duplicate Host lines are rejected separately.
# local
def acr_http__host_name_byte_p(b: int) -> bool:
    return (
        (al_bool((b >= 65)) and al_bool((b <= 90))) or
        (
            (al_bool((b >= 97)) and al_bool((b <= 122))) or
            (
                (al_bool((b >= 48)) and al_bool((b <= 57))) or
                (
                    al_bool(al_num_eq(b, 45)) or
                    (
                        al_bool(al_num_eq(b, 46)) or
                        (
                            al_bool(al_num_eq(b, 95)) or
                            (
                                al_bool(al_num_eq(b, 126)) or
                                (
                                    al_bool(al_num_eq(b, 33)) or
                                    (
                                        al_bool(al_num_eq(b, 36)) or
                                        (
                                            al_bool(al_num_eq(b, 38)) or
                                            (
                                                al_bool(al_num_eq(b, 39)) or
                                                (
                                                    al_bool(al_num_eq(b, 40)) or
                                                    (
                                                        al_bool(al_num_eq(b, 41)) or
                                                        (
                                                            al_bool(al_num_eq(b, 42)) or
                                                            (
                                                                al_bool(al_num_eq(b, 43)) or
                                                                (al_bool(al_num_eq(b, 44)) or (al_bool(al_num_eq(b, 59)) or al_bool(al_num_eq(b, 61))))
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Validates a URI registered name in place, including well-formed percent escapes.
# local
def acr_http__host_name_loop(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return True
    else:
        b = al_at(s, i)
        if al_truthy(acr_http__host_name_byte_p(b)):
            return acr_http__host_name_loop(s, al_wrap((i + 1)), n)
        elif al_num_eq(b, 37):
            return (
                (
                    (
                        acr_http__host_name_loop(s, al_wrap((i + 3)), n)
                        if (acr_http__hex_digit_val(al_at(s, al_wrap((i + 2)))) >= 0)
                        else None
                    )
                    if (acr_http__hex_digit_val(al_at(s, al_wrap((i + 1)))) >= 0)
                    else None
                )
                if (al_wrap((i + 2)) < n)
                else None
            )
        else:
            return None

# Checks a URI port's decimal syntax without imposing a machine-integer limit on the grammar.
# local
def acr_http__host_port_loop(s: str, i: int, n: int) -> bool:
    return (
        True
        if (i >= n)
        else (
            lambda b:
                (
                    (acr_http__host_port_loop(s, al_wrap((i + 1)), n) if (b <= 57) else None)
                    if (b >= 48)
                    else None
                )
        )(al_at(s, i))
    )

# Checks the nonempty address suffix of an IPvFuture literal.
# local
def acr_http__host_future_address_loop(s: str, i: int, end: int) -> bool:
    return (
        True
        if (i >= end)
        else (
            lambda b:
                (
                    acr_http__host_future_address_loop(s, al_wrap((i + 1)), end)
                    if al_truthy(al_or(acr_http__host_name_byte_p(b), lambda: al_bool(al_num_eq(b, 58))))
                    else None
                )
        )(al_at(s, i))
    )

# Checks the hex version before the separating dot in a bracketed IPvFuture literal.
# local
def acr_http__host_future_version_loop(s: str, i: int, end: int) -> bool:
    return (
        (
            lambda b:
                (acr_http__host_future_version_loop(s, al_wrap((i + 1)), end) if (acr_http__hex_digit_val(b) >= 0) else ((
                    (
                        acr_http__host_future_address_loop(s, al_wrap((i + 1)), end)
                        if (al_wrap((i + 1)) < end)
                        else None
                    )
                    if (i > 2)
                    else None
                ) if al_num_eq(b, 46) else None))
        )(al_at(s, i))
        if (i < end)
        else None
    )

# Reuses TLS's IPv6 parser via exact IP identity matching rather than accepting malformed literals.
# local
def acr_http__host_ip_literal_p(s: str, end: int) -> bool:
    first = al_at(s, 1)
    if (al_num_eq(first, 86) or al_num_eq(first, 118)):
        return acr_http__host_future_version_loop(s, 2, end)
    else:
        literal = al_sub(s, 0, al_wrap((end + 1)))
        return (
            tls.acr_tls_hostname_match(literal, [literal], "", True)
            if (bytes_find_byte(literal, 1, 58) >= 0)
            else None
        )

# Detects an explicit target authority, for which an empty Host field is not valid.
# local
def acr_http__target_authority_p(method: str, path: str) -> bool:
    return (
        True
        if al_equal(method, "CONNECT")
        else (
            (
                lambda colon:
                    (
                        lambda first:
                            (
                                (
                                    (al_bool((first < al_len(path))) and al_bool((not al_num_eq(al_at(path, first), 47))))
                                    if al_truthy(string_eq_at(path, colon, "://"))
                                    else None
                                )
                                if (colon > 0)
                                else None
                            )
                    )(al_wrap((colon + 3)))
            )(bytes_find_byte(path, 0, 58))
            if (not al_truthy(acr_http__starts_with_p(path, "/")))
            else None
        )
    )

# Validates the single Host field. HTTP/1.0 may omit it, and a target with no authority
# may carry an explicitly empty value. The header parser has already removed outer OWS.
# local
def acr_http__request_host_ok_p(version: str, method: str, path: str, headers: dict[str, str]) -> bool:
    host = headers.get("host")
    if (host is None):
        return al_equal(version, "HTTP/1.0")
    else:
        n = al_len(host)
        if al_num_eq(n, 0):
            return al_bool((not al_truthy(acr_http__target_authority_p(method, path))))
        elif al_num_eq(al_at(host, 0), 91):
            end = bytes_find_byte(host, 1, 93)
            after = al_wrap((end + 1))
            return (
                (
                    (
                        True
                        if al_num_eq(after, n)
                        else (
                            acr_http__host_port_loop(host, al_wrap((after + 1)), n)
                            if al_num_eq(al_at(host, after), 58)
                            else None
                        )
                    )
                    if al_truthy(acr_http__host_ip_literal_p(host, end))
                    else None
                )
                if (end > 1)
                else None
            )
        else:
            colon = bytes_find_byte(host, 0, 58)
            end = (n if (colon < 0) else colon)
            return (
                (
                    (True if al_num_eq(end, n) else acr_http__host_port_loop(host, al_wrap((end + 1)), n))
                    if al_truthy(acr_http__host_name_loop(host, 0, end))
                    else None
                )
                if (end > 0)
                else None
            )

# Finds the delimiter from a pipeline cursor without copying the head. The returned start belongs
# to the returned buffer: a split read compacts the unread suffix before appending new bytes.
# local
# !caps: !io
def acr_http__read_header_range(fd: int, buf: str, start: int, max_bytes: int, timeout_ms: int, scan_from: int) -> tuple[str, str, int, int]:
    blen = al_len(buf)
    pending = al_wrap((blen - start))
    idx = (-1 if al_num_eq(pending, 0) else string_find(buf, "\r\n\r\n", scan_from))
    if (idx >= 0):
        if (al_wrap((idx - start)) > max_bytes):
            return [sym("too-large"), "header too large", 0, 0]
        else:
            return [sym("ok"), buf, idx, start]
    elif (pending >= al_wrap((max_bytes + 4))):
        return [sym("too-large"), "header too large", 0, 0]
    else:
        rem = al_wrap((al_wrap((max_bytes + 4)) - pending))
        want = (rem if (rem < 4096) else 4096)
        chunk = net.acr_tcp_read_opt(fd, want, timeout_ms)
        if (chunk is None):
            return [sym("timeout"), "header read timeout", 0, 0]
        elif al_num_eq(al_len(chunk), 0):
            if al_num_eq(pending, 0):
                return [sym("eof"), "clean eof", 0, 0]
            else:
                return [sym("eof-partial"), "unexpected eof in headers", 0, 0]
        elif al_num_eq(pending, 0):
            return acr_http__read_header_range(fd, chunk, 0, max_bytes, timeout_ms, 0)
        else:
            next_buf = ((buf if al_num_eq(start, 0) else al_sub(buf, start, blen)) + chunk)
            next_scan = (al_wrap((pending - 3)) if (pending > 3) else 0)
            return acr_http__read_header_range(fd, next_buf, 0, max_bytes, timeout_ms, next_scan)

# Extracts the body or pipeline bytes after the delimiter, sharing the empty string when possible.
# local
def acr_http__after_header(buf: str, idx: int) -> str:
    start = al_wrap((idx + 4))
    n = al_len(buf)
    if al_num_eq(start, n):
        return ""
    else:
        return al_sub(buf, start, n)

# Materializes both parts for consumers that need an independent header string.
# local
# !caps: !io
def acr_http__read_header_block(fd: int, buf: str, max_bytes: int, timeout_ms: int, scan_from: int) -> AcrHttp__RdRes:
    hr = acr_http__read_header_range(fd, buf, 0, max_bytes, timeout_ms, scan_from)
    if al_eq(al_at(hr, 0), sym("ok")):
        return [
            sym("ok"),
            al_sub((al_at(hr, 1)), 0, al_at(hr, 2)),
            acr_http__after_header(al_at(hr, 1), al_at(hr, 2))
        ]
    else:
        return [al_at(hr, 0), al_at(hr, 1), ""]

# Reads remaining bytes into reversed chunk list until exactly want bytes are collected.
# local
# !caps: !io
def acr_http__read_exact_loop(fd: int, want: int, got: int, timeout_ms: int, chunks: list[str]) -> AcrHttp__RdRes:
    if (got >= want):
        return [sym("ok"), bytes_concat(reverse(chunks)), ""]
    else:
        rem = al_wrap((want - got))
        ask = (rem if (rem < 16384) else 16384)
        chunk = net.acr_tcp_read_opt(fd, ask, timeout_ms)
        if ((chunk is None) or al_num_eq(al_len(chunk), 0)):
            return [sym("err"), "unexpected eof or timeout reading body", ""]
        else:
            return acr_http__read_exact_loop(fd, want, al_wrap((got + al_len(chunk))), timeout_ms, cons(chunk, chunks))

# Reads exactly want bytes starting from buf then fd, returning #('ok body rest-buf) or #('err detail "").
# local
# !caps: !io
def acr_http__read_exact_body(fd: int, buf: str, want: int, timeout_ms: int) -> AcrHttp__RdRes:
    blen = al_len(buf)
    if (want <= 0):
        return [sym("ok"), "", buf]
    elif (blen >= want):
        return [sym("ok"), al_sub(buf, 0, want), al_sub(buf, want, blen)]
    elif al_num_eq(blen, 0):
        return acr_http__read_exact_loop(fd, want, 0, timeout_ms, None)
    else:
        return acr_http__read_exact_loop(fd, want, blen, timeout_ms, [buf])

# Reads bytes until "\r\n" (bounded by max-line), returning #('ok line rest-buf) or #('err detail "").
# local
# !caps: !io
def acr_http__read_line_crlf(fd: int, buf: str, max_line: int, timeout_ms: int, scan_from: int) -> AcrHttp__RdRes:
    idx = string_find(buf, "\r\n", scan_from)
    if (idx >= 0):
        if (idx > max_line):
            return [sym("err"), "line too long", ""]
        else:
            return [sym("ok"), al_sub(buf, 0, idx), al_sub(buf, al_wrap((idx + 2)), al_len(buf))]
    else:
        blen = al_len(buf)
        if (blen >= al_wrap((max_line + 2))):
            return [sym("err"), "line too long", ""]
        else:
            rem = al_wrap((al_wrap((max_line + 2)) - blen))
            want = (rem if (rem < 1024) else 1024)
            chunk = net.acr_tcp_read_opt(fd, want, timeout_ms)
            if ((chunk is None) or al_num_eq(al_len(chunk), 0)):
                return [sym("err"), "unexpected eof or timeout reading line", ""]
            else:
                next_buf = (chunk if al_num_eq(blen, 0) else (buf + chunk))
                next_scan = (al_wrap((blen - 1)) if (blen > 1) else 0)
                return acr_http__read_line_crlf(fd, next_buf, max_line, timeout_ms, next_scan)

# Consumes trailing chunked headers until an empty CRLF line, returning #('ok "" rest-buf) or #('err detail "").
# Trailer lines holding control bytes (a bare CR or LF line end) are rejected so the trailer section
# cannot end at a different offset for a recipient that honors bare LF.
# local
# !caps: !io
def acr_http__consume_trailers(fd: int, buf: str, timeout_ms: int, max_lines: int) -> AcrHttp__RdRes:
    if (max_lines <= 0):
        return [sym("err"), "too many trailer lines", ""]
    else:
        lr = acr_http__read_line_crlf(fd, buf, 8192, timeout_ms, 0)
        if (not al_eq(al_at(lr, 0), sym("ok"))):
            return lr
        else:
            line = al_at(lr, 1)
            rest = al_at(lr, 2)
            if al_num_eq(al_len(line), 0):
                return [sym("ok"), "", rest]
            elif (not al_truthy(acr_http__no_ctl_loop(line, 0, al_len(line)))):
                return [sym("err"), "invalid trailer line", ""]
            else:
                return acr_http__consume_trailers(fd, rest, timeout_ms, al_wrap((max_lines - 1)))

# Reads HTTP/1.1 chunked transfer-encoded body chunks, returning #('ok body rest-buf),
# #('body-too-large detail ""), or #('err detail ""). Checks 61-bit sum wrap before max-body - total.
# local
# !caps: !io
def acr_http__read_chunked_loop(fd: int, buf: str, max_body: int, timeout_ms: int, total: int, parts: list[str]) -> AcrHttp__RdRes:
    lr = acr_http__read_line_crlf(fd, buf, 1024, timeout_ms, 0)
    if (not al_eq(al_at(lr, 0), sym("ok"))):
        return lr
    else:
        sz_line = al_at(lr, 1)
        buf1 = al_at(lr, 2)
        sz = acr_http__parse_hex_int(sz_line)
        if (sz < 0):
            return [sym("err"), "invalid chunk size", ""]
        elif al_num_eq(sz, 0):
            tr = acr_http__consume_trailers(fd, buf1, timeout_ms, 64)
            if (not al_eq(al_at(tr, 0), sym("ok"))):
                return tr
            else:
                return [sym("ok"), bytes_concat(reverse(parts)), al_at(tr, 2)]
        elif (sz > al_wrap((1152921504606846975 - total))):
            return [sym("err"), "chunk size overflow", ""]
        elif (sz > al_wrap((max_body - total))):
            return [sym("body-too-large"), "chunked body too large", ""]
        else:
            br = acr_http__read_exact_body(fd, buf1, sz, timeout_ms)
            if (not al_eq(al_at(br, 0), sym("ok"))):
                return br
            else:
                chunk_data = al_at(br, 1)
                buf2 = al_at(br, 2)
                cr = acr_http__read_exact_body(fd, buf2, 2, timeout_ms)
                if (not al_eq(al_at(cr, 0), sym("ok"))):
                    return cr
                elif (not al_equal(al_at(cr, 1), "\r\n")):
                    return [sym("err"), "missing chunk CRLF", ""]
                else:
                    return acr_http__read_chunked_loop(fd, al_at(cr, 2), max_body, timeout_ms, al_wrap((total + sz)), cons(chunk_data, parts))

# Reads all remaining bytes from fd until clean EOF, bounded by max-body.
# local
# !caps: !io
def acr_http__read_until_eof_loop(fd: int, max_body: int, timeout_ms: int, total: int, chunks: list[str]) -> AcrHttp__RdRes:
    if (total >= max_body):
        return [sym("err"), "body too large", ""]
    else:
        rem = al_wrap((max_body - total))
        ask = (rem if (rem < 16384) else 16384)
        chunk = net.acr_tcp_read_opt(fd, ask, timeout_ms)
        if (chunk is None):
            return [sym("err"), "timeout reading body", ""]
        elif al_num_eq(al_len(chunk), 0):
            return [sym("ok"), bytes_concat(reverse(chunks)), ""]
        else:
            return acr_http__read_until_eof_loop(fd, max_body, timeout_ms, al_wrap((total + al_len(chunk))), cons(chunk, chunks))

# Absolute monotonic deadline for a timeout in milliseconds (a negative timeout waits indefinitely).
# local
# !caps: !io
def acr_http__tls_chunk_deadline(timeout_ms: int) -> int:
    if (timeout_ms < 0):
        return -1
    else:
        return al_wrap((sys_time_ns() + al_wrap(((86400000 if (timeout_ms > 86400000) else timeout_ms) * 1000000))))

# Milliseconds left before deadline-ns: -1 waits forever, 0 once it has expired.
# local
# !caps: !io
def acr_http__tls_chunk_ms_left(deadline_ns: int) -> int:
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
def acr_http__tls_read_chunk_loop(conn: tls.Tlsconnection, deadline_ns: int, rem_empty: int) -> P:
    rd = tls.acr_tls_read(conn, acr_http__tls_chunk_ms_left(deadline_ns))
    if (rd is None):
        result = None
    elif al_eq(tail(rd), sym("eof")):
        result = cons(head(rd), "")
    elif (not stringp(tail(rd))):
        result = None
    elif al_num_eq(al_len(tail(rd)), 0):
        if (rem_empty <= 0):
            result = None
        else:
            result = acr_http__tls_read_chunk_loop(head(rd), deadline_ns, al_wrap((rem_empty - 1)))
    else:
        result = cons(head(rd), tail(rd))
    assert al_truthy(pair(tls.tlsconnection, str)), "ensures"
    return result

# Reads one decrypted TLS application data chunk, returning (? (pair TLSConnection str)) where ""
# means authenticated close_notify EOF (never an empty record).
# local
# !caps: !io
def acr_http__tls_read_chunk(conn: tls.Tlsconnection, timeout_ms: int) -> P:
    result = acr_http__tls_read_chunk_loop(conn, acr_http__tls_chunk_deadline(timeout_ms), 16)
    assert al_truthy(pair(tls.tlsconnection, str)), "ensures"
    return result

# Reads bytes over TLS until "\r\n\r\n" is found (bounded by max-bytes), returning TlsHdrRes.
# local
# !caps: !io
def acr_http__tls_read_header_block(conn: tls.Tlsconnection, buf: str, max_bytes: int, timeout_ms: int, scan_from: int) -> AcrHttp__TlsHdrRes:
    blen = al_len(buf)
    if al_num_eq(blen, 0):
        rd = acr_http__tls_read_chunk(conn, timeout_ms)
        if (rd is None):
            return AcrHttp__TlsHdrErr(conn, sym("timeout"), "header read timeout")
        elif al_num_eq(al_len(tail(rd)), 0):
            return AcrHttp__TlsHdrErr(head(rd), sym("eof"), "clean eof")
        else:
            return acr_http__tls_read_header_block(head(rd), tail(rd), max_bytes, timeout_ms, 0)
    else:
        idx = string_find(buf, "\r\n\r\n", scan_from)
        if (idx >= 0):
            if (idx > max_bytes):
                return AcrHttp__TlsHdrErr(conn, sym("too-large"), "header too large")
            else:
                after = al_wrap((idx + 4))
                return AcrHttp__TlsHdrOk(
                    conn,
                    al_sub(buf, 0, idx),
                    ("" if al_num_eq(after, blen) else al_sub(buf, after, blen))
                )
        elif (blen >= al_wrap((max_bytes + 4))):
            return AcrHttp__TlsHdrErr(conn, sym("too-large"), "header too large")
        else:
            rd = acr_http__tls_read_chunk(conn, timeout_ms)
            if (rd is None):
                return AcrHttp__TlsHdrErr(conn, sym("timeout"), "header read timeout")
            elif al_num_eq(al_len(tail(rd)), 0):
                return AcrHttp__TlsHdrErr(head(rd), sym("eof-partial"), "unexpected eof in headers")
            else:
                next_buf = (buf + tail(rd))
                next_scan = (al_wrap((blen - 3)) if (blen > 3) else 0)
                return acr_http__tls_read_header_block(head(rd), next_buf, max_bytes, timeout_ms, next_scan)

# Reads remaining TLS bytes into reversed chunk list until at least want bytes are collected.
# local
# !caps: !io
def acr_http__tls_read_exact_loop(conn: tls.Tlsconnection, want: int, got: int, timeout_ms: int, chunks: list[str]) -> AcrHttp__TlsBufRes:
    if (got >= want):
        joined = bytes_concat(reverse(chunks))
        jlen = al_len(joined)
        return AcrHttp__TlsBufOk(
            conn,
            al_sub(joined, 0, want),
            ("" if al_num_eq(jlen, want) else al_sub(joined, want, jlen))
        )
    else:
        rd = acr_http__tls_read_chunk(conn, timeout_ms)
        if (rd is None):
            return AcrHttp__TlsBufErr(conn, "unexpected eof or timeout reading body")
        elif al_num_eq(al_len(tail(rd)), 0):
            return AcrHttp__TlsBufErr(head(rd), "unexpected eof reading body")
        else:
            return acr_http__tls_read_exact_loop(head(rd), want, al_wrap((got + al_len(tail(rd)))), timeout_ms, cons(tail(rd), chunks))

# Reads exactly want bytes starting from buf then TLS connection conn, preserving excess bytes.
# local
# !caps: !io
def acr_http__tls_read_exact_body(conn: tls.Tlsconnection, buf: str, want: int, timeout_ms: int) -> AcrHttp__TlsBufRes:
    blen = al_len(buf)
    if (want <= 0):
        return AcrHttp__TlsBufOk(conn, "", buf)
    elif (blen >= want):
        return AcrHttp__TlsBufOk(conn, al_sub(buf, 0, want), al_sub(buf, want, blen))
    elif al_num_eq(blen, 0):
        return acr_http__tls_read_exact_loop(conn, want, 0, timeout_ms, None)
    else:
        return acr_http__tls_read_exact_loop(conn, want, blen, timeout_ms, [buf])

# Reads bytes over TLS until "\r\n" (bounded by max-line), returning TlsBufRes.
# local
# !caps: !io
def acr_http__tls_read_line_crlf(conn: tls.Tlsconnection, buf: str, max_line: int, timeout_ms: int, scan_from: int) -> AcrHttp__TlsBufRes:
    idx = string_find(buf, "\r\n", scan_from)
    if (idx >= 0):
        if (idx > max_line):
            return AcrHttp__TlsBufErr(conn, "line too long")
        else:
            return AcrHttp__TlsBufOk(conn, al_sub(buf, 0, idx), al_sub(buf, al_wrap((idx + 2)), al_len(buf)))
    else:
        blen = al_len(buf)
        if (blen >= al_wrap((max_line + 2))):
            return AcrHttp__TlsBufErr(conn, "line too long")
        else:
            rd = acr_http__tls_read_chunk(conn, timeout_ms)
            if (rd is None):
                return AcrHttp__TlsBufErr(conn, "unexpected eof or timeout reading line")
            elif al_num_eq(al_len(tail(rd)), 0):
                return AcrHttp__TlsBufErr(head(rd), "unexpected eof reading line")
            else:
                next_buf = (tail(rd) if al_num_eq(blen, 0) else (buf + tail(rd)))
                next_scan = (al_wrap((blen - 1)) if (blen > 1) else 0)
                return acr_http__tls_read_line_crlf(head(rd), next_buf, max_line, timeout_ms, next_scan)

# Consumes trailing chunked headers over TLS until an empty CRLF line.
# local
# !caps: !io
def acr_http__tls_consume_trailers(conn: tls.Tlsconnection, buf: str, timeout_ms: int, max_lines: int) -> AcrHttp__TlsBufRes:
    if (max_lines <= 0):
        return AcrHttp__TlsBufErr(conn, "too many trailer lines")
    else:
        match acr_http__tls_read_line_crlf(conn, buf, 8192, timeout_ms, 0):
            case AcrHttp__TlsBufErr(c1, msg):
                return AcrHttp__TlsBufErr(c1, msg)
            case AcrHttp__TlsBufTooLarge(c1, msg):
                return AcrHttp__TlsBufTooLarge(c1, msg)
            case AcrHttp__TlsBufOk(c1, line, rest):
                if al_num_eq(al_len(line), 0):
                    return AcrHttp__TlsBufOk(c1, "", rest)
                elif (not al_truthy(acr_http__no_ctl_loop(line, 0, al_len(line)))):
                    return AcrHttp__TlsBufErr(c1, "invalid trailer line")
                else:
                    return acr_http__tls_consume_trailers(c1, rest, timeout_ms, al_wrap((max_lines - 1)))

# Reads HTTP/1.1 chunked transfer-encoded body chunks over TLS 1.3.
# Checks 61-bit sum wrap before max-body - total and distinguishes body-too-large (413) from parse errors.
# local
# !caps: !io
def acr_http__tls_read_chunked_loop(conn: tls.Tlsconnection, buf: str, max_body: int, timeout_ms: int, total: int, parts: list[str]) -> AcrHttp__TlsBufRes:
    match acr_http__tls_read_line_crlf(conn, buf, 1024, timeout_ms, 0):
        case AcrHttp__TlsBufErr(c1, msg):
            return AcrHttp__TlsBufErr(c1, msg)
        case AcrHttp__TlsBufTooLarge(c1, msg):
            return AcrHttp__TlsBufTooLarge(c1, msg)
        case AcrHttp__TlsBufOk(c1, sz_line, buf1):
            sz = acr_http__parse_hex_int(sz_line)
            if (sz < 0):
                return AcrHttp__TlsBufErr(c1, "invalid chunk size")
            elif al_num_eq(sz, 0):
                match acr_http__tls_consume_trailers(c1, buf1, timeout_ms, 64):
                    case AcrHttp__TlsBufErr(c2, msg):
                        return AcrHttp__TlsBufErr(c2, msg)
                    case AcrHttp__TlsBufTooLarge(c2, msg):
                        return AcrHttp__TlsBufTooLarge(c2, msg)
                    case AcrHttp__TlsBufOk(c2, _, rest):
                        return AcrHttp__TlsBufOk(c2, bytes_concat(reverse(parts)), rest)
            elif (sz > al_wrap((1152921504606846975 - total))):
                return AcrHttp__TlsBufErr(c1, "chunk size overflow")
            elif (sz > al_wrap((max_body - total))):
                return AcrHttp__TlsBufTooLarge(c1, "chunked body too large")
            else:
                match acr_http__tls_read_exact_body(c1, buf1, sz, timeout_ms):
                    case AcrHttp__TlsBufErr(c2, msg):
                        return AcrHttp__TlsBufErr(c2, msg)
                    case AcrHttp__TlsBufTooLarge(c2, msg):
                        return AcrHttp__TlsBufTooLarge(c2, msg)
                    case AcrHttp__TlsBufOk(c2, chunk_data, buf2):
                        match acr_http__tls_read_exact_body(c2, buf2, 2, timeout_ms):
                            case AcrHttp__TlsBufErr(c3, msg):
                                return AcrHttp__TlsBufErr(c3, msg)
                            case AcrHttp__TlsBufTooLarge(c3, msg):
                                return AcrHttp__TlsBufTooLarge(c3, msg)
                            case AcrHttp__TlsBufOk(c3, crlf, buf3):
                                if (not al_equal(crlf, "\r\n")):
                                    return AcrHttp__TlsBufErr(c3, "missing chunk CRLF")
                                else:
                                    return acr_http__tls_read_chunked_loop(c3, buf3, max_body, timeout_ms, al_wrap((total + sz)), cons(chunk_data, parts))

# Reads all remaining TLS application data until authenticated close_notify EOF, bounded by max-body.
# local
# !caps: !io
def acr_http__tls_read_until_eof_loop(conn: tls.Tlsconnection, max_body: int, timeout_ms: int, total: int, chunks: list[str]) -> AcrHttp__TlsBufRes:
    if (total >= max_body):
        return AcrHttp__TlsBufTooLarge(conn, "body too large")
    else:
        rd = acr_http__tls_read_chunk(conn, timeout_ms)
        if (rd is None):
            return AcrHttp__TlsBufErr(conn, "timeout reading body")
        elif al_num_eq(al_len(tail(rd)), 0):
            return AcrHttp__TlsBufOk(head(rd), bytes_concat(reverse(chunks)), "")
        else:
            c1 = head(rd)
            d1 = tail(rd)
            if (al_wrap((total + al_len(d1))) > max_body):
                return AcrHttp__TlsBufTooLarge(c1, "body too large")
            else:
                return acr_http__tls_read_until_eof_loop(c1, max_body, timeout_ms, al_wrap((total + al_len(d1))), cons(d1, chunks))

# Builds an HTTP response map with :status, :headers, and :body fields.
def acr_http__acr_http_response[K, U, V](status: int, headers: dict[K, U] | None, body: str) -> dict[str, V]:
    return acr_http__hrec({
        sym(":status"): status,
        sym(":headers"): (headers if mapp(headers) else {}),
        sym(":body"): (body if stringp(body) else "")
    })

# Builds a JSON HTTP response with Content-Type: application/json; charset=utf-8.
def acr_http__acr_http_json[V](status: int, body: str) -> dict[str, V]:
    return acr_http__acr_http_response(status, {"content-type": "application/json; charset=utf-8"}, body)

# Builds a plain-text HTTP response with Content-Type: text/plain; charset=utf-8.
def acr_http__acr_http_text[V](status: int, body: str) -> dict[str, V]:
    return acr_http__acr_http_response(status, {"content-type": "text/plain; charset=utf-8"}, body)

# Strip CR/LF/NUL bytes from header names/values to prevent HTTP response splitting / CRLF injection.
# local
def acr_http__strip_crlf_loop(s: str, i: int, n: int, acc: list[str]) -> str:
    if (i >= n):
        return bytes_concat(reverse(acc))
    else:
        c = al_at(s, i)
        if (al_num_eq(c, 13) or al_num_eq(c, 10) or al_num_eq(c, 0)):
            return acr_http__strip_crlf_loop(s, al_wrap((i + 1)), n, acc)
        else:
            return acr_http__strip_crlf_loop(s, al_wrap((i + 1)), n, cons(bytes_byte(c), acc))

# Sanitize a header token or value string by removing any CR, LF, or NUL bytes (zero-copy when clean).
# bytes-find-byte takes (s start byte): each probe scans the whole string from index 0.
# local
def acr_http__sanitize_hdr_str(s: str) -> str:
    if ((bytes_find_byte(s, 0, 13) < 0) and
        (bytes_find_byte(s, 0, 10) < 0) and
        (bytes_find_byte(s, 0, 0) < 0)):
        return s
    else:
        return acr_http__strip_crlf_loop(s, 0, al_len(s), None)

# Serializes one reversed "Name: cookie" line per element of cookies (none for an empty list), because a
# cookie's Expires attribute holds a comma and repeated Set-Cookie fields cannot be joined.
# local
def acr_http__format_cookies_loop[C](ks: str, cookies0: C, acc: list[str]) -> list[str]:
    cookies = (sym("cs") if al_num_eq(0, 1) else cookies0)
    if pairp(cookies):
        return acr_http__format_cookies_loop(ks, tail(cookies), cons((ks + ": " + acr_http__sanitize_hdr_str(str(head(cookies))) + "\r\n"), acc))
    else:
        return acc

# Emit only valid field names, and use the same OWS-trimmed spelling for wire output and framing.
# Return #(chunks has-cl has-conn has-te has-host), with at most one caller-supplied Content-Length.
# local
def acr_http__format_headers_tracked[K, U](hdrs: dict[K, U], keys: list[K], acc: list[str], has_cl: bool, has_conn: bool, has_te: bool, has_host: bool, drop_cl: bool, drop_te: bool) -> AcrHttp__HdrState:
    if (keys is None):
        return [acc, has_cl, has_conn, has_te, has_host]
    else:
        k0 = head(keys)
        name = acr_http__trim_ows(str(k0))
        n = al_len(name)
        cl = (acr_http__eq_ci_slice_p(name, 0, 14, "content-length") if al_num_eq(n, 14) else None)
        te = (acr_http__eq_ci_slice_p(name, 0, 17, "transfer-encoding") if al_num_eq(n, 17) else None)
        if ((al_truthy(cl) and (al_truthy(drop_cl) or al_truthy(has_cl))) or
            (al_truthy(te) and al_truthy(drop_te)) or
            (not al_truthy(acr_http__token_range_p(name, 0, n)))):
            return acr_http__format_headers_tracked(hdrs, tail(keys), acc, has_cl, has_conn, has_te, has_host, drop_cl, drop_te)
        else:
            v = (sym("v") if al_num_eq(0, 1) else hdrs.get(k0))
            lines = (
                acr_http__format_cookies_loop(name, v, acc)
                if (al_num_eq(n, 10) and
                    al_truthy(acr_http__eq_ci_slice_p(name, 0, 10, "set-cookie")) and
                    ((v is None) or pairp(v)))
                else cons((name + ": " + acr_http__sanitize_hdr_str(str(v)) + "\r\n"), acc)
            )
            return acr_http__format_headers_tracked(hdrs, tail(keys), lines, (has_cl if al_truthy(has_cl) else cl), (
                has_conn
                if al_truthy(has_conn)
                else (acr_http__eq_ci_slice_p(name, 0, 10, "connection") if al_num_eq(n, 10) else None)
            ), (has_te if al_truthy(has_te) else te), (
                has_host
                if al_truthy(has_host)
                else (acr_http__eq_ci_slice_p(name, 0, 4, "host") if al_num_eq(n, 4) else None)
            ), drop_cl, drop_te)

# Returns t if status forbids a response body and an implied Content-Length (1xx, 204, 304).
# local
def acr_http__status_no_body_p[A](status: A) -> bool:
    s = (sym("status") if al_num_eq(0, 1) else status)
    return (
        numberp(s) and
        (
            al_bool((not f64p(s))) and
            (
                (al_bool((s >= 100)) and al_bool((s < 200))) or
                (al_bool(al_num_eq(s, 204)) or al_bool(al_num_eq(s, 304)))
            )
        )
    )

# Returns t if status is informational (1xx), which a client never takes as the final response to a request.
# local
def acr_http__status_interim_p[A](status: A) -> bool:
    s = (sym("status") if al_num_eq(0, 1) else status)
    return (numberp(s) and (al_bool((not f64p(s))) and (al_bool((s >= 100)) and al_bool((s < 200)))))

# Returns t if any header entry in hdrs specifies Connection containing exact token "close".
# local
def acr_http__headers_close_loop[K, U](hdrs: dict[K, U], keys: list[K]) -> bool:
    if (keys is None):
        return None
    else:
        k0 = head(keys)
        name = acr_http__trim_ows(str(k0))
        if (al_num_eq(al_len(name), 10) and
            al_truthy(acr_http__eq_ci_slice_p(name, 0, 10, "connection")) and
            al_truthy(acr_http__header_has_token_ci_p(acr_http__sanitize_hdr_str(str(hdrs.get(k0))), "close"))):
            return True
        else:
            return acr_http__headers_close_loop(hdrs, tail(keys))

# Returns t if headers map hdrs explicitly sets a Connection header with exact token "close".
# local
def acr_http__headers_closes_conn_p[K, U](hdrs: dict[K, U]) -> bool:
    return acr_http__headers_close_loop(hdrs, map_keys(hdrs))

# Returns t if response map resp explicitly sets a Connection header with exact token "close".
# local
def acr_http__resp_closes_conn_p[V](resp0: dict[str, V]) -> bool:
    resp = (sym("resp") if al_num_eq(0, 1) else resp0)
    hdrs = resp.get(sym(":headers"))
    return (
        (
            (
                acr_http__headers_closes_conn_p(hdrs)
                if (not (al_num_eq(al_len(hdrs), 1) and ("content-type" in hdrs)))
                else None
            )
            if (al_len(hdrs) > 0)
            else None
        )
        if mapp(hdrs)
        else None
    )

# Returns a complete wire line for either built-in media type without converting or sanitizing it.
# local
def acr_http__canonical_content_type_line[U](ct: U) -> str | None:
    if al_equal(ct, "application/json; charset=utf-8"):
        return "content-type: application/json; charset=utf-8\r\n"
    elif al_equal(ct, "text/plain; charset=utf-8"):
        return "content-type: text/plain; charset=utf-8\r\n"
    else:
        return None

# Small responses can reuse decimal length strings instead of allocating a conversion per write.
# local
def acr_http__body_length_text(size: int) -> str:
    if (size < 100):
        return al_at(["0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11", "12", "13", "14", "15", "16", "17", "18", "19", "20", "21", "22", "23", "24", "25", "26", "27", "28", "29", "30", "31", "32", "33", "34", "35", "36", "37", "38", "39", "40", "41", "42", "43", "44", "45", "46", "47", "48", "49", "50", "51", "52", "53", "54", "55", "56", "57", "58", "59", "60", "61", "62", "63", "64", "65", "66", "67", "68", "69", "70", "71", "72", "73", "74", "75", "76", "77", "78", "79", "80", "81", "82", "83", "84", "85", "86", "87", "88", "89", "90", "91", "92", "93", "94", "95", "96", "97", "98", "99"], size)
    else:
        return str(size)

# Emits default framing and a canonical Content-Type (or no type) directly into one buffer.
# local
def acr_http__format_simple_response(status_line: str, type_line: str, conn_line: str, body: str, body_size: int, no_body: bool) -> str:
    if al_truthy(no_body):
        return (status_line + type_line + conn_line)
    else:
        return (status_line + type_line + "content-length: " + acr_http__body_length_text(body_size) + "\r\n" + conn_line + body)

# Serializes a complete non-chunked HTTP/1.1 response map into a single wire string. For HEAD
# requests (head-p) the body is omitted while Content-Length still reports its size; 1xx/204/304 never
# carry a body or an implied Content-Length, so a keep-alive peer cannot read body bytes as the next
# response; a handler's Transfer-Encoding (and Content-Length, except on HEAD and 304) is dropped.
# local
def acr_http__format_http_response_wire[V](resp0: dict[str, V], keep_alive: bool, head_p: bool) -> str:
    resp = (sym("resp") if al_num_eq(0, 1) else resp0)
    status0 = resp.get(sym(":status"))
    status = (200 if ((status0 is None) and (not (sym(":status") in resp))) else status0)
    hdrs = resp.get(sym(":headers"))
    raw_body = resp.get(sym(":body"))
    body0 = (raw_body if stringp(raw_body) else "")
    no_body = acr_http__status_no_body_p(status)
    body = ("" if (al_truthy(head_p) or al_truthy(no_body)) else body0)
    status_line = acr_http__format_status_line(status)
    hlen = (al_len(hdrs) if mapp(hdrs) else 0)
    conn_hdr = ("connection: keep-alive\r\n\r\n" if al_truthy(keep_alive) else "connection: close\r\n\r\n")
    if al_num_eq(hlen, 0):
        return acr_http__format_simple_response(status_line, "", conn_hdr, body, al_len(body0), no_body)
    elif (al_num_eq(hlen, 1) and ("content-type" in hdrs)):
        ct = hdrs.get("content-type")
        line = acr_http__canonical_content_type_line(ct)
        return acr_http__format_simple_response(status_line, (("content-type: " + acr_http__sanitize_hdr_str(str(ct)) + "\r\n") if (line is None) else line), conn_hdr, body, al_len(body0), no_body)
    else:
        keep_cl = al_or(
            (al_bool((not al_truthy(no_body))) if al_truthy(head_p) else None),
            lambda: (numberp(status) and (al_bool((not f64p(status))) and al_bool(al_num_eq(status, 304))))
        )
        ft = acr_http__format_headers_tracked(hdrs, map_keys(hdrs), [status_line], None, None, None, None, al_bool((not al_truthy(keep_cl))), True)
        h1 = al_at(ft, 0)
        has_cl = al_at(ft, 1)
        has_conn = al_at(ft, 2)
        has_te = al_at(ft, 3)
        h2 = (
            h1
            if (al_truthy(no_body) or al_truthy(has_cl) or al_truthy(has_te))
            else cons(("content-length: " + str(al_len(body0)) + "\r\n"), h1)
        )
        h3 = (
            h2
            if al_truthy(has_conn)
            else cons(("connection: keep-alive\r\n" if al_truthy(keep_alive) else "connection: close\r\n"), h2)
        )
        parts = (cons(body, cons("\r\n", h3)) if (al_len(body) > 0) else cons("\r\n", h3))
        return bytes_concat(reverse(parts))

# Writes an already framed response, checking that no partial write is reported as success.
# local
# !caps: !io
def acr_http__write_http_wire(fd: int, wire: str, timeout_ms: int) -> bool:
    nw = net.acr_tcp_write_opt(fd, wire, timeout_ms)
    return (al_bool((not (nw is None))) and al_bool(al_num_eq(nw, al_len(wire))))

# Serializes and writes a complete non-chunked HTTP/1.1 response to fd in a single write.
# local
# !caps: !io
def acr_http__write_http_response[V](fd: int, resp0: dict[str, V], keep_alive: bool, timeout_ms: int, head_p: bool) -> bool:
    return acr_http__write_http_wire(fd, acr_http__format_http_response_wire(resp0, keep_alive, head_p), timeout_ms)

# Serializes and writes a complete non-chunked HTTP/1.1 response over TLS 1.3, returning updated TLSConnection or nil.
# local
# !caps: !io
def acr_http__tls_write_http_response[V](conn: tls.Tlsconnection, resp0: dict[str, V], keep_alive: bool, head_p: bool) -> tls.Tlsconnection | None:
    wire = acr_http__format_http_response_wire(resp0, keep_alive, head_p)
    return tls.acr_tls_write(conn, wire)

# Close a TLSConnection's underlying TCP fd directly without emitting a TLS record.
# local
# !caps: !io
def acr_http__tls_close_raw_fd(conn: tls.Tlsconnection | None) -> bool:
    if (not (conn is None)):
        return net.acr_tcp_close(acr_http__tls_conn_fd(conn))
    else:
        return True

# Per-stream TLS writer actor advancing TLSConnection sequence numbers across chunked/SSE writes.
# Monitors owner and honors TlsStreamCancel so timeouts or orphaned streams never leak an open TLS socket.
# When reaper-owned is nil, closes the raw fd on any owner exit (normal or crash); when reaper-owned is t,
# closes on normal exit while the HTTPS reaper owns crash cleanup so the fd is closed exactly once.
# local
# !caps: (!io !actors)
def acr_http__tls_stream_writer_loop(conn: tls.Tlsconnection | None, owner: Pid[AcrHttp__TlsStreamAns], reaper_owned: bool) -> str:
    wself = self()
    __xar_msg = recv()  # recv-match
    match __xar_msg:
        case [_xa_m0, p, reason] if (_xa_m0 == sym("down") and al_equal(p, owner)):
            if ((not al_truthy(reaper_owned)) or al_eq(reason, sym("normal"))):
                acr_http__tls_close_raw_fd(conn)
            return sym("owner-down")
        case AcrHttp__TlsStreamCancel():
            acr_http__tls_close_raw_fd(conn)
            return sym("cancelled")
        case AcrHttp__TlsStreamWrite(reply_to, wire):
            if (conn is None):
                send(reply_to, AcrHttp__TlsStreamWriteRes(wself, None))
                return acr_http__tls_stream_writer_loop(None, owner, reaper_owned)
            else:
                c2 = tls.acr_tls_write(conn, wire)
                send(reply_to, AcrHttp__TlsStreamWriteRes(wself, al_bool((not (c2 is None)))))
                return acr_http__tls_stream_writer_loop(c2, owner, reaper_owned)
        case AcrHttp__TlsStreamFinish(reply_to, wire):
            c2 = (None if (conn is None) else (conn if al_num_eq(al_len(wire), 0) else tls.acr_tls_write(conn, wire)))
            if (c2 is None):
                send(reply_to, AcrHttp__TlsStreamFinishRes(wself, None, None))
                return sym("done")
            else:
                send(reply_to, AcrHttp__TlsStreamFinishRes(wself, True, c2))
                __xar_msg_2 = recv()  # recv-match
                match __xar_msg_2:
                    case AcrHttp__TlsStreamFinishAck():
                        return sym("done")
                    case AcrHttp__TlsStreamCancel():
                        acr_http__tls_close_raw_fd(c2)
                        return sym("cancelled")
                    case [_xa_m0, p, reason] if (_xa_m0 == sym("down") and al_equal(p, owner)):
                        if ((not al_truthy(reaper_owned)) or al_eq(reason, sym("normal"))):
                            acr_http__tls_close_raw_fd(c2)
                        return sym("owner-down")
        case _:
            return acr_http__tls_stream_writer_loop(conn, owner, reaper_owned)

# A stream wait consumed writer wpid's one down notice: leave a TlsStreamGone marker in its place so every later
# wait on this stream fails at once instead of timing out, and fail this one (nil).
# local
# !caps: !actors
def acr_http__tls_writer_gone(me: Pid[AcrHttp__TlsStreamAns], wpid: Pid[AcrHttp__TlsStreamCmd]) -> bool:
    send(me, AcrHttp__TlsStreamGone(wpid))
    return None

# Consume writer wpid's down notice (or the TlsStreamGone marker standing in for it) once the writer is exiting,
# so a finished or cancelled stream leaves nothing behind in the connection actor's mailbox.
# local
# !caps: !actors
def acr_http__tls_writer_reap(wpid: Pid[AcrHttp__TlsStreamCmd]) -> bool:
    __xar_msg = recv_timeout(2000)  # recv-match
    if __xar_msg is None:
        return None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case [_xa_m0, p, _] if (_xa_m0 == sym("down") and al_equal(p, wpid)):
                return True
            case AcrHttp__TlsStreamGone(w) if al_equal(w, wpid):
                return True

# Consume a one-shot non-starter stream proxy's single down notice once it has replied.
# local
# !caps: !actors
def acr_http__tls_proxy_reap(proxy: Pid[AcrHttp__TlsStreamAns]) -> bool:
    __xar_msg = recv_timeout(2000)  # recv-match
    if __xar_msg is None:
        return None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case [_xa_m0, p, _] if (_xa_m0 == sym("down") and al_equal(p, proxy)):
                return True

# Wait for a linked stream writer's exit signal once it has been finished or cancelled.
# local
# !caps: !actors
def acr_http__tls_proxy_await_exit(wpid: Pid[AcrHttp__TlsStreamCmd]) -> bool:
    __xar_msg = recv_timeout(2000)  # recv-match
    if __xar_msg is None:
        return None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case [_xa_m0, p, _] if (_xa_m0 == sym("exit") and al_equal(p, wpid)):
                return True

# One-shot proxy for a non-starter actor's HTTPS stream chunk write: links wpid while trapping exits
# so writer death wakes immediately, then unlinks before exiting so neither wpid's link/monitor list
# nor the caller's mailbox accumulates state across chunks.
# local
# !caps: !actors
def acr_http__tls_stream_proxy_write(wpid: Pid[AcrHttp__TlsStreamCmd], caller: Pid[AcrHttp__TlsStreamAns], wait_ms: int) -> str:
    sup.trap_exit(True)
    sup.link(wpid)
    pself: Pid[AcrHttp__TlsStreamAns] = self()
    ok = (
        lambda __xar_msg:
            (
                (send(wpid, AcrHttp__TlsStreamCancel()), None)[-1]
                if (__xar_msg is None)
                else (
                    lambda __xar_m:
                        (
                            (lambda from_, wok: (True if al_truthy(wok) else (send(wpid, AcrHttp__TlsStreamCancel()), None)[-1]))(__xar_m.from_, __xar_m.ok)
                            if (isinstance(__xar_m, AcrHttp__TlsStreamWriteRes) and (lambda from_, wok: al_equal(from_, wpid))(__xar_m.from_, __xar_m.ok))
                            else (
                                (lambda p: None)(head(tail(__xar_m)))
                                if ((is_pair(__xar_m) and al_equal(head(__xar_m), sym("exit")) and (is_pair(tail(__xar_m)) and True and (is_pair(tail(tail(__xar_m))) and True and (tail(tail(tail(__xar_m))) is None)))) and (lambda p: al_equal(p, wpid))(head(tail(__xar_m))))
                                else None
                            )
                        )
                )(__xar_msg[1])
            )
    )(recv_timeout(wait_ms))
    sup.unlink(wpid)
    send(caller, AcrHttp__TlsStreamProxyWrite(pself, ok))
    return sym("done")

# One-shot proxy for a non-starter actor's HTTPS stream finish (or cancel when cancel-only is set),
# waiting for wpid to exit before unlinking and replying so FD cleanup and keep-alive handoff stay prompt.
# local
# !caps: !actors
def acr_http__tls_stream_proxy_finish(wpid: Pid[AcrHttp__TlsStreamCmd], caller: Pid[AcrHttp__TlsStreamAns], wait_ms: int, cancel_only: bool) -> str:
    sup.trap_exit(True)
    sup.link(wpid)
    pself: Pid[AcrHttp__TlsStreamAns] = self()
    if al_truthy(cancel_only):
        send(wpid, AcrHttp__TlsStreamCancel())
        acr_http__tls_proxy_await_exit(wpid)
        sup.unlink(wpid)
        send(caller, AcrHttp__TlsStreamProxyFinish(pself, None, None))
        return sym("done")
    else:
        __xar_msg = recv_timeout(wait_ms)  # recv-match
        if __xar_msg is None:
            send(wpid, AcrHttp__TlsStreamCancel())
            acr_http__tls_proxy_await_exit(wpid)
            sup.unlink(wpid)
            send(caller, AcrHttp__TlsStreamProxyFinish(pself, None, None))
            return sym("done")
        else:
            __xar_m = __xar_msg[1]
            match __xar_m:
                case AcrHttp__TlsStreamFinishRes(from_, ok, final_conn) if al_equal(from_, wpid):
                    if (not (final_conn is None)):
                        send(wpid, AcrHttp__TlsStreamFinishAck())
                    acr_http__tls_proxy_await_exit(wpid)
                    sup.unlink(wpid)
                    send(caller, AcrHttp__TlsStreamProxyFinish(pself, ok, final_conn))
                    return sym("done")
                case [_xa_m0, p, _] if (_xa_m0 == sym("exit") and al_equal(p, wpid)):
                    sup.unlink(wpid)
                    send(caller, AcrHttp__TlsStreamProxyFinish(pself, None, None))
                    return sym("done")

# Start a chunked/SSE response, or a header-only response when the method or status forbids a body.
# Handler framing fields are replaced; an informational status never keeps the connection alive.
# For HTTPS requests, only the connection actor may call acr-http-stream-start, passing the unmodified
# map of the current request (missing or mismatched :tls-owner is refused fail-closed without writing);
# the returned stream handle may then be written and ended from another actor.
# RFC 9112 Section 6.1: an HTTP/1.0 request never gets Transfer-Encoding, so its body streams raw and the
# connection closes to delimit it (:raw), while HTTP/1.1 (and any bare fd) keeps chunked framing.
# !caps: (!io !actors)
def acr_http__acr_http_stream_start[A, K, U, V](req_or_fd: A, status: int, headers: dict[K, U] | None) -> dict[str, V]:
    rq = (sym("req") if al_num_eq(0, 1) else req_or_fd)
    is_req = mapp(rq)
    fd = (rq.get(sym(":fd")) if al_truthy(is_req) else rq)
    no_body = al_or(
        acr_http__status_no_body_p(status),
        lambda: (al_equal(rq.get(sym(":method")), "HEAD") if al_truthy(is_req) else None)
    )
    raw = (
        (al_bool((not al_truthy(no_body))) and al_equal(rq.get(sym(":version")), "HTTP/1.0"))
        if al_truthy(is_req)
        else None
    )
    ka = (
        rq.get(sym(":keep-alive"))
        if (al_truthy(is_req) and
            (sym(":keep-alive") in rq) and
            (not al_truthy(acr_http__status_interim_p(status))))
        else None
    )
    tmo = (
        rq.get(sym(":write-timeout-ms"))
        if (al_truthy(is_req) and (sym(":write-timeout-ms") in rq))
        else 15000
    )
    hdrs = (headers if mapp(headers) else {})
    ka_eff = (
        (
            al_bool((not al_truthy(raw))) and
            al_bool((not al_truthy(acr_http__headers_closes_conn_p(hdrs))))
        )
        if al_truthy(ka)
        else None
    )
    status_line = acr_http__format_status_line(status)
    hdrs_out = (acr_http__strip_framing_loop(hdrs, map_keys(hdrs)) if al_truthy(raw) else hdrs)
    ft = acr_http__format_headers_tracked(hdrs_out, map_keys(hdrs_out), [status_line], None, None, None, None, True, True)
    h1 = al_at(ft, 0)
    has_conn = al_at(ft, 2)
    h2 = (h1 if (al_truthy(no_body) or al_truthy(raw)) else cons("transfer-encoding: chunked\r\n", h1))
    h3 = (
        h2
        if al_truthy(has_conn)
        else cons(("connection: keep-alive\r\n" if al_truthy(ka_eff) else "connection: close\r\n"), h2)
    )
    wire = bytes_concat(reverse(cons("\r\n", h3)))
    if (al_truthy(is_req) and (sym(":tls-conn") in rq)):
        me: Pid[AcrHttp__TlsStreamAns] = self()
        if ((not (sym(":tls-owner") in rq)) or (not al_equal(me, rq.get(sym(":tls-owner"))))):
            return acr_http__hrec({
                sym(":fd"): fd,
                sym(":keep-alive"): None,
                sym(":timeout-ms"): tmo,
                sym(":ok"): None,
                sym(":no-body"): no_body
            })
        else:
            prior = (
                lambda __xar_msg:
                    (
                        None
                        if (__xar_msg is None)
                        else (
                            lambda __xar_m:
                                ((lambda w: w)(__xar_m.writer) if isinstance(__xar_m, AcrHttp__TlsStreamTaken) else None)
                        )(__xar_msg[1])
                    )
            )(recv_timeout(0))
            if (not (prior is None)):
                send(me, AcrHttp__TlsStreamTaken(prior))
                return acr_http__hrec({
                    sym(":fd"): fd,
                    sym(":keep-alive"): None,
                    sym(":timeout-ms"): tmo,
                    sym(":ok"): None,
                    sym(":no-body"): no_body
                })
            else:
                tls_conn = rq.get(sym(":tls-conn"))
                reaper_opt = (
                    rq.get(sym(":tls-reaper"))
                    if ((sym(":tls-reaper") in rq) and al_truthy(pidp(rq.get(sym(":tls-reaper")))))
                    else None
                )
                reaper_owned = al_bool((not (reaper_opt is None)))
                wait_ms = (tmo if (tmo > 0) else 15000)
                wpid = spawn(
                    (lambda : (monitor(me), acr_http__tls_stream_writer_loop(tls_conn, me, reaper_owned))[-1]),
                    None
                )
                _reg = (send(reaper_opt, [sym("track-writer"), wpid]) if al_truthy(reaper_owned) else None)
                _m = monitor(wpid)
                _taken = send(me, AcrHttp__TlsStreamTaken(wpid))
                _s = send(wpid, AcrHttp__TlsStreamWrite(me, wire))
                ok = (
                    lambda __xar_msg:
                        (
                            (send(wpid, AcrHttp__TlsStreamCancel()), None)[-1]
                            if (__xar_msg is None)
                            else (
                                lambda __xar_m:
                                    (
                                        (lambda from_, wok: (True if al_truthy(wok) else (send(wpid, AcrHttp__TlsStreamCancel()), None)[-1]))(__xar_m.from_, __xar_m.ok)
                                        if (isinstance(__xar_m, AcrHttp__TlsStreamWriteRes) and (lambda from_, wok: al_equal(from_, wpid))(__xar_m.from_, __xar_m.ok))
                                        else (
                                            (lambda p: acr_http__tls_writer_gone(me, wpid))(head(tail(__xar_m)))
                                            if ((is_pair(__xar_m) and al_equal(head(__xar_m), sym("down")) and (is_pair(tail(__xar_m)) and True and (is_pair(tail(tail(__xar_m))) and True and (tail(tail(tail(__xar_m))) is None)))) and (lambda p: al_equal(p, wpid))(head(tail(__xar_m))))
                                            else None
                                        )
                                    )
                            )(__xar_msg[1])
                        )
                )(recv_timeout(wait_ms))
                return acr_http__hrec({
                    sym(":fd"): fd,
                    sym(":keep-alive"): ka_eff,
                    sym(":timeout-ms"): tmo,
                    sym(":ok"): ok,
                    sym(":no-body"): no_body,
                    sym(":raw"): raw,
                    sym(":tls-writer"): wpid,
                    sym(":tls-starter"): me
                })
    else:
        nw = net.acr_tcp_write_opt(fd, wire, tmo)
        ok = (al_bool((not (nw is None))) and al_bool(al_num_eq(nw, al_len(wire))))
        return acr_http__hrec({
            sym(":fd"): fd,
            sym(":keep-alive"): ka_eff,
            sym(":timeout-ms"): tmo,
            sym(":ok"): ok,
            sym(":no-body"): no_body,
            sym(":raw"): raw
        })

# Writes one HTTP/1.1 chunked transfer-encoding frame (raw bytes for an HTTP/1.0 :raw stream) to stream
# handle st (HTTP or HTTPS), returning t on success.
# !caps: (!io !actors)
def acr_http__acr_http_stream_chunk[V](st0: dict[str, V], data: str) -> bool:
    st = (sym("stream") if al_num_eq(0, 1) else st0)
    if (not al_truthy(st.get(sym(":ok")))):
        return None
    else:
        n = al_len(data)
        if (al_truthy(st.get(sym(":no-body"))) or al_num_eq(n, 0)):
            return True
        else:
            tmo = st.get(sym(":timeout-ms"))
            frame = (data if al_truthy(st.get(sym(":raw"))) else (acr_http__int_to_hex(n) + "\r\n" + data + "\r\n"))
            if (sym(":tls-writer") in st):
                me: Pid[AcrHttp__TlsStreamAns] = self()
                wpid = st.get(sym(":tls-writer"))
                own = (al_bool((sym(":tls-starter") in st)) and al_equal(me, st.get(sym(":tls-starter"))))
                wait_ms = (tmo if (tmo > 0) else 15000)
                if al_truthy(own):
                    send(wpid, AcrHttp__TlsStreamWrite(me, frame))
                    __xar_msg = recv_timeout(wait_ms)  # recv-match
                    if __xar_msg is None:
                        send(wpid, AcrHttp__TlsStreamCancel())
                        return None
                    else:
                        __xar_m = __xar_msg[1]
                        match __xar_m:
                            case AcrHttp__TlsStreamWriteRes(from_, wok) if al_equal(from_, wpid):
                                if al_truthy(wok):
                                    return True
                                else:
                                    send(wpid, AcrHttp__TlsStreamCancel())
                                    return None
                            case [_xa_m0, p, _] if (_xa_m0 == sym("down") and al_equal(p, wpid)):
                                return acr_http__tls_writer_gone(me, wpid)
                            case AcrHttp__TlsStreamGone(w) if al_equal(w, wpid):
                                return acr_http__tls_writer_gone(me, wpid)
                else:
                    proxy: Pid[AcrHttp__TlsStreamAns] = spawn((lambda : acr_http__tls_stream_proxy_write(wpid, me, wait_ms)), None)
                    _m = monitor(proxy)
                    send(wpid, AcrHttp__TlsStreamWrite(proxy, frame))
                    __xar_msg = recv()  # recv-match
                    match __xar_msg:
                        case AcrHttp__TlsStreamProxyWrite(from_, wok) if al_equal(from_, proxy):
                            acr_http__tls_proxy_reap(proxy)
                            return wok
                        case [_xa_m0, p, _] if (_xa_m0 == sym("down") and al_equal(p, proxy)):
                            return None
            else:
                fd = st.get(sym(":fd"))
                nw = net.acr_tcp_write_opt(fd, frame, tmo)
                return (al_bool((not (nw is None))) and al_bool(al_num_eq(nw, al_len(frame))))

# Finish a chunked stream (no terminator on header-only or HTTP/1.0 :raw responses, whose close ends the
# body) and hand back any TLS state. Returns a streamed completion marker map so handlers can return it directly.
# !caps: (!io !actors)
def acr_http__acr_http_stream_end[U, V](st0: dict[str, U]) -> dict[str, V]:
    st = (sym("stream") if al_num_eq(0, 1) else st0)
    if (sym(":tls-writer") in st):
        me: Pid[AcrHttp__TlsStreamAns] = self()
        wpid = st.get(sym(":tls-writer"))
        own = (al_bool((sym(":tls-starter") in st)) and al_equal(me, st.get(sym(":tls-starter"))))
        tmo = st.get(sym(":timeout-ms"))
        if (al_truthy(own) and (not al_truthy(st.get(sym(":ok"))))):
            send(wpid, AcrHttp__TlsStreamCancel())
            acr_http__tls_writer_reap(wpid)
            return acr_http__hrec({sym(":streamed"): True, sym(":keep-alive"): None, sym(":ok"): None, sym(":tls-conn"): None})
        elif al_truthy(own):
            wait_ms = (tmo if (tmo > 0) else 15000)
            send(
                wpid,
                AcrHttp__TlsStreamFinish(
                    me,
                    ("" if (al_truthy(st.get(sym(":no-body"))) or al_truthy(st.get(sym(":raw")))) else "0\r\n\r\n")
                )
            )
            __xar_msg = recv_timeout(wait_ms)  # recv-match
            if __xar_msg is None:
                send(wpid, AcrHttp__TlsStreamCancel())
                acr_http__tls_writer_reap(wpid)
                return acr_http__hrec({sym(":streamed"): True, sym(":keep-alive"): None, sym(":ok"): None, sym(":tls-conn"): None})
            else:
                __xar_m = __xar_msg[1]
                match __xar_m:
                    case AcrHttp__TlsStreamFinishRes(from_, ok, final_conn) if al_equal(from_, wpid):
                        if (not (final_conn is None)):
                            send(wpid, AcrHttp__TlsStreamFinishAck())
                        acr_http__tls_writer_reap(wpid)
                        return acr_http__hrec({
                            sym(":streamed"): True,
                            sym(":keep-alive"): (st.get(sym(":keep-alive")) if al_truthy(ok) else None),
                            sym(":ok"): ok,
                            sym(":tls-conn"): final_conn,
                            sym(":tls-reaped"): True
                        })
                    case [_xa_m0, p, _] if (_xa_m0 == sym("down") and al_equal(p, wpid)):
                        return acr_http__hrec({sym(":streamed"): True, sym(":keep-alive"): None, sym(":ok"): None, sym(":tls-conn"): None})
                    case AcrHttp__TlsStreamGone(w) if al_equal(w, wpid):
                        return acr_http__hrec({sym(":streamed"): True, sym(":keep-alive"): None, sym(":ok"): None, sym(":tls-conn"): None})
        elif (not al_truthy(st.get(sym(":ok")))):
            proxy: Pid[AcrHttp__TlsStreamAns] = spawn((lambda : acr_http__tls_stream_proxy_finish(wpid, me, 0, True)), None)
            _m = monitor(proxy)
            __xar_msg = recv()  # recv-match
            match __xar_msg:
                case AcrHttp__TlsStreamProxyFinish(from_, _ok_2, _fc) if al_equal(from_, proxy):
                    acr_http__tls_proxy_reap(proxy)
                    return acr_http__hrec({sym(":streamed"): True, sym(":keep-alive"): None, sym(":ok"): None, sym(":tls-conn"): None})
                case [_xa_m0, p, _] if (_xa_m0 == sym("down") and al_equal(p, proxy)):
                    return acr_http__hrec({sym(":streamed"): True, sym(":keep-alive"): None, sym(":ok"): None, sym(":tls-conn"): None})
        else:
            wait_ms = (tmo if (tmo > 0) else 15000)
            proxy: Pid[AcrHttp__TlsStreamAns] = spawn((lambda : acr_http__tls_stream_proxy_finish(wpid, me, wait_ms, None)), None)
            _m = monitor(proxy)
            send(
                wpid,
                AcrHttp__TlsStreamFinish(
                    proxy,
                    ("" if (al_truthy(st.get(sym(":no-body"))) or al_truthy(st.get(sym(":raw")))) else "0\r\n\r\n")
                )
            )
            __xar_msg = recv()  # recv-match
            match __xar_msg:
                case AcrHttp__TlsStreamProxyFinish(from_, ok, final_conn) if al_equal(from_, proxy):
                    acr_http__tls_proxy_reap(proxy)
                    return acr_http__hrec({
                        sym(":streamed"): True,
                        sym(":keep-alive"): (st.get(sym(":keep-alive")) if al_truthy(ok) else None),
                        sym(":ok"): ok,
                        sym(":tls-conn"): final_conn,
                        sym(":tls-reaped"): None
                    })
                case [_xa_m0, p, _] if (_xa_m0 == sym("down") and al_equal(p, proxy)):
                    return acr_http__hrec({sym(":streamed"): True, sym(":keep-alive"): None, sym(":ok"): None, sym(":tls-conn"): None})
    elif (not al_truthy(st.get(sym(":ok")))):
        return acr_http__hrec({sym(":streamed"): True, sym(":keep-alive"): None, sym(":ok"): None})
    elif (al_truthy(st.get(sym(":no-body"))) or al_truthy(st.get(sym(":raw")))):
        return acr_http__hrec({sym(":streamed"): True, sym(":keep-alive"): st.get(sym(":keep-alive")), sym(":ok"): True})
    else:
        fd = st.get(sym(":fd"))
        tmo = st.get(sym(":timeout-ms"))
        nw = net.acr_tcp_write_opt(fd, "0\r\n\r\n", tmo)
        ok = (al_bool((not (nw is None))) and al_bool(al_num_eq(nw, 5)))
        return acr_http__hrec({
            sym(":streamed"): True,
            sym(":keep-alive"): (st.get(sym(":keep-alive")) if al_truthy(ok) else None),
            sym(":ok"): ok
        })

# Drops Content-Length, Transfer-Encoding and every Connection header variant from handler headers
# hdrs, so a send-file response emits one canonical Connection value across plain TCP and HTTPS.
# local
def acr_http__strip_framing_loop[K, U](hdrs: dict[K, U], keys: list[K]) -> dict[K, U]:
    if (keys is None):
        return hdrs
    else:
        k0 = head(keys)
        name = acr_http__trim_ows(str(k0))
        n = al_len(name)
        drop = al_or(
            (acr_http__eq_ci_slice_p(name, 0, 14, "content-length") if al_num_eq(n, 14) else None),
            lambda: al_or(
                (acr_http__eq_ci_slice_p(name, 0, 17, "transfer-encoding") if al_num_eq(n, 17) else None),
                lambda: (acr_http__eq_ci_slice_p(name, 0, 10, "connection") if al_num_eq(n, 10) else None)
            )
        )
        return acr_http__strip_framing_loop((map_del(hdrs, k0) if al_truthy(drop) else hdrs), tail(keys))

# Copy headers into a canonical (map str str) so HTTPS fallback can attach canonical framing headers.
# local
def acr_http__copy_str_headers[K, U](hdrs: dict[K, U], keys: list[K], acc: dict[str, str]) -> dict[str, str]:
    if (keys is None):
        return acc
    else:
        k0 = head(keys)
        return acr_http__copy_str_headers(hdrs, tail(keys), map_put(acc, str(k0), str(hdrs.get(k0))))

# Serves regular file path as a complete response from inside a handler. Handler Content-Length,
# Transfer-Encoding and Connection entries are normalized (one canonical Connection: close is emitted
# if closing), on both transports. Over plain TCP (including HEAD/304) the runtime reopens path
# non-blocking and validates regular-file mode & size before writing headers + zero-copy body; over
# HTTPS the fallback catches open/read failures cleanly as 404. A missing, unreadable, or non-regular
# path (directory, FIFO, socket, device) yields a 404 map; a size beyond the fixnum range yields 500.
# !caps: (!io !actors !fs-ro !try)
def acr_http__acr_http_send_file[K, U, V](req: dict[str, V], status: int, headers: dict[K, U] | None, path: str) -> dict[str, V]:
    rq = (sym("req") if al_num_eq(0, 1) else req)
    st = sys_stat(path)
    hdrs0 = (headers if mapp(headers) else {})
    closes = acr_http__headers_closes_conn_p(hdrs0)
    hdrs = acr_http__strip_framing_loop(hdrs0, map_keys(hdrs0))
    if ((st is None) or (not al_num_eq((nth(2, st) & 61440), 32768))):
        return acr_http__acr_http_text(404, "Not Found")
    elif (head(st) > 1152921504606846975):
        return acr_http__acr_http_text(500, "Internal Server Error")
    elif ((sym(":tls-conn") in rq) or (not (sym(":fd") in rq))):
        rd = xa_try((lambda : read_file(path)))
        hdrs_tls = acr_http__copy_str_headers(hdrs, map_keys(hdrs), ({"connection": "close"} if al_truthy(closes) else {}))
        if (vecp(rd) and al_eq(al_at(rd, 0), sym("ok")) and stringp(al_at(rd, 1))):
            return acr_http__acr_http_response(status, hdrs_tls, al_at(rd, 1))
        else:
            return acr_http__acr_http_text(404, "Not Found")
    else:
        size = head(st)
        fd = rq.get(sym(":fd"))
        bodyless = al_or(acr_http__status_no_body_p(status), lambda: al_equal(rq.get(sym(":method")), "HEAD"))
        ka = (
            rq.get(sym(":keep-alive"))
            if ((sym(":keep-alive") in rq) and (not al_truthy(acr_http__status_interim_p(status))))
            else None
        )
        tmo = (rq.get(sym(":write-timeout-ms")) if (sym(":write-timeout-ms") in rq) else 15000)
        ka_eff = (al_bool((not al_truthy(closes))) if al_truthy(ka) else None)
        ft = acr_http__format_headers_tracked(hdrs, map_keys(hdrs), [acr_http__format_status_line(status)], None, None, None, None, True, True)
        h1 = al_at(ft, 0)
        h2 = (
            h1
            if al_truthy(acr_http__status_no_body_p(status))
            else cons(("content-length: " + str(size) + "\r\n"), h1)
        )
        h3 = cons(("connection: keep-alive\r\n" if al_truthy(ka_eff) else "connection: close\r\n"), h2)
        wire = bytes_concat(reverse(cons("\r\n", h3)))
        body_cnt = (0 if al_truthy(bodyless) else size)
        if ((body_cnt + al_len(wire)) > 1152921504606846975):
            return acr_http__acr_http_text(500, "Internal Server Error")
        else:
            nw = net.acr_net_sendfile_status(fd, wire, path, 0, body_cnt, tmo)
            if ((not (nw is None)) and (nw < 0)):
                return acr_http__acr_http_text(404, "Not Found")
            else:
                ok = (al_bool((not (nw is None))) and al_bool(al_num_eq(nw, al_wrap((al_len(wire) + body_cnt)))))
                return acr_http__hrec({
                    sym(":streamed"): True,
                    sym(":keep-alive"): (ka_eff if al_truthy(ok) else None),
                    sym(":ok"): ok
                })

# Checks whether route method matches request method ("*" matches any method).
# local
def acr_http__route_method_ok_p(route_method: str, req_method: str) -> bool:
    return (al_equal(route_method, "*") or al_equal(route_method, req_method))

# One dispatch entry: its method ("*" matches any), match path, prefix flag and request handler.
# The !e parameter publishes the handler's capabilities, so dispatch needs no dynamic call.
@dataclass(frozen=True)
class AcrHttp__Route(Generic[V, W]):
    method: str
    path: str
    prefix: bool
    handler: Callable[[dict[str, V]], dict[str, W]]

# Builds an exact-path route for acr-http-router-typed ("*" as the method matches every method).
# !caps: !e
def acr_http__acr_http_route[V, W](method: str, path: str, handler: Callable[[dict[str, V]], dict[str, W]]) -> AcrHttp__Route[V, W]:
    return acr_http__make_route(method, path, None, handler)

# Builds a prefix route matching every request path that starts with path.
# !caps: !e
def acr_http__acr_http_route_prefix[V, W](method: str, path: str, handler: Callable[[dict[str, V]], dict[str, W]]) -> AcrHttp__Route[V, W]:
    return acr_http__make_route(method, path, True, handler)

# The rank lets earlier prefix and wildcard routes retain precedence over an exact hit.
type AcrHttp__ExactRoutes = dict[str, dict[str, int]]

# Index exact routes once, retaining the first declaration for each method/path pair.
# Two map levels avoid allocating a composite string at dispatch or conflating keys with spaces.
# local
# !caps: !e
def acr_http__index_routes[V, W](routes: list[AcrHttp__Route[V, W]], rank: int, exact: AcrHttp__ExactRoutes, dynamic: list[int]) -> tuple[AcrHttp__ExactRoutes, list[int]]:
    if (routes is None):
        return cons(exact, reverse(dynamic))
    else:
        r = head(routes)
        method = acr_http__route_method(r)
        path = acr_http__route_path(r)
        if (al_truthy(acr_http__route_prefix(r)) or al_equal(method, "*")):
            return acr_http__index_routes(tail(routes), al_wrap((rank + 1)), exact, cons(rank, dynamic))
        else:
            old = exact.get(method)
            paths = ({} if (old is None) else old)
            return acr_http__index_routes(tail(routes), al_wrap((rank + 1)), (exact if (path in paths) else map_put(exact, method, map_put(paths, path, rank))), dynamic)

# Only prefix or wildcard routes declared before an exact match can override it.
# local
# !caps: (!io !actors !e)
def acr_http__route_dispatch_loop[V, W](routes: list[AcrHttp__Route[V, W]], dynamic: list[int], req: dict[str, V], method: str, path: str, exact: int | None) -> dict[str, W]:
    if ((dynamic is None) or ((not (exact is None)) and (head(dynamic) >= exact))):
        if (exact is None):
            return acr_http__acr_http_text(404, "Not Found")
        else:
            return (acr_http__route_handler(al_at(routes, exact)))(req)
    else:
        r = al_at(routes, head(dynamic))
        if (al_truthy(acr_http__route_method_ok_p(acr_http__route_method(r), method)) and
            al_truthy((
                acr_http__starts_with_p(path, acr_http__route_path(r))
                if al_truthy(acr_http__route_prefix(r))
                else al_equal(path, acr_http__route_path(r))
            ))):
            return acr_http__route_handler(r)(req)
        else:
            return acr_http__route_dispatch_loop(routes, tail(dynamic), req, method, path, exact)

# Builds a typed handler with constant-time exact lookup and declaration-order fallback.
# !caps: (!io !actors !e)
def acr_http__acr_http_router_typed[V, W](routes: list[AcrHttp__Route[V, W]]) -> Callable[[dict[str, V]], dict[str, W]]:
    if ((not (routes is None)) and
        (tail(routes) is None) and
        (not al_truthy(acr_http__route_prefix(head(routes))))):
        r = head(routes)
        method = acr_http__route_method(r)
        path = acr_http__route_path(r)
        action = acr_http__route_handler(r)
        any_method = al_equal(method, "*")
        return (lambda req: (
            lambda rq:
                (
                    action(req)
                    if ((al_truthy(any_method) or al_equal(method, rq.get(sym(":method")))) and
                        al_equal(path, rq.get(sym(":path"))))
                    else acr_http__acr_http_text(404, "Not Found")
                )
        )((sym("req") if al_num_eq(0, 1) else req)))
    else:
        table = acr_http__index_routes(routes, 0, {}, None)
        exact = head(table)
        dynamic = tail(table)
        entries: list[AcrHttp__Route[V, W]] = vec(*routes)
        return (lambda req: (
            lambda rq:
                (
                    lambda method:
                        (
                            lambda path:
                                (
                                    lambda by_path:
                                        (
                                            lambda hit:
                                                acr_http__route_dispatch_loop(entries, dynamic, req, method, path, hit)
                                        )((None if (by_path is None) else by_path.get(path)))
                                )(exact.get(method))
                        )(rq.get(sym(":path")))
                )(rq.get(sym(":method")))
        )((sym("req") if al_num_eq(0, 1) else req)))

# Route table built from a legacy untyped route list: its handlers publish no effects, so the
# table is instantiated at !dyn and only the legacy adapter below pays for dynamic dispatch.
type AcrHttp__LegacyRoute[V, W] = AcrHttp__Route[V, W]

# Keeps a legacy route's method/path typed: a non-string field can never match a request.
# local
def acr_http__route_field_str[A](field0: A) -> str:
    field = (sym("field") if al_num_eq(0, 1) else field0)
    if stringp(field):
        return field
    else:
        return ""

# Converts one legacy (method path handler) or ('prefix method path handler) list into a Route,
# normalizing a trailing-star pattern to a prefix match; nil for a malformed entry.
# local
# !caps: !dyn
def acr_http__legacy_route[R, V, W](route0: R) -> AcrHttp__LegacyRoute[V, W] | None:
    route = (sym("route") if al_num_eq(0, 1) else route0)
    if (not pairp(route)):
        return None
    elif al_eq(head(route), sym("prefix")):
        return acr_http__make_route(
            acr_http__route_field_str(nth(1, route)),
            acr_http__route_field_str(nth(2, route)),
            True,
            nth(3, route)
        )
    else:
        pattern = acr_http__route_field_str(nth(1, route))
        n = al_len(pattern)
        if ((n > 0) and al_num_eq(al_at(pattern, al_wrap((n - 1))), 42)):
            return acr_http__make_route(
                acr_http__route_field_str(nth(0, route)),
                al_sub(pattern, 0, al_wrap((n - 1))),
                True,
                nth(2, route)
            )
        else:
            return acr_http__make_route(acr_http__route_field_str(nth(0, route)), pattern, None, nth(2, route))

# Builds the typed route table of a legacy route list, preserving declaration order and
# skipping malformed entries exactly as the untyped dispatcher used to skip them.
# local
# !caps: !dyn
def acr_http__legacy_routes[R, V, W](routes: list[R], acc: list[AcrHttp__LegacyRoute[V, W]]) -> list[AcrHttp__LegacyRoute[V, W]]:
    if (routes is None):
        return reverse(acc)
    else:
        rt = acr_http__legacy_route(head(routes))
        return acr_http__legacy_routes(tail(routes), (acc if (rt is None) else cons(rt, acc)))

# Builds an HTTP request handler closure dispatching exact and prefix routes with 404 fallback.
# Legacy route lists carry untyped handlers, so their effects stay dynamic; acr-http-router-typed
# takes the same tables statically.
# !caps: (!io !actors !dyn)
def acr_http__acr_http_router[R, V, W](routes: list[R]) -> Callable[[dict[str, V]], dict[str, W]]:
    return acr_http__acr_http_router_typed(acr_http__legacy_routes(routes, None))

# Request result carries a cursor into the unread buffer and whether the complete head can be reused.
type AcrHttp__TcpReq[V] = tuple[str, str, dict[str, V] | None, str, int, bool]

# Reports a framing failure without retaining the rejected input.
# local
def acr_http__tcp_req_error[V](tag: str, detail: str) -> AcrHttp__TcpReq[V]:
    return [tag, detail, None, "", 0, None]

# Resolves framing before reading a request body. An empty field still counts as present.
# local
# !caps: !io
def acr_http__read_tcp_request_body(fd: int, rest: str, te: str | None, cl: str | None, max_body: int, timeout_ms: int) -> AcrHttp__RdRes:
    if ((not (te is None)) and (not (cl is None))):
        return [sym("bad-request"), "conflicting transfer-encoding and content-length", ""]
    elif (not (te is None)):
        if al_equal(acr_http__ascii_lower(acr_http__trim_ows(te)), "chunked"):
            return acr_http__read_chunked_loop(fd, rest, max_body, timeout_ms, 0, None)
        else:
            return [sym("bad-request"), "unsupported transfer-encoding", ""]
    elif (not (cl is None)):
        size = acr_http__parse_nonneg_int(cl)
        if (size < 0):
            return [sym("bad-request"), "invalid content-length", ""]
        elif (size > max_body):
            return [sym("body-too-large"), "body too large", ""]
        else:
            return acr_http__read_exact_body(fd, rest, size, timeout_ms)
    else:
        return [sym("ok"), "", rest]

# Validates a delimited head and copies the unread suffix only for a framed body.
# local
# !caps: !io
def acr_http__parse_tcp_request[V](fd: int, raw: str, base: int, end: int, rd_tmo: int, cfg: dict[str, int]) -> AcrHttp__TcpReq[V]:
    rline_end = string_find(raw, "\r\n", base)
    rl = acr_http__parse_request_line_range(raw, base, rline_end)
    headers = (
        acr_http__parse_headers_loop(raw, al_wrap((rline_end + 2)), end, {}, {}, 0, True)
        if al_eq(al_at(rl, 0), sym("ok"))
        else None
    )
    if (not al_eq(al_at(rl, 0), sym("ok"))):
        return acr_http__tcp_req_error(sym("bad-request"), al_at(rl, 1))
    elif (headers is None):
        return acr_http__tcp_req_error(sym("bad-request"), "invalid header field")
    elif (not al_truthy(acr_http__request_host_ok_p(al_at(rl, 4), al_at(rl, 1), al_at(rl, 2), headers))):
        return acr_http__tcp_req_error(sym("bad-request"), "missing or invalid Host")
    else:
        method = al_at(rl, 1)
        version = al_at(rl, 4)
        te = headers.get("transfer-encoding")
        has_te = al_bool((not (te is None)))
        ka = (
            None
            if (al_truthy(has_te) and al_equal(version, "HTTP/1.0"))
            else acr_http__should_keep_alive_p(version, headers)
        )
        cl = headers.get("content-length")
        framed = (has_te if al_truthy(has_te) else al_bool((not (cl is None))))
        next = al_wrap((end + 4))
        br = (
            acr_http__read_tcp_request_body(fd, acr_http__after_header(raw, end), te, cl, cfg.get(sym(":max-body-bytes")), rd_tmo)
            if al_truthy(framed)
            else None
        )
        if ((not (br is None)) and (not al_eq(al_at(br, 0), sym("ok")))):
            return acr_http__tcp_req_error((sym("body-too-large") if al_eq(al_at(br, 0), sym("body-too-large")) else sym("bad-request")), al_at(br, 1))
        else:
            return [
                sym("ok"),
                "",
                acr_http__hrec({
                    sym(":method"): method,
                    sym(":path"): al_at(rl, 2),
                    sym(":query"): al_at(rl, 3),
                    sym(":version"): version,
                    sym(":headers"): headers,
                    sym(":body"): ("" if (br is None) else al_at(br, 1)),
                    sym(":fd"): fd,
                    sym(":keep-alive"): ka,
                    sym(":write-timeout-ms"): cfg.get(sym(":write-timeout-ms"))
                }),
                (raw if (br is None) else al_at(br, 2)),
                (next if (br is None) else 0),
                (
                    (
                        (
                            al_bool(al_num_eq(base, 0)) and
                            (
                                al_bool((next <= 256)) and
                                (
                                    al_bool(al_num_eq(next, al_len(raw))) and
                                    (al_equal(version, "HTTP/1.1") and (al_equal(method, "GET") or al_equal(method, "HEAD")))
                                )
                            )
                        )
                        if al_truthy(ka)
                        else None
                    )
                    if (not al_truthy(framed))
                    else None
                )
            ]

# Delimits the current request and dispatches it to the strict parser without copying the head.
# local
# !caps: !io
def acr_http__read_http_request[V](fd: int, buf: str, start: int, cfg: dict[str, int]) -> AcrHttp__TcpReq[V]:
    rd_tmo = cfg.get(sym(":read-timeout-ms"))
    hr = acr_http__read_header_range(fd, buf, start, cfg.get(sym(":max-header-bytes")), rd_tmo, start)
    if al_eq(al_at(hr, 0), sym("ok")):
        return acr_http__parse_tcp_request(fd, al_at(hr, 1), al_at(hr, 3), al_at(hr, 2), rd_tmo, cfg)
    else:
        return acr_http__tcp_req_error(al_at(hr, 0), al_at(hr, 1))

# Invokes the handler on every request, including cache hits, and reports whether to read again.
# local
# !caps: (!io !actors !e)
def acr_http__serve_tcp_request[V, W](fd: int, handler: Callable[[dict[str, V]], dict[str, W]], req: dict[str, V], ka: bool, head_p: bool, wr_tmo: int) -> bool:
    return acr_http__serve_response(fd, (sym("resp") if al_num_eq(0, 1) else handler(req)), ka, head_p, wr_tmo)

# Writes one handler response and reports whether to read again.
# An informational response ends the connection: it cannot be followed by another final response.
# local
# !caps: !io
def acr_http__serve_response[W](fd: int, resp0: dict[str, W], ka: bool, head_p: bool, wr_tmo: int) -> bool:
    resp = (sym("resp") if al_num_eq(0, 1) else resp0)
    if (not mapp(resp)):
        acr_http__write_http_response(fd, acr_http__acr_http_text(500, "Invalid Handler Response"), None, wr_tmo, None)
        return None
    elif al_truthy(resp.get(sym(":streamed"))):
        if (al_truthy(ka) and al_truthy(resp.get(sym(":keep-alive")))):
            return True
        else:
            return None
    else:
        status = resp.get(sym(":status"))
        line = ("HTTP/1.1 200 OK\r\n" if al_eq(status, 200) else ("HTTP/1.1 404 Not Found\r\n" if al_eq(status, 404) else None))
        hdrs = resp.get(sym(":headers"))
        type_line = (
            acr_http__canonical_content_type_line(hdrs.get("content-type"))
            if ((not (line is None)) and mapp(hdrs) and al_num_eq(al_len(hdrs), 1))
            else None
        )
        if ((not (type_line is None)) and (not (line is None))):
            body0 = resp.get(sym(":body"))
            body = (body0 if stringp(body0) else "")
            conn = ("connection: keep-alive\r\n\r\n" if al_truthy(ka) else "connection: close\r\n\r\n")
            wire = acr_http__format_simple_response(line, type_line, conn, ("" if al_truthy(head_p) else body), al_len(body), None)
            return (ka if al_truthy(acr_http__write_http_wire(fd, wire, wr_tmo)) else None)
        else:
            keep = (
                (
                    al_bool((not al_truthy(acr_http__status_interim_p(status)))) and
                    al_bool((not al_truthy(acr_http__resp_closes_conn_p(resp))))
                )
                if al_truthy(ka)
                else None
            )
            return (keep if al_truthy(acr_http__write_http_response(fd, resp, keep, wr_tmo, head_p)) else None)

# Last canonical keep-alive response of a repeated request: #(status body content-type wire), where body and
# content-type are the exact string objects the handler returned and wire their framed bytes ("" = none).
type AcrHttp__WireCache = tuple[int, str, str, str]

# Placeholder cache that never matches: an empty wire marks it unused.
# local
def acr_http__empty_wire_cache() -> AcrHttp__WireCache:
    return [0, "", "", ""]

# Runs the handler for a repeated keep-alive request (every request still reaches it) and writes the response.
# A response with the identical status, body string and content-type objects as the cached one reuses its wire
# bytes: strings are immutable, so the framing is byte-identical. Returns the next cache, or nil to stop.
# local
# !caps: (!io !actors !e)
def acr_http__serve_repeat_request[V, W](fd: int, handler: Callable[[dict[str, V]], dict[str, W]], req: dict[str, V], head_p: bool, wr_tmo: int, cache: AcrHttp__WireCache) -> AcrHttp__WireCache | None:
    resp = (sym("resp") if al_num_eq(0, 1) else handler(req))
    if ((not mapp(resp)) or al_truthy(resp.get(sym(":streamed")))):
        if al_truthy(acr_http__serve_response(fd, resp, True, head_p, wr_tmo)):
            return cache
        else:
            return None
    else:
        status = resp.get(sym(":status"))
        hdrs = resp.get(sym(":headers"))
        body0 = resp.get(sym(":body"))
        ct = (hdrs.get("content-type") if (mapp(hdrs) and al_num_eq(al_len(hdrs), 1)) else None)
        if ((al_len(al_at(cache, 3)) > 0) and
            al_eq(status, al_at(cache, 0)) and
            al_eq(body0, al_at(cache, 1)) and
            al_eq(ct, al_at(cache, 2))):
            if al_truthy(acr_http__write_http_wire(fd, al_at(cache, 3), wr_tmo)):
                return cache
            else:
                return None
        else:
            line = ("HTTP/1.1 200 OK\r\n" if al_eq(status, 200) else ("HTTP/1.1 404 Not Found\r\n" if al_eq(status, 404) else None))
            type_line = (
                acr_http__canonical_content_type_line(ct)
                if ((not (line is None)) and (not (ct is None)))
                else None
            )
            if ((not (line is None)) and (not (type_line is None)) and stringp(body0) and stringp(ct)):
                wire = acr_http__format_simple_response(line, type_line, "connection: keep-alive\r\n\r\n", ("" if al_truthy(head_p) else body0), al_len(body0), None)
                if al_truthy(acr_http__write_http_wire(fd, wire, wr_tmo)):
                    return [(200 if al_eq(status, 200) else 404), body0, ct, wire]
                else:
                    return None
            elif al_truthy(acr_http__serve_response(fd, resp, True, head_p, wr_tmo)):
                return cache
            else:
                return None

# Byte-identical, standalone GET/HEAD heads need no reparsing. On a miss the entire read falls
# back to the cursor loop, including pipelined requests and partial headers, without discarding bytes.
# local
# !caps: (!io !actors !e)
def acr_http__conn_serve_repeated[V, W](fd: int, handler: Callable[[dict[str, V]], dict[str, W]], cfg: dict[str, int], rem_reqs: int, wire: str, req: dict[str, V], head_p: bool, want: int, rd_tmo: int, wr_tmo: int, cache: AcrHttp__WireCache) -> str:
    chunk = net.acr_tcp_read_opt(fd, want, rd_tmo)
    if (chunk is None):
        return sym("timeout")
    elif al_num_eq(al_len(chunk), 0):
        return sym("eof")
    elif ((rem_reqs > 1) and al_equal(chunk, wire)):
        next = acr_http__serve_repeat_request(fd, handler, req, head_p, wr_tmo, cache)
        if (next is None):
            return sym("done")
        else:
            return acr_http__conn_serve_repeated(fd, handler, cfg, al_wrap((rem_reqs - 1)), wire, req, head_p, want, rd_tmo, wr_tmo, next)
    else:
        return acr_http__conn_serve_loop(fd, chunk, 0, handler, cfg, rem_reqs)

# Serves sequential requests, retaining an unread pipeline suffix via its cursor.
# local
# !caps: (!io !actors !e)
def acr_http__conn_serve_loop[V, W](fd: int, buf: str, start: int, handler: Callable[[dict[str, V]], dict[str, W]], cfg: dict[str, int], rem_reqs: int) -> str:
    if (rem_reqs <= 0):
        return sym("max-requests")
    else:
        rr = acr_http__read_http_request(fd, buf, start, cfg)
        req0 = al_at(rr, 2)
        if ((not al_eq(al_at(rr, 0), sym("ok"))) or (req0 is None)):
            tag = al_at(rr, 0)
            wr_tmo = cfg.get(sym(":write-timeout-ms"))
            if al_eq(tag, sym("too-large")):
                acr_http__write_http_response(fd, acr_http__acr_http_text(431, "Request Header Fields Too Large"), None, wr_tmo, None)
            elif al_eq(tag, sym("body-too-large")):
                acr_http__write_http_response(fd, acr_http__acr_http_text(413, "Content Too Large"), None, wr_tmo, None)
            elif al_eq(tag, sym("bad-request")):
                acr_http__write_http_response(fd, acr_http__acr_http_text(400, "Bad Request"), None, wr_tmo, None)
            else:
                None
            return tag
        else:
            req1 = (sym("req") if al_num_eq(0, 1) else req0)
            next_buf = al_at(rr, 3)
            next_start = al_at(rr, 4)
            req_ka = req1.get(sym(":keep-alive"))
            ka = (al_bool((rem_reqs > 1)) if al_truthy(req_ka) else None)
            req = (req1 if al_eq(req_ka, ka) else map_put(req1, sym(":keep-alive"), ka))
            wr_tmo = cfg.get(sym(":write-timeout-ms"))
            head_p = al_equal(req.get(sym(":method")), "HEAD")
            if (not al_truthy(acr_http__serve_tcp_request(fd, handler, req, ka, head_p, wr_tmo))):
                return sym("done")
            elif al_truthy(al_at(rr, 5)):
                lim = al_wrap((cfg.get(sym(":max-header-bytes")) + 4))
                return acr_http__conn_serve_repeated(fd, handler, cfg, al_wrap((rem_reqs - 1)), next_buf, req, head_p, (lim if (lim < 4096) else 4096), cfg.get(sym(":read-timeout-ms")), wr_tmo, acr_http__empty_wire_cache())
            else:
                return acr_http__conn_serve_loop(fd, next_buf, next_start, handler, cfg, al_wrap((rem_reqs - 1)))

# Per-connection green actor: serves requests, closes fd cleanly, and notifies reaper before exiting.
# local
# !caps: (!io !actors !e)
def acr_http__conn_actor[V, W](fd: int, handler: Callable[[dict[str, V]], dict[str, W]], cfg: dict[str, int], reaper: Pid[AcrHttp__HttpReaperMsg]) -> str:
    acr_http__conn_serve_loop(fd, "", 0, handler, cfg, cfg.get(sym(":max-keep-alive-requests")))
    net.acr_tcp_close(fd)
    send(reaper, cons(sym("closed"), cons(self(), None)))
    return sym("ok")

# Close every active connection socket (when fd >= 0) and forcefully kill its actor during server shutdown.
# local
# !caps: (!io !actors)
def acr_http__reaper_kill_all[M](active: dict[Pid[M], int], pids: list[Pid[M]]) -> bool:
    if (pids is None):
        return True
    else:
        cpid = head(pids)
        cfd = active.get(cpid)
        if (cfd >= 0):
            net.acr_tcp_close(cfd)
        sup.exit_actor(cpid, sym("kill"))
        return acr_http__reaper_kill_all(active, tail(pids))

# Wait for 'down from every killed plain-HTTP connection actor (or deadline), closing any late accepted sockets.
# local
# !caps: (!io !actors)
def acr_http__reaper_await_downs(active: dict[Pid[AcrHttp__HttpConnMsg], int], deadline_ns: int) -> bool:
    if al_num_eq(al_len(active), 0):
        return True
    else:
        rem_ms = al_div((deadline_ns - sys_time_ns()), 1000000)
        if (rem_ms <= 0):
            return None
        else:
            got = recv_timeout(rem_ms)
            if (got is None):
                return None
            else:
                msg = tail(got)
                if (pairp(msg) and al_eq(head(msg), sym("down"))):
                    cpid = nth(1, msg)
                    return acr_http__reaper_await_downs((map_del(active, cpid) if (al_truthy(pidp(cpid)) and (cpid in active)) else active), deadline_ns)
                elif (numberp(msg) and (not f64p(msg))):
                    net.acr_tcp_close(msg)
                    return acr_http__reaper_await_downs(active, deadline_ns)
                elif (pairp(msg) and al_eq(head(msg), sym("accept"))):
                    net.acr_tcp_close(nth(1, msg))
                    return acr_http__reaper_await_downs(active, deadline_ns)
                else:
                    return acr_http__reaper_await_downs(active, deadline_ns)

# Ends a reaper drain: in their original order, every request set aside while draining is re-queued, except
# that a concurrent stop's own drain request is answered at once (this drain has just covered it).
# local
# !caps: !actors
def acr_http__reaper_drain_finish[H](held: list[H]) -> bool:
    if (held is None):
        return True
    else:
        msg = (sym("held") if al_num_eq(0, 1) else head(held))
        if (pairp(msg) and al_eq(head(msg), sym("drain"))):
            send(nth(2, msg), [sym("reaper-drained"), self()])
        else:
            send(self(), msg)
        return acr_http__reaper_drain_finish(tail(held))

# Stop-time drain of a plain or HTTPS reaper (acr-http-stop): until pending distinct acceptors have reported
# 'drained (each after handing over its last accepted fd; acked lists them, so a repeated report never counts
# twice) or deadline-ns passes, every accepted socket still arriving is closed instead of served, and connection
# exits and stream writers are tracked as usual. Other requests are set aside for reaper-drain-finish.
# Returns the updated active map.
# local
# !caps: (!io !actors)
def acr_http__reaper_drain[M, A, H](active: dict[Pid[M], int], pending: int, acked: list[A], deadline_ns: int, held: list[H]) -> dict[Pid[M], int]:
    rem_ms = al_div((deadline_ns - sys_time_ns()), 1000000)
    if ((pending <= 0) or (rem_ms <= 0)):
        acr_http__reaper_drain_finish(reverse(held))
        return active
    else:
        got = recv_timeout(rem_ms)
        if (got is None):
            acr_http__reaper_drain_finish(reverse(held))
            return active
        else:
            msg = tail(got)
            if (numberp(msg) and (not f64p(msg))):
                net.acr_tcp_close(msg)
                return acr_http__reaper_drain(active, pending, acked, deadline_ns, held)
            elif (pairp(msg) and (al_eq(head(msg), sym("accept")) or al_eq(head(msg), sym("accept-fd")))):
                net.acr_tcp_close(nth(1, msg))
                return acr_http__reaper_drain(active, pending, acked, deadline_ns, held)
            elif (pairp(msg) and al_eq(head(msg), sym("drained"))):
                from_ = nth(1, msg)
                if al_truthy(member(from_, acked)):
                    return acr_http__reaper_drain(active, pending, acked, deadline_ns, held)
                else:
                    return acr_http__reaper_drain(active, al_wrap((pending - 1)), cons(from_, acked), deadline_ns, held)
            elif (pairp(msg) and al_eq(head(msg), sym("closed"))):
                cpid = nth(1, msg)
                return acr_http__reaper_drain((map_del(active, cpid) if (cpid in active) else active), pending, acked, deadline_ns, held)
            elif (pairp(msg) and al_eq(head(msg), sym("down"))):
                cpid = nth(1, msg)
                if (cpid in active):
                    cfd = active.get(cpid)
                    if ((not al_eq(nth(2, msg), sym("normal"))) and (cfd >= 0)):
                        net.acr_tcp_close(cfd)
                    return acr_http__reaper_drain(map_del(active, cpid), pending, acked, deadline_ns, held)
                else:
                    return acr_http__reaper_drain(active, pending, acked, deadline_ns, held)
            elif (pairp(msg) and al_eq(head(msg), sym("track-writer"))):
                wpid = nth(1, msg)
                monitor(wpid)
                return acr_http__reaper_drain(map_put(active, wpid, -1), pending, acked, deadline_ns, held)
            else:
                return acr_http__reaper_drain(active, pending, acked, deadline_ns, cons(msg, held))

# Connection spawner & crash-cleanup reaper: spawns unlinked connection actors, monitors them,
# and immediately closes any client fd whose connection actor crashed before normal cleanup.
# local
# !caps: (!io !actors !e)
def acr_http__conn_reaper_loop[V, W](handler: Callable[[dict[str, V]], dict[str, W]], cfg: dict[str, int], reaper_self: Pid[AcrHttp__HttpReaperMsg], active: dict[Pid[AcrHttp__HttpConnMsg], int]) -> str:
    msg = recv()
    if (numberp(msg) and (not f64p(msg))):
        cfd = msg
        cpid = spawn((lambda : acr_http__conn_actor(cfd, handler, cfg, reaper_self)), None)
        monitor(cpid)
        return acr_http__conn_reaper_loop(handler, cfg, reaper_self, map_put(active, cpid, cfd))
    elif (pairp(msg) and al_eq(head(msg), sym("accept"))):
        cfd = nth(1, msg)
        cpid = spawn((lambda : acr_http__conn_actor(cfd, handler, cfg, reaper_self)), None)
        monitor(cpid)
        return acr_http__conn_reaper_loop(handler, cfg, reaper_self, map_put(active, cpid, cfd))
    elif (pairp(msg) and al_eq(head(msg), sym("closed"))):
        cpid = nth(1, msg)
        next_active = (map_del(active, cpid) if (cpid in active) else active)
        return acr_http__conn_reaper_loop(handler, cfg, reaper_self, next_active)
    elif (pairp(msg) and al_eq(head(msg), sym("down"))):
        cpid = nth(1, msg)
        reason = nth(2, msg)
        if (cpid in active):
            if (not al_eq(reason, sym("normal"))):
                net.acr_tcp_close(active.get(cpid))
            return acr_http__conn_reaper_loop(handler, cfg, reaper_self, map_del(active, cpid))
        else:
            return acr_http__conn_reaper_loop(handler, cfg, reaper_self, active)
    elif (pairp(msg) and al_eq(head(msg), sym("drain"))):
        next_active = acr_http__reaper_drain(active, nth(1, msg), None, (sys_time_ns() + 3000000000), None)
        send(nth(2, msg), [sym("reaper-drained"), reaper_self])
        return acr_http__conn_reaper_loop(handler, cfg, reaper_self, next_active)
    elif (pairp(msg) and al_eq(head(msg), sym("stop"))):
        acr_http__reaper_kill_all(active, map_keys(active))
        acr_http__reaper_await_downs(active, (sys_time_ns() + 2000000000))
        send(nth(1, msg), [sym("reaper-stopped"), reaper_self])
        return sym("stopped")
    else:
        return acr_http__conn_reaper_loop(handler, cfg, reaper_self, active)

# True once listener handle lfd has been closed (acr-http-stop closes every listener before its acceptors drain).
# A zero-byte read only borrows the handle, never touching the socket: "" while it is open, nil once closed.
# local
# !caps: !io
def acr_http__listener_closed_p(lfd: int) -> bool:
    return al_bool((net.acr_tcp_read_opt(lfd, 0, 0) is None))

# A drained acceptor holds no socket and only waits for the supervisor to terminate it.
# local
# !caps: !actors
def acr_http__acceptor_park() -> str:
    _m = recv()
    return acr_http__acceptor_park()

# Supervised TCP accept loop forwarding each accepted client fd to the connection reaper. It drains on its own
# once its listener is closed: every fd it accepted has then been handed over, so it reports (drained self) to
# the reaper behind its last fd and parks, and the supervisor's stop never kills it while it holds a socket.
# local
# !caps: (!io !actors)
def acr_http__accept_loop_actor(lfd: int, reaper: Pid[AcrHttp__HttpReaperMsg], poll_ms: int) -> str:
    cfd = net.acr_tcp_accept_opt(lfd, poll_ms)
    if (not (cfd is None)):
        send(reaper, cfd)
        return acr_http__accept_loop_actor(lfd, reaper, poll_ms)
    elif al_truthy(acr_http__listener_closed_p(lfd)):
        send(reaper, cons(sym("drained"), cons(self(), None)))
        return acr_http__acceptor_park()
    else:
        return acr_http__accept_loop_actor(lfd, reaper, poll_ms)

# Closes every listener acquired by this server, including partial groups on bind failure.
# local
# !caps: !io
def acr_http__close_http_listeners(listeners: list[int]) -> bool:
    if (listeners is None):
        return True
    else:
        net.acr_tcp_close(head(listeners))
        return acr_http__close_http_listeners(tail(listeners))

# Binds the rest of a reuseport group to the first socket's address and actual port.
# local
# !caps: !io
def acr_http__bind_http_listeners(port: int, remaining: int, listeners: list[int]) -> list[int]:
    if (remaining <= 0):
        return reverse(listeners)
    else:
        lp = net.acr_tcp_listen_reuseport_opt(port)
        if (lp is None):
            acr_http__close_http_listeners(listeners)
            return None
        else:
            return acr_http__bind_http_listeners(port, al_wrap((remaining - 1)), cons(head(lp), listeners))

# Repeats a shared listener for concurrent accept actors without binding the port again.
# local
def acr_http__http_shared_listeners(fd: int, n: int) -> list[int]:
    if (n <= 0):
        return None
    else:
        return cons(fd, acr_http__http_shared_listeners(fd, al_wrap((n - 1))))

# Builds supervisor specs for all listeners so shutdown covers the entire group; each listener child gets a
# distinct id (http-listener-<i>) because the supervisor rejects duplicate child ids.
# Each spec carries the listener's accept-actor thunk, so the supervisor starts it statically.
# local
# !caps: (!io !actors !e)
def acr_http__http_listener_specs(listeners: list[int], reaper: Pid[AcrHttp__HttpReaperMsg], poll_ms: int, idx: int) -> list[Any]:
    if (listeners is None):
        result = None
    else:
        result = cons(
            sup.acr_child_spec(
                string_to_symbol(("http-listener-" + str(idx))),
                (lambda : acr_http__accept_loop_actor(head(listeners), reaper, poll_ms))
            ),
            acr_http__http_listener_specs(tail(listeners), reaper, poll_ms, al_wrap((idx + 1)))
        )
    assert al_truthy(sup.childspec(sym, sym, _bange)), "ensures"
    return result

# Acquires all listeners before starting actors, returning nil if any bind fails.
# local
# !caps: (!io !actors !e)
def acr_http__http_start_impl[U, V, W, X](port: int, handler: Callable[[dict[str, V]], dict[str, W]], opts: dict[str, U] | None, n: int, reuseport: bool) -> dict[str, X] | None:
    lp = (
        net.acr_tcp_listen_reuseport_opt(port)
        if al_truthy(reuseport)
        else net.acr_tcp_listen_opt(port)
    )
    if (lp is None):
        return None
    else:
        lfd = head(lp)
        bound_port = tail(lp)
        listeners = (
            acr_http__bind_http_listeners((al_wrap((0 - bound_port)) if (port < 0) else bound_port), al_wrap((n - 1)), [lfd])
            if al_truthy(reuseport)
            else [lfd]
        )
        accept_listeners = (listeners if al_truthy(reuseport) else acr_http__http_shared_listeners(lfd, n))
        if (listeners is None):
            return None
        else:
            cfg = {
                sym(":read-timeout-ms"): acr_http__opt_i64(opts, sym(":read-timeout-ms"), 15000),
                sym(":write-timeout-ms"): acr_http__opt_i64(opts, sym(":write-timeout-ms"), 15000),
                sym(":max-header-bytes"): acr_http__opt_i64(opts, sym(":max-header-bytes"), 65536),
                sym(":max-body-bytes"): acr_http__opt_i64(opts, sym(":max-body-bytes"), 16777216),
                sym(":max-keep-alive-requests"): acr_http__opt_i64(opts, sym(":max-keep-alive-requests"), 1000)
            }
            poll_ms = acr_http__opt_i64(opts, sym(":accept-poll-ms"), 200)
            reaper = spawn((lambda : acr_http__conn_reaper_loop(handler, cfg, self(), {})), None)
            specs = acr_http__http_listener_specs(accept_listeners, reaper, poll_ms, 0)
            sup_pid = sup.start_supervisor_typed_opts(sym("one-for-one"), specs, 100, 60)
            handle = acr_http__hrec({
                sym(":lfd"): lfd,
                sym(":listeners"): listeners,
                sym(":port"): bound_port,
                sym(":sup"): sup_pid,
                sym(":reaper"): reaper,
                sym(":acceptors"): al_len(accept_listeners)
            })
            __xar_msg = recv_timeout(5000)  # recv-match
            if __xar_msg is None:
                acr_http__acr_http_stop(handle)
                return None
            else:
                __xar_m = __xar_msg[1]
                match __xar_m:
                    case [_xa_m0, p, _] if (_xa_m0 == sym("sup-ready") and al_equal(p, sup_pid)):
                        return handle

# Starts an exclusive HTTP server with concurrent acceptors sharing one listener by default.
# :reuseport t explicitly permits kernel port sharing; :acceptors sets the count (1..16).
# !caps: (!io !actors !e)
def acr_http__acr_http_start[U, V, W, R](port: int, handler: Callable[[dict[str, V]], dict[str, W]], opts: dict[str, U] | None) -> R:
    n = acr_http__opt_i64(opts, sym(":acceptors"), (1 if (port < 0) else 4))
    reuseport = (
        mapp(opts) and
        (al_bool((sym(":reuseport") in opts)) and al_bool((not (opts.get(sym(":reuseport")) is None))))
    )
    srv = (
        sym("server")
        if al_num_eq(0, 1)
        else acr_http__http_start_impl(port, handler, opts, (1 if (n < 1) else (16 if (n > 16) else n)), reuseport)
    )
    return srv

# Starts a green-actor HTTP/1.1 server on port with default options, returning a server handle map.
# !caps: (!io !actors !e)
def acr_http__acr_http_listen[V, W, R](port: int, handler: Callable[[dict[str, V]], dict[str, W]]) -> R:
    return acr_http__acr_http_start(port, handler, {})

# Alias for acr-http-listen starting a green-actor HTTP/1.1 server on port with default options.
# !caps: (!io !actors !e)
def acr_http__acr_http_serve[V, W, R](port: int, handler: Callable[[dict[str, V]], dict[str, W]]) -> R:
    return acr_http__acr_http_start(port, handler, {})

# Returns the bound TCP port number of a running HTTP server handle.
def acr_http__acr_http_port[V](handle: dict[str, V]) -> int:
    h = (sym("handle") if al_num_eq(0, 1) else handle)
    return h.get(sym(":port"))

# Drains the acceptors, then requests supervisor/reaper shutdown, returning t after bounded acknowledgement waits.
# Every accepted socket reaches the reaper (which closes the late ones) before any acceptor is killed: the reaper
# learns how many 'drained reports to await before the listeners close, closing them wakes acceptors parked in
# accept and makes each drain (accept-loop-actor), and the supervisor's kill follows the reaper's acknowledgement.
# !caps: (!io !actors)
def acr_http__acr_http_stop[V](handle0: dict[str, V]) -> bool:
    handle = (sym("handle") if al_num_eq(0, 1) else handle0)
    sup_pid = handle.get(sym(":sup"))
    lfd = handle.get(sym(":lfd"))
    reaper = handle.get(sym(":reaper"))
    me = self()
    send(
        reaper,
        [sym("drain"), (handle.get(sym(":acceptors")) if (sym(":acceptors") in handle) else 1), me]
    )
    if (sym(":listeners") in handle):
        acr_http__close_http_listeners(handle.get(sym(":listeners")))
    else:
        net.acr_tcp_close(lfd)
    __xar_msg = recv_timeout(5000)  # recv-match
    if __xar_msg is None:
        None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case [_xa_m0, p] if (_xa_m0 == sym("reaper-drained") and al_equal(p, reaper)):
                True
    send(sup_pid, [sym("stop"), me])
    acceptors_stopped = (
        lambda __xar_msg:
            (
                None
                if (__xar_msg is None)
                else (
                    lambda __xar_m:
                        (
                            (lambda p: True)(head(tail(__xar_m)))
                            if ((is_pair(__xar_m) and al_equal(head(__xar_m), sym("sup-stopped")) and (is_pair(tail(__xar_m)) and True and (tail(tail(__xar_m)) is None))) and (lambda p: al_equal(p, sup_pid))(head(tail(__xar_m))))
                            else None
                        )
                )(__xar_msg[1])
            )
    )(recv_timeout(5000))
    send(reaper, [sym("stop"), me])
    reaper_stopped = (
        lambda __xar_msg:
            (
                None
                if (__xar_msg is None)
                else (
                    lambda __xar_m:
                        (
                            (lambda p: True)(head(tail(__xar_m)))
                            if ((is_pair(__xar_m) and al_equal(head(__xar_m), sym("reaper-stopped")) and (is_pair(tail(__xar_m)) and True and (tail(tail(__xar_m)) is None))) and (lambda p: al_equal(p, reaper))(head(tail(__xar_m))))
                            else None
                        )
                )(__xar_msg[1])
            )
    )(recv_timeout(5000))
    return True

# Parses one complete HTTP/1.1 request over TLS 1.3, returning #('ok "" req next-buf conn1)
# or #(err-tag detail nil "" conn1). Enforces identical strict RFC 9112 validation as plain HTTP.
# local
# !caps: !io
def acr_http__tls_read_http_request[V](conn: tls.Tlsconnection, buf: str, cfg: dict[str, int]) -> tuple[str, str, dict[str, V] | None, str, tls.Tlsconnection]:
    max_hdr = cfg.get(sym(":max-header-bytes"))
    max_body = cfg.get(sym(":max-body-bytes"))
    rd_tmo = cfg.get(sym(":read-timeout-ms"))
    wr_tmo = cfg.get(sym(":write-timeout-ms"))
    match acr_http__tls_read_header_block(conn, buf, max_hdr, rd_tmo, 0):
        case AcrHttp__TlsHdrErr(c1, tag, detail):
            return [tag, detail, None, "", c1]
        case AcrHttp__TlsHdrOk(c1, hdr_block, rest0):
            hblen = al_len(hdr_block)
            first_crlf = string_find(hdr_block, "\r\n", 0)
            rline_end = (first_crlf if (first_crlf >= 0) else hblen)
            hdr_start = (al_wrap((first_crlf + 2)) if (first_crlf >= 0) else hblen)
            rl = (
                acr_http__parse_request_line_range(hdr_block, 0, rline_end)
                if al_truthy(acr_http__head_framing_ok_p(hdr_block))
                else [sym("err"), "invalid header framing", "", "", ""]
            )
            headers = (
                acr_http__parse_headers_loop(hdr_block, hdr_start, hblen, {}, {}, 0, True)
                if al_eq(al_at(rl, 0), sym("ok"))
                else None
            )
            if (not al_eq(al_at(rl, 0), sym("ok"))):
                return [sym("bad-request"), al_at(rl, 1), None, "", c1]
            elif (headers is None):
                return [sym("bad-request"), "invalid header field", None, "", c1]
            elif (not al_truthy(acr_http__request_host_ok_p(al_at(rl, 4), al_at(rl, 1), al_at(rl, 2), headers))):
                return [sym("bad-request"), "missing or invalid Host", None, "", c1]
            else:
                method = al_at(rl, 1)
                path = al_at(rl, 2)
                query = al_at(rl, 3)
                version = al_at(rl, 4)
                has_te = al_bool(("transfer-encoding" in headers))
                ka = (
                    None
                    if (al_truthy(has_te) and al_equal(version, "HTTP/1.0"))
                    else acr_http__should_keep_alive_p(version, headers)
                )
                te = (headers.get("transfer-encoding") if al_truthy(has_te) else "")
                has_cl = al_bool(("content-length" in headers))
                if (al_truthy(has_te) and al_truthy(has_cl)):
                    return [sym("bad-request"), "conflicting transfer-encoding and content-length", None, "", c1]
                elif al_truthy(has_te):
                    if (not al_equal(acr_http__ascii_lower(acr_http__trim_ows(te)), "chunked")):
                        return [sym("bad-request"), "unsupported transfer-encoding", None, "", c1]
                    else:
                        match acr_http__tls_read_chunked_loop(c1, rest0, max_body, rd_tmo, 0, None):
                            case AcrHttp__TlsBufTooLarge(c2, msg):
                                return [sym("body-too-large"), msg, None, "", c2]
                            case AcrHttp__TlsBufErr(c2, msg):
                                return [sym("bad-request"), msg, None, "", c2]
                            case AcrHttp__TlsBufOk(c2, body, rest1):
                                return [
                                    sym("ok"),
                                    "",
                                    acr_http__hrec({
                                        sym(":method"): method,
                                        sym(":path"): path,
                                        sym(":query"): query,
                                        sym(":version"): version,
                                        sym(":headers"): headers,
                                        sym(":body"): body,
                                        sym(":fd"): -1,
                                        sym(":tls-conn"): c2,
                                        sym(":keep-alive"): ka,
                                        sym(":write-timeout-ms"): wr_tmo
                                    }),
                                    rest1,
                                    c2
                                ]
                elif al_truthy(has_cl):
                    cl = acr_http__parse_nonneg_int(headers.get("content-length"))
                    if (cl < 0):
                        return [sym("bad-request"), "invalid content-length", None, "", c1]
                    elif (cl > max_body):
                        return [sym("body-too-large"), "body too large", None, "", c1]
                    else:
                        match acr_http__tls_read_exact_body(c1, rest0, cl, rd_tmo):
                            case AcrHttp__TlsBufTooLarge(c2, msg):
                                return [sym("body-too-large"), msg, None, "", c2]
                            case AcrHttp__TlsBufErr(c2, msg):
                                return [sym("bad-request"), msg, None, "", c2]
                            case AcrHttp__TlsBufOk(c2, body, rest1):
                                return [
                                    sym("ok"),
                                    "",
                                    acr_http__hrec({
                                        sym(":method"): method,
                                        sym(":path"): path,
                                        sym(":query"): query,
                                        sym(":version"): version,
                                        sym(":headers"): headers,
                                        sym(":body"): body,
                                        sym(":fd"): -1,
                                        sym(":tls-conn"): c2,
                                        sym(":keep-alive"): ka,
                                        sym(":write-timeout-ms"): wr_tmo
                                    }),
                                    rest1,
                                    c2
                                ]
                else:
                    return [
                        sym("ok"),
                        "",
                        acr_http__hrec({
                            sym(":method"): method,
                            sym(":path"): path,
                            sym(":query"): query,
                            sym(":version"): version,
                            sym(":headers"): headers,
                            sym(":body"): "",
                            sym(":fd"): -1,
                            sym(":tls-conn"): c1,
                            sym(":keep-alive"): ka,
                            sym(":write-timeout-ms"): wr_tmo
                        }),
                        rest0,
                        c1
                    ]

# Drain every TlsStreamTaken marker acr-http-stream-start left in this actor's mailbox, returning the
# most recent stream writer that took over the connection's TLS state (nil when none did). The serve
# loop's own TLSConnection is stale from that moment on: reusing it would repeat an AES-GCM nonce.
# local
# !caps: !actors
def acr_http__tls_drain_taken(last: Pid[AcrHttp__TlsStreamCmd] | None) -> Pid[AcrHttp__TlsStreamCmd] | None:
    w = (
        lambda __xar_msg:
            (
                None
                if (__xar_msg is None)
                else (
                    lambda __xar_m:
                        ((lambda wpid: wpid)(__xar_m.writer) if isinstance(__xar_m, AcrHttp__TlsStreamTaken) else None)
                )(__xar_msg[1])
            )
    )(recv_timeout(0))
    if (w is None):
        return last
    else:
        return acr_http__tls_drain_taken(w)

# Serves sequential HTTP/1.1 keep-alive requests over one accepted TLS 1.3 connection.
# Returns the latest usable TLSConnection for authenticated close_notify, or nil if already closed.
# local
# !caps: (!io !actors !e)
def acr_http__https_conn_serve_loop[V, W](conn: tls.Tlsconnection, buf: str, handler: Callable[[dict[str, V]], dict[str, W]], cfg: dict[str, int], rem_reqs: int, reaper: Pid[AcrHttp__HttpsReaperMsg]) -> tls.Tlsconnection | None:
    if (rem_reqs <= 0):
        return conn
    else:
        rr = acr_http__tls_read_http_request(conn, buf, cfg)
        req0 = al_at(rr, 2)
        c1 = al_at(rr, 4)
        if ((not al_eq(al_at(rr, 0), sym("ok"))) or (req0 is None)):
            tag = al_at(rr, 0)
            if al_eq(tag, sym("too-large")):
                return acr_http__tls_write_http_response(c1, acr_http__acr_http_text(431, "Request Header Fields Too Large"), None, None)
            elif al_eq(tag, sym("body-too-large")):
                return acr_http__tls_write_http_response(c1, acr_http__acr_http_text(413, "Content Too Large"), None, None)
            elif al_eq(tag, sym("bad-request")):
                return acr_http__tls_write_http_response(c1, acr_http__acr_http_text(400, "Bad Request"), None, None)
            else:
                return c1
        else:
            req1 = (sym("req") if al_num_eq(0, 1) else req0)
            next_buf = al_at(rr, 3)
            ka = (al_bool((rem_reqs > 1)) if al_truthy(req1.get(sym(":keep-alive"))) else None)
            req2 = (req1 if al_eq(req1.get(sym(":keep-alive")), ka) else map_put(req1, sym(":keep-alive"), ka))
            req = map_put(map_put(req2, sym(":tls-reaper"), reaper), sym(":tls-owner"), self())
            head_p = al_equal(req.get(sym(":method")), "HEAD")
            resp = (sym("resp") if al_num_eq(0, 1) else handler(req))
            taken = acr_http__tls_drain_taken(None)
            if (mapp(resp) and al_truthy(resp.get(sym(":streamed")))):
                c2 = (resp.get(sym(":tls-conn")) if (sym(":tls-conn") in resp) else None)
                if (al_truthy(ka) and al_truthy(resp.get(sym(":keep-alive"))) and (not (c2 is None))):
                    if ((not (taken is None)) and
                        (not ((sym(":tls-reaped") in resp) and al_truthy(resp.get(sym(":tls-reaped")))))):
                        acr_http__tls_writer_reap(taken)
                    return acr_http__https_conn_serve_loop(c2, next_buf, handler, cfg, al_wrap((rem_reqs - 1)), reaper)
                elif (not (c2 is None)):
                    return c2
                else:
                    if (not (taken is None)):
                        send(taken, AcrHttp__TlsStreamCancel())
                    return None
            elif (not (taken is None)):
                send(taken, AcrHttp__TlsStreamCancel())
                return None
            elif mapp(resp):
                ka2 = (
                    (
                        al_bool((not al_truthy(acr_http__status_interim_p(resp.get(sym(":status")))))) and
                        al_bool((not al_truthy(acr_http__resp_closes_conn_p(resp))))
                    )
                    if al_truthy(ka)
                    else None
                )
                c2 = acr_http__tls_write_http_response(c1, resp, ka2, head_p)
                if (c2 is None):
                    return None
                elif al_truthy(ka2):
                    return acr_http__https_conn_serve_loop(c2, next_buf, handler, cfg, al_wrap((rem_reqs - 1)), reaper)
                else:
                    return c2
            else:
                return acr_http__tls_write_http_response(c1, acr_http__acr_http_text(500, "Invalid Handler Response"), None, None)

# Per-connection green actor for HTTPS: runs the TLS 1.3 handshake on the raw socket the reaper
# already tracks (so one slow or idle client blocks only itself, never the accept loop), then serves
# keep-alive requests, sends close_notify, and notifies the reaper.
# local
# !caps: (!io !fs-ro !actors !e)
def acr_http__https_conn_actor[V, W](cfd: int, cert_der: str, priv_seed: str, handler: Callable[[dict[str, V]], dict[str, W]], cfg: dict[str, int], reaper: Pid[AcrHttp__HttpsReaperMsg]) -> str:
    conn = tls.acr_tls_accept_fd(cfd, cert_der, priv_seed, cfg.get(sym(":handshake-timeout-ms")))
    if (conn is None):
        net.acr_tcp_close(cfd)
        send(reaper, cons(sym("closed"), cons(self(), None)))
        return sym("bad-handshake")
    else:
        final_conn = acr_http__https_conn_serve_loop(conn, "", handler, cfg, cfg.get(sym(":max-keep-alive-requests")), reaper)
        if (not (final_conn is None)):
            tls.acr_tls_close(final_conn)
        else:
            net.acr_tcp_close(cfd)
        send(reaper, cons(sym("closed"), cons(self(), None)))
        return sym("ok")

# Wait for 'down from every killed HTTPS connection actor (or deadline), closing any late accepted sockets.
# local
# !caps: (!io !actors)
def acr_http__https_reaper_await_downs(active: dict[Pid[AcrHttp__HttpsTracked], int], deadline_ns: int) -> bool:
    if al_num_eq(al_len(active), 0):
        return True
    else:
        rem_ms = al_div((deadline_ns - sys_time_ns()), 1000000)
        if (rem_ms <= 0):
            return None
        else:
            got = recv_timeout(rem_ms)
            if (got is None):
                return None
            else:
                msg = tail(got)
                if (pairp(msg) and al_eq(head(msg), sym("down"))):
                    cpid = nth(1, msg)
                    return acr_http__https_reaper_await_downs((map_del(active, cpid) if (al_truthy(pidp(cpid)) and (cpid in active)) else active), deadline_ns)
                elif (pairp(msg) and al_eq(head(msg), sym("accept-fd"))):
                    net.acr_tcp_close(nth(1, msg))
                    return acr_http__https_reaper_await_downs(active, deadline_ns)
                else:
                    return acr_http__https_reaper_await_downs(active, deadline_ns)

# Connection spawner & crash-cleanup reaper for HTTPS connections.
# Tracks only raw TCP fds (never stale TLSConnection seq state) so crash/stop cleanup cannot reuse an AEAD nonce.
# local
# !caps: (!io !fs-ro !actors !e)
def acr_http__https_reaper_loop[V, W](cert_der: str, priv_seed: str, handler: Callable[[dict[str, V]], dict[str, W]], cfg: dict[str, int], reaper_self: Pid[AcrHttp__HttpsReaperMsg], active: dict[Pid[AcrHttp__HttpsTracked], int]) -> str:
    msg = recv()
    if (pairp(msg) and al_eq(head(msg), sym("accept-fd"))):
        cfd = nth(1, msg)
        cpid = spawn(
            (lambda : acr_http__https_conn_actor(cfd, cert_der, priv_seed, handler, cfg, reaper_self)),
            None
        )
        monitor(cpid)
        return acr_http__https_reaper_loop(cert_der, priv_seed, handler, cfg, reaper_self, map_put(active, cpid, cfd))
    elif (pairp(msg) and al_eq(head(msg), sym("track-writer"))):
        wpid = nth(1, msg)
        monitor(wpid)
        return acr_http__https_reaper_loop(cert_der, priv_seed, handler, cfg, reaper_self, map_put(active, wpid, -1))
    elif (pairp(msg) and al_eq(head(msg), sym("closed"))):
        cpid = nth(1, msg)
        next_active = (map_del(active, cpid) if (cpid in active) else active)
        return acr_http__https_reaper_loop(cert_der, priv_seed, handler, cfg, reaper_self, next_active)
    elif (pairp(msg) and al_eq(head(msg), sym("down"))):
        cpid = nth(1, msg)
        reason = nth(2, msg)
        if (cpid in active):
            cfd = active.get(cpid)
            if ((not al_eq(reason, sym("normal"))) and (cfd >= 0)):
                net.acr_tcp_close(cfd)
            return acr_http__https_reaper_loop(cert_der, priv_seed, handler, cfg, reaper_self, map_del(active, cpid))
        else:
            return acr_http__https_reaper_loop(cert_der, priv_seed, handler, cfg, reaper_self, active)
    elif (pairp(msg) and al_eq(head(msg), sym("drain"))):
        next_active = acr_http__reaper_drain(active, nth(1, msg), None, (sys_time_ns() + 3000000000), None)
        send(nth(2, msg), [sym("reaper-drained"), reaper_self])
        return acr_http__https_reaper_loop(cert_der, priv_seed, handler, cfg, reaper_self, next_active)
    elif (pairp(msg) and al_eq(head(msg), sym("stop"))):
        acr_http__reaper_kill_all(active, map_keys(active))
        acr_http__https_reaper_await_downs(active, (sys_time_ns() + 2000000000))
        send(nth(1, msg), [sym("reaper-stopped"), reaper_self])
        return sym("stopped")
    else:
        return acr_http__https_reaper_loop(cert_der, priv_seed, handler, cfg, reaper_self, active)

# Supervised TCP accept loop handing each accepted socket to the HTTPS reaper. Only the raw accept
# happens here: the TLS handshake runs in the per-connection actor, so an idle or stalled client
# cannot hold up every other connection for the handshake timeout. Drains like accept-loop-actor.
# local
# !caps: (!io !actors)
def acr_http__https_accept_loop_actor(lfd: int, reaper: Pid[AcrHttp__HttpsReaperMsg], poll_ms: int) -> str:
    cfd = net.acr_tcp_accept_opt(lfd, poll_ms)
    if (not (cfd is None)):
        send(reaper, cons(sym("accept-fd"), cons(cfd, None)))
        return acr_http__https_accept_loop_actor(lfd, reaper, poll_ms)
    elif al_truthy(acr_http__listener_closed_p(lfd)):
        send(reaper, cons(sym("drained"), cons(self(), None)))
        return acr_http__acceptor_park()
    else:
        return acr_http__https_accept_loop_actor(lfd, reaper, poll_ms)

# Binds, supervises and wires the server actors for acr-https-serve-opts, returning handle map or nil.
# local
# !caps: (!io !fs-ro !actors !e)
def acr_http__https_start_impl[U, V, W, X](port: int, handler: Callable[[dict[str, V]], dict[str, W]], cert_der: str, priv_seed: str, opts: dict[str, U] | None) -> dict[str, X] | None:
    lp = net.acr_tcp_listen_opt(port)
    if (lp is None):
        return None
    else:
        lfd = head(lp)
        bound_port = tail(lp)
        rd_tmo = acr_http__opt_i64(opts, sym(":read-timeout-ms"), 15000)
        cfg = {
            sym(":read-timeout-ms"): rd_tmo,
            sym(":write-timeout-ms"): acr_http__opt_i64(opts, sym(":write-timeout-ms"), 15000),
            sym(":max-header-bytes"): acr_http__opt_i64(opts, sym(":max-header-bytes"), 65536),
            sym(":max-body-bytes"): acr_http__opt_i64(opts, sym(":max-body-bytes"), 16777216),
            sym(":max-keep-alive-requests"): acr_http__opt_i64(opts, sym(":max-keep-alive-requests"), 1000),
            sym(":handshake-timeout-ms"): acr_http__opt_i64(opts, sym(":handshake-timeout-ms"), rd_tmo)
        }
        poll_ms = acr_http__opt_i64(opts, sym(":accept-poll-ms"), 200)
        reaper = spawn((lambda : acr_http__https_reaper_loop(cert_der, priv_seed, handler, cfg, self(), {})), None)
        specs = [
            sup.acr_child_spec(
                sym("https-listener"),
                (lambda : acr_http__https_accept_loop_actor(lfd, reaper, poll_ms))
            )
        ]
        sup_pid = sup.start_supervisor_typed_opts(sym("one-for-one"), specs, 100, 60)
        _ready = (
            lambda __xar_msg:
                (
                    sym("timeout")
                    if (__xar_msg is None)
                    else (
                        lambda __xar_m:
                            (
                                (lambda p: sym("ok"))(head(tail(__xar_m)))
                                if ((is_pair(__xar_m) and al_equal(head(__xar_m), sym("sup-ready")) and (is_pair(tail(__xar_m)) and True and (is_pair(tail(tail(__xar_m))) and True and (tail(tail(tail(__xar_m))) is None)))) and (lambda p: al_equal(p, sup_pid))(head(tail(__xar_m))))
                                else None
                            )
                    )(__xar_msg[1])
                )
        )(recv_timeout(5000))
        return acr_http__hrec({
            sym(":lfd"): lfd,
            sym(":port"): bound_port,
            sym(":sup"): sup_pid,
            sym(":reaper"): reaper,
            sym(":acceptors"): 1
        })

# Starts a supervised green-actor HTTPS (TLS 1.3) server on port with handler, Ed25519 cert/seed, and opts.
# Returned server handle works with acr-http-port and acr-http-stop.
# !caps: (!io !fs-ro !actors !e)
def acr_http__acr_https_serve_opts[U, V, W, R](port: int, handler: Callable[[dict[str, V]], dict[str, W]], cert_der: str, priv_seed: str, opts: dict[str, U] | None) -> R:
    srv = (
        sym("server")
        if al_num_eq(0, 1)
        else acr_http__https_start_impl(port, handler, cert_der, priv_seed, opts)
    )
    return srv

# Starts a supervised green-actor HTTPS (TLS 1.3) server on port with default options.
# !caps: (!io !fs-ro !actors !e)
def acr_http__acr_https_serve[V, W, R](port: int, handler: Callable[[dict[str, V]], dict[str, W]], cert_der: str, priv_seed: str) -> R:
    return acr_http__acr_https_serve_opts(port, handler, cert_der, priv_seed, {})

# Starts a supervised HTTPS server dispatching routes via acr-http-router with custom options.
# !caps: (!io !fs-ro !actors !dyn)
def acr_http__acr_https_serve_routes_opts[E, U, R](port: int, routes: list[E], cert_der: str, priv_seed: str, opts: dict[str, U] | None) -> R:
    return acr_http__acr_https_serve_opts(port, acr_http__acr_http_router(routes), cert_der, priv_seed, opts)

# Starts a supervised HTTPS server dispatching routes via acr-http-router with default options.
# !caps: (!io !fs-ro !actors !dyn)
def acr_http__acr_https_serve_routes[E, R](port: int, routes: list[E], cert_der: str, priv_seed: str) -> R:
    return acr_http__acr_https_serve_opts(port, acr_http__acr_http_router(routes), cert_der, priv_seed, {})

# Formats a validated HTTP/1.1 request wire message with sanitized headers, Host, Connection, and Content-Length.
# Suppresses Content-Length when Transfer-Encoding is already supplied.
# local
def acr_http__format_http_request_wire[K, U](host: str, port: int, method: str, req_path: str, headers: dict[K, U] | None, body: str, keep_alive: bool) -> str:
    hdrs = (headers if mapp(headers) else {})
    req_body = (body if stringp(body) else "")
    req_line = (method + " " + req_path + " HTTP/1.1\r\n")
    ft = acr_http__format_headers_tracked(hdrs, map_keys(hdrs), [req_line], None, None, None, None, True, None)
    h1 = al_at(ft, 0)
    has_cl = al_at(ft, 1)
    has_conn = al_at(ft, 2)
    has_te = al_at(ft, 3)
    has_host = al_at(ft, 4)
    h2 = (h1 if al_truthy(has_host) else cons(("Host: " + host + ":" + str(port) + "\r\n"), h1))
    h3 = (
        h2
        if al_truthy(has_conn)
        else cons(("Connection: keep-alive\r\n" if al_truthy(keep_alive) else "Connection: close\r\n"), h2)
    )
    h4 = (
        h3
        if (al_truthy(has_cl) or
            al_truthy(has_te) or
            (al_num_eq(al_len(req_body), 0) and (al_equal(method, "GET") or al_equal(method, "HEAD"))))
        else cons(("Content-Length: " + str(al_len(req_body)) + "\r\n"), h3)
    )
    parts = (cons(req_body, cons("\r\n", h4)) if (al_len(req_body) > 0) else cons("\r\n", h4))
    return bytes_concat(reverse(parts))

# Reads and parses an HTTP/1.1 response from connected socket fd, skipping bounded 1xx interim
# responses (other than 101 Switching Protocols) per RFC 9110/9112 before parsing the final response.
# local
# !caps: !io
def acr_http__read_http_response_loop[V](fd: int, buf: str, method: str, timeout_ms: int, rem_1xx: int) -> tuple[dict[str, V] | None, bool]:
    hr = acr_http__read_header_block(fd, buf, 65536, timeout_ms, 0)
    if (not al_eq(al_at(hr, 0), sym("ok"))):
        return cons(None, None)
    else:
        hdr_block = al_at(hr, 1)
        rest0 = al_at(hr, 2)
        hblen = al_len(hdr_block)
        first_crlf = string_find(hdr_block, "\r\n", 0)
        sline = (al_sub(hdr_block, 0, first_crlf) if (first_crlf >= 0) else hdr_block)
        hdr_start = (al_wrap((first_crlf + 2)) if (first_crlf >= 0) else hblen)
        sl = acr_http__parse_status_line(sline)
        if (not al_eq(al_at(sl, 0), sym("ok"))):
            return cons(None, None)
        else:
            version = al_at(sl, 1)
            status = al_at(sl, 2)
            reason = al_at(sl, 3)
            headers0 = acr_http__parse_headers_loop(hdr_block, hdr_start, hblen, {}, {}, 0, None)
            headers = ({} if (headers0 is None) else headers0)
            has_te = al_bool(("transfer-encoding" in headers))
            te = (headers.get("transfer-encoding") if al_truthy(has_te) else "")
            has_cl = al_bool(("content-length" in headers))
            is_interim = (
                al_bool((status >= 100)) and
                (al_bool((status < 200)) and al_bool((not al_num_eq(status, 101))))
            )
            upgrade = (
                al_bool(al_num_eq(status, 101)) or
                (al_equal(method, "CONNECT") and (al_bool((status >= 200)) and al_bool((status < 300))))
            )
            no_body = (
                upgrade
                if al_truthy(upgrade)
                else (
                    al_equal(method, "HEAD") or
                    (al_bool(al_num_eq(status, 204)) or al_bool(al_num_eq(status, 304)))
                )
            )
            if al_truthy(is_interim):
                if (rem_1xx <= 0):
                    return cons(None, None)
                else:
                    return acr_http__read_http_response_loop(fd, rest0, method, timeout_ms, al_wrap((rem_1xx - 1)))
            elif (headers0 is None):
                return cons(None, None)
            elif al_truthy(no_body):
                return cons(
                    acr_http__hrec({
                        sym(":status"): status,
                        sym(":reason"): reason,
                        sym(":version"): version,
                        sym(":headers"): headers,
                        sym(":body"): ""
                    }),
                    None
                )
            elif (al_truthy(has_te) and al_truthy(has_cl)):
                return cons(None, None)
            else:
                cl = (acr_http__parse_nonneg_int(headers.get("content-length")) if al_truthy(has_cl) else -1)
                br = ((
                    acr_http__read_chunked_loop(fd, rest0, 16777216, timeout_ms, 0, None)
                    if al_equal(acr_http__ascii_lower(acr_http__trim_ows(te)), "chunked")
                    else [sym("err"), "unsupported transfer encoding", ""]
                ) if al_truthy(has_te) else ((
                    acr_http__read_exact_body(fd, rest0, cl, timeout_ms)
                    if ((cl >= 0) and (cl <= 16777216))
                    else [sym("err"), "invalid content length", ""]
                ) if al_truthy(has_cl) else (acr_http__read_until_eof_loop(fd, 16777216, timeout_ms, al_len(rest0), [rest0]) if (al_len(rest0) > 0) else acr_http__read_until_eof_loop(fd, 16777216, timeout_ms, 0, None))))
                if (not al_eq(al_at(br, 0), sym("ok"))):
                    return cons(None, None)
                else:
                    return cons(
                        acr_http__hrec({
                            sym(":status"): status,
                            sym(":reason"): reason,
                            sym(":version"): version,
                            sym(":headers"): headers,
                            sym(":body"): al_at(br, 1)
                        }),
                        (
                            (
                                (
                                    acr_http__should_keep_alive_p(version, headers)
                                    if (not (al_truthy(has_te) and al_equal(version, "HTTP/1.0")))
                                    else None
                                )
                                if al_num_eq(al_len(al_at(br, 2)), 0)
                                else None
                            )
                            if al_truthy((has_te if al_truthy(has_te) else has_cl))
                            else None
                        )
                    )

# Reads and parses an HTTP/1.1 response from connected socket fd, returning response map or nil.
# local
# !caps: !io
def acr_http__read_http_response[V](fd: int, method: str, timeout_ms: int) -> dict[str, V] | None:
    return head(acr_http__read_http_response_loop(fd, "", method, timeout_ms, 16))

# Validates the request target and performs the request for acr-http-request, returning the response or nil.
# local
# !caps: !io
def acr_http__http_request_impl[K, U, V](host: str, port: int, method: str, path: str, headers: dict[K, U] | None, body: str, timeout_ms: int) -> dict[str, V] | None:
    req_path = (path if (stringp(path) and (al_len(path) > 0)) else "/")
    if (not (stringp(method) and
        al_truthy(acr_http__token_range_p(method, 0, al_len(method))) and
        al_truthy(acr_http__wire_atom_p(req_path)) and
        al_truthy(acr_http__wire_atom_p(host)))):
        return None
    else:
        return acr_http__acr_http_send_request(host, port, method, req_path, headers, body, timeout_ms)

# Performs an HTTP/1.1 request to host:port with method, path, headers map, body, and timeout-ms.
# Supports Content-Length and Transfer-Encoding: chunked responses; returns response map or nil
# (a gradual result, like acr_net's compat API, so callers keep using it without a nil check).
# Returns nil without connecting when method is not a token or path/host hold SP, CTL, or DEL bytes,
# so caller-supplied strings can never inject extra header lines or a second pipelined request.
# !caps: !io
def acr_http__acr_http_request[K, U, R](host: str, port: int, method: str, path: str, headers: dict[K, U] | None, body: str, timeout_ms: int) -> R:
    resp = (
        sym("resp")
        if al_num_eq(0, 1)
        else acr_http__http_request_impl(host, port, method, path, headers, body, timeout_ms)
    )
    return resp

# Connects, writes one validated HTTP/1.1 request, and reads the response for acr-http-request.
# local
# !caps: !io
def acr_http__acr_http_send_request[K, U, V](host: str, port: int, method: str, req_path: str, headers: dict[K, U] | None, body: str, timeout_ms: int) -> dict[str, V] | None:
    fd = net.acr_tcp_connect_opt(host, port, timeout_ms)
    if (fd is None):
        return None
    else:
        wire = acr_http__format_http_request_wire(host, port, method, req_path, headers, body, None)
        nw = net.acr_tcp_write_opt(fd, wire, timeout_ms)
        if ((nw is None) or (not al_num_eq(nw, al_len(wire)))):
            net.acr_tcp_close(fd)
            return None
        else:
            resp = acr_http__read_http_response(fd, method, timeout_ms)
            net.acr_tcp_close(fd)
            return resp

# Convenience HTTP/1.1 GET client returning response map or nil on error.
# !caps: !io
def acr_http__acr_http_get[R](host: str, port: int, path: str) -> R:
    return acr_http__acr_http_request(host, port, "GET", path, {}, "", 10000)

# Convenience HTTP/1.1 POST client returning response map or nil on error.
# !caps: !io
def acr_http__acr_http_post[K, U, R](host: str, port: int, path: str, headers: dict[K, U] | None, body: str) -> R:
    return acr_http__acr_http_request(host, port, "POST", path, headers, body, 10000)

# Reads and parses an HTTP/1.1 response over TLS 1.3, skipping bounded 1xx interim responses
# (other than 101 Switching Protocols) per RFC 9110/9112. Returns #('ok resp-map next-buf conn1)
# or #('err nil "" conn1).
# local
# !caps: !io
def acr_http__tls_read_http_response_loop[V](conn: tls.Tlsconnection, buf: str, method: str, timeout_ms: int, rem_1xx: int) -> tuple[str, dict[str, V] | None, str, tls.Tlsconnection]:
    match acr_http__tls_read_header_block(conn, buf, 65536, timeout_ms, 0):
        case AcrHttp__TlsHdrErr(c1, _, _):
            return [sym("err"), None, "", c1]
        case AcrHttp__TlsHdrOk(c1, hdr_block, rest0):
            hblen = al_len(hdr_block)
            first_crlf = string_find(hdr_block, "\r\n", 0)
            sline = (al_sub(hdr_block, 0, first_crlf) if (first_crlf >= 0) else hdr_block)
            hdr_start = (al_wrap((first_crlf + 2)) if (first_crlf >= 0) else hblen)
            sl = acr_http__parse_status_line(sline)
            if (not al_eq(al_at(sl, 0), sym("ok"))):
                return [sym("err"), None, "", c1]
            else:
                version = al_at(sl, 1)
                status = al_at(sl, 2)
                reason = al_at(sl, 3)
                headers0 = acr_http__parse_headers_loop(hdr_block, hdr_start, hblen, {}, {}, 0, None)
                headers = ({} if (headers0 is None) else headers0)
                has_te = al_bool(("transfer-encoding" in headers))
                te = (headers.get("transfer-encoding") if al_truthy(has_te) else "")
                has_cl = al_bool(("content-length" in headers))
                is_interim = (
                    al_bool((status >= 100)) and
                    (al_bool((status < 200)) and al_bool((not al_num_eq(status, 101))))
                )
                no_body = (
                    al_equal(method, "HEAD") or
                    (
                        al_bool(al_num_eq(status, 101)) or
                        (al_bool(al_num_eq(status, 204)) or al_bool(al_num_eq(status, 304)))
                    )
                )
                if al_truthy(is_interim):
                    if (rem_1xx <= 0):
                        return [sym("err"), None, "", c1]
                    else:
                        return acr_http__tls_read_http_response_loop(c1, rest0, method, timeout_ms, al_wrap((rem_1xx - 1)))
                elif al_truthy(no_body):
                    return [
                        sym("ok"),
                        acr_http__hrec({
                            sym(":status"): status,
                            sym(":reason"): reason,
                            sym(":version"): version,
                            sym(":headers"): headers,
                            sym(":body"): ""
                        }),
                        rest0,
                        c1
                    ]
                elif (al_truthy(has_te) and al_truthy(has_cl)):
                    return [sym("err"), None, "", c1]
                elif al_truthy(has_te):
                    if (not al_equal(acr_http__ascii_lower(acr_http__trim_ows(te)), "chunked")):
                        return [sym("err"), None, "", c1]
                    else:
                        match acr_http__tls_read_chunked_loop(c1, rest0, 16777216, timeout_ms, 0, None):
                            case AcrHttp__TlsBufErr(c2, _):
                                return [sym("err"), None, "", c2]
                            case AcrHttp__TlsBufTooLarge(c2, _):
                                return [sym("err"), None, "", c2]
                            case AcrHttp__TlsBufOk(c2, body, rest1):
                                return [
                                    sym("ok"),
                                    acr_http__hrec({
                                        sym(":status"): status,
                                        sym(":reason"): reason,
                                        sym(":version"): version,
                                        sym(":headers"): headers,
                                        sym(":body"): body
                                    }),
                                    rest1,
                                    c2
                                ]
                elif al_truthy(has_cl):
                    cl = acr_http__parse_nonneg_int(headers.get("content-length"))
                    if ((cl < 0) or (cl > 16777216)):
                        return [sym("err"), None, "", c1]
                    else:
                        match acr_http__tls_read_exact_body(c1, rest0, cl, timeout_ms):
                            case AcrHttp__TlsBufErr(c2, _):
                                return [sym("err"), None, "", c2]
                            case AcrHttp__TlsBufTooLarge(c2, _):
                                return [sym("err"), None, "", c2]
                            case AcrHttp__TlsBufOk(c2, body, rest1):
                                return [
                                    sym("ok"),
                                    acr_http__hrec({
                                        sym(":status"): status,
                                        sym(":reason"): reason,
                                        sym(":version"): version,
                                        sym(":headers"): headers,
                                        sym(":body"): body
                                    }),
                                    rest1,
                                    c2
                                ]
                else:
                    br = (
                        acr_http__tls_read_until_eof_loop(c1, 16777216, timeout_ms, al_len(rest0), [rest0])
                        if (al_len(rest0) > 0)
                        else acr_http__tls_read_until_eof_loop(c1, 16777216, timeout_ms, 0, None)
                    )
                    match br:
                        case AcrHttp__TlsBufErr(c2, _):
                            return [sym("err"), None, "", c2]
                        case AcrHttp__TlsBufTooLarge(c2, _):
                            return [sym("err"), None, "", c2]
                        case AcrHttp__TlsBufOk(c2, body, rest1):
                            return [
                                sym("ok"),
                                acr_http__hrec({
                                    sym(":status"): status,
                                    sym(":reason"): reason,
                                    sym(":version"): version,
                                    sym(":headers"): headers,
                                    sym(":body"): body
                                }),
                                rest1,
                                c2
                            ]

# Internal implementation of acr-https-fetch-pinned returning (? (map sym v)).
# local
# !caps: (!io !fs-ro)
def acr_http__https_fetch_pinned_impl[K, U, V](host: str, port: int, method: str, path: str, headers: dict[K, U] | None, body: str, expected_pub: str, timeout_ms: int) -> dict[str, V] | None:
    req_path = (path if (stringp(path) and (al_len(path) > 0)) else "/")
    if (not (stringp(method) and
        al_truthy(acr_http__token_range_p(method, 0, al_len(method))) and
        al_truthy(acr_http__wire_atom_p(req_path)) and
        al_truthy(acr_http__wire_atom_p(host)) and
        al_num_eq(al_len(expected_pub), 32))):
        return None
    else:
        conn = tls.acr_tls_connect_pinned(host, port, expected_pub, timeout_ms)
        if (conn is None):
            return None
        else:
            wire = acr_http__format_http_request_wire(host, port, method, req_path, headers, body, None)
            c2 = tls.acr_tls_write(conn, wire)
            if (c2 is None):
                return None
            else:
                rr = acr_http__tls_read_http_response_loop(c2, "", method, timeout_ms, 16)
                tls.acr_tls_close(al_at(rr, 3))
                if al_eq(al_at(rr, 0), sym("ok")):
                    return al_at(rr, 1)
                else:
                    return None

# Performs a one-shot pinned HTTPS/1.1 request returning the full HTTP response map or nil.
# Pins server identity to the 32-byte Ed25519 public key expected-pub and validates request inputs.
# !caps: (!io !fs-ro)
def acr_http__acr_https_fetch_pinned[K, U, R](host: str, port: int, method: str, path: str, headers: dict[K, U] | None, body: str, expected_pub: str, timeout_ms: int) -> R:
    resp = (
        sym("resp")
        if al_num_eq(0, 1)
        else acr_http__https_fetch_pinned_impl(host, port, method, path, headers, body, expected_pub, timeout_ms)
    )
    return resp

# Opens a persistent pinned TLS 1.3 HTTPS keep-alive session to host:port.
# !caps: (!io !fs-ro)
def acr_http__acr_https_connect_pinned(host: str, port: int, expected_pub: str, timeout_ms: int) -> AcrHttp__HttpsSession | None:
    if (not (al_truthy(acr_http__wire_atom_p(host)) and al_num_eq(al_len(expected_pub), 32))):
        return None
    else:
        conn = tls.acr_tls_connect_pinned(host, port, expected_pub, timeout_ms)
        if (conn is None):
            return None
        else:
            return acr_http__make_httpssession(conn, host, port, "")

# Internal implementation of acr-https-session-request returning (? (pair HttpsSession (map sym v))).
# Always closes the session TLS connection on invalid inputs or framing/read error before returning nil.
# local
# !caps: !io
def acr_http__https_session_request_impl[K, U, V](sess: AcrHttp__HttpsSession, method: str, path: str, headers: dict[K, U] | None, body: str, timeout_ms: int) -> tuple[AcrHttp__HttpsSession, dict[str, V]] | None:
    req_path = (path if (stringp(path) and (al_len(path) > 0)) else "/")
    if (not (stringp(method) and
        al_truthy(acr_http__token_range_p(method, 0, al_len(method))) and
        al_truthy(acr_http__wire_atom_p(req_path)))):
        tls.acr_tls_close(acr_http__httpssession_conn(sess))
        return None
    else:
        conn = acr_http__httpssession_conn(sess)
        host = acr_http__httpssession_host(sess)
        port = acr_http__httpssession_port(sess)
        buf = acr_http__httpssession_buf(sess)
        wire = acr_http__format_http_request_wire(host, port, method, req_path, headers, body, True)
        c2 = tls.acr_tls_write(conn, wire)
        if (c2 is None):
            return None
        else:
            rr = acr_http__tls_read_http_response_loop(c2, buf, method, timeout_ms, 16)
            resp = al_at(rr, 1)
            if (al_eq(al_at(rr, 0), sym("ok")) and (not (resp is None))):
                return cons(acr_http__make_httpssession(al_at(rr, 3), host, port, al_at(rr, 2)), resp)
            else:
                tls.acr_tls_close(al_at(rr, 3))
                return None

# Sends one HTTP/1.1 keep-alive request on an open pinned HttpsSession.
# Returns (cons updated-session response-map) on success, or nil on error (closing the session socket).
# !caps: !io
def acr_http__acr_https_session_request[K, U, R](sess: AcrHttp__HttpsSession, method: str, path: str, headers: dict[K, U] | None, body: str, timeout_ms: int) -> R:
    res = (
        sym("res")
        if al_num_eq(0, 1)
        else acr_http__https_session_request_impl(sess, method, path, headers, body, timeout_ms)
    )
    return res

# Cleanly closes a persistent pinned HttpsSession with authenticated TLS 1.3 close_notify.
# !caps: !io
def acr_http__acr_https_session_close(sess: AcrHttp__HttpsSession) -> bool:
    return tls.acr_tls_close(acr_http__httpssession_conn(sess))

# Starts a supervised HTTP/1.1 server with 1..16 listeners on the same bind address.
# !caps: (!io !actors !e)
def acr_http__acr_http_serve_multi[U, V, W, R](port: int, handler: Callable[[dict[str, V]], dict[str, W]], n_acceptors: int, opts: dict[str, U] | None) -> R:
    srv = (
        sym("server")
        if al_num_eq(0, 1)
        else acr_http__http_start_impl(port, handler, opts, (1 if (n_acceptors < 1) else (16 if (n_acceptors > 16) else n_acceptors)), True)
    )
    return srv

# Each origin has a bounded list of truly idle sockets with monotonic expiries.
type AcrHttp__HttpPoolIdle = dict[str, list[tuple[int, int]]]

# Closes expired entries without probing TCP or waiting for network activity.
# local
# !caps: !io
def acr_http__pool_expire_entries(entries: list[tuple[int, int]], now: int, stop: bool) -> list[tuple[int, int]]:
    if (entries is None):
        return None
    elif (al_truthy(stop) or (tail(head(entries)) <= now)):
        net.acr_tcp_close(head(head(entries)))
        return acr_http__pool_expire_entries(tail(entries), now, stop)
    else:
        return cons(head(entries), acr_http__pool_expire_entries(tail(entries), now, stop))

# Unclaimed checkouts are retained until reconciliation, release, or sweep expiry.
# Each pending entry stores #(fd deadline claim-nonce) keyed by caller PID.
type AcrHttp__HttpPoolPending = dict[Pid[AcrHttp__HttpPoolReply], tuple[int, int, int]]

# Sweeps unclaimed checkouts 30 s after their deadline so queued claims have time to land.
# Checkout reconciliation, explicit release and graceful stop still close immediately.
# local
# !caps: !io
def acr_http__pool_expire_pending(pending: AcrHttp__HttpPoolPending, keys: list[Pid[AcrHttp__HttpPoolReply]], now: int, stop: bool) -> AcrHttp__HttpPoolPending:
    if (keys is None):
        return pending
    else:
        entry = pending.get(head(keys))
        if (al_truthy(stop) or (al_wrap((al_at(entry, 1) + 30000000000)) <= now)):
            net.acr_tcp_close(al_at(entry, 0))
            return acr_http__pool_expire_pending(map_del(pending, head(keys)), tail(keys), now, stop)
        else:
            return acr_http__pool_expire_pending(pending, tail(keys), now, stop)

# Counts sockets rather than origins for the public idle statistic.
# local
def acr_http__pool_idle_count(idle: AcrHttp__HttpPoolIdle, keys: list[str]) -> int:
    if (keys is None):
        return 0
    else:
        return al_wrap((al_len(idle.get(head(keys))) + acr_http__pool_idle_count(idle, tail(keys))))

# Releases expired sockets during a sweep, or all sockets on graceful stop.
# local
# !caps: !io
def acr_http__pool_expire_idle(idle: AcrHttp__HttpPoolIdle, keys: list[str], now_ns: int, stop: bool) -> AcrHttp__HttpPoolIdle:
    if (keys is None):
        return idle
    else:
        key = head(keys)
        entries = acr_http__pool_expire_entries(idle.get(key), now_ns, stop)
        return acr_http__pool_expire_idle((map_del(idle, key) if (entries is None) else map_put(idle, key, entries)), tail(keys), now_ns, stop)

# Reports write completion separately so stale-cache failures are not counted as hits.
# local
# !caps: !io
def acr_http__pool_exchange(fd: int, wire: str, method: str, timeout_ms: int) -> tuple[dict[str, AcrHttp__HttpResponseValue] | None, bool, bool]:
    nw = net.acr_tcp_write_opt(fd, wire, timeout_ms)
    if ((not (nw is None)) and al_num_eq(nw, al_len(wire))):
        result = (
            sym("response")
            if al_num_eq(0, 1)
            else acr_http__read_http_response_loop(fd, "", method, timeout_ms, 16)
        )
        return [head(result), tail(result), True]
    else:
        return [None, None, None]

# Pops the first non-expired idle socket for an origin, closing any expired entries found.
# local
# !caps: !io
def acr_http__pool_pop_live(entries: list[tuple[int, int]], now: int) -> tuple[int | None, list[tuple[int, int]]]:
    if (entries is None):
        return cons(None, None)
    elif (tail(head(entries)) <= now):
        net.acr_tcp_close(head(head(entries)))
        return acr_http__pool_pop_live(tail(entries), now)
    else:
        return cons(head(head(entries)), tail(entries))

# Only manages idle ownership and statistics; no connect/read/write can stall other callers.
# Full map sweeps run on idle timeout, every 64 messages, or on stats/stop; checkout and
# full-origin checkin still enforce exact per-entry expiry and pending reconciliation immediately.
# local
# !caps: (!io !actors)
def acr_http__pool_actor_loop(limit: int, idle_ns: int, old_idle: AcrHttp__HttpPoolIdle, old_pending: AcrHttp__HttpPoolPending, hits: int, misses: int, sweep_cnt: int, seq: int) -> str:
    got = recv_timeout(1000)
    now = net.acr_monotonic_ns()
    sweep_due = (al_bool((got is None)) or al_bool((sweep_cnt >= 63)))
    next_sweep = (0 if al_truthy(sweep_due) else al_wrap((sweep_cnt + 1)))
    idle = (
        acr_http__pool_expire_idle(old_idle, map_keys(old_idle), now, None)
        if (al_truthy(sweep_due) and (al_len(old_idle) > 0))
        else old_idle
    )
    pending = (
        acr_http__pool_expire_pending(old_pending, map_keys(old_pending), now, None)
        if (al_truthy(sweep_due) and (al_len(old_pending) > 0))
        else old_pending
    )
    match (None if (got is None) else tail(got)):
        case AcrHttp__HttpPoolCheckout(reply_to, nonce, key, deadline):
            entries = al_map_get_or(idle, key, None)
            popped = (
                cons(None, entries)
                if ((entries is None) or (now >= deadline))
                else acr_http__pool_pop_live(entries, now)
            )
            cached = head(popped)
            rem_entries = tail(popped)
            rest = (idle if (entries is None) else (map_del(idle, key) if (rem_entries is None) else (idle if ((cached is None) and (now >= deadline)) else map_put(idle, key, rem_entries))))
            prev_pend = al_map_get_or(pending, reply_to, None)
            pending1 = (
                pending
                if (prev_pend is None)
                else (net.acr_tcp_close(al_at(prev_pend, 0)), map_del(pending, reply_to))[-1]
            )
            next_seq = (seq if (cached is None) else al_wrap((seq + 1)))
            next_pending = (pending1 if (cached is None) else map_put(pending1, reply_to, [cached, deadline, next_seq]))
            send(
                reply_to,
                AcrHttp__HttpPoolSocket(self(), nonce, (0 if (cached is None) else next_seq), cached)
            )
            return acr_http__pool_actor_loop(limit, idle_ns, rest, next_pending, hits, misses, next_sweep, next_seq)
        case AcrHttp__HttpPoolClaim(reply_to, claim_nonce):
            cur = al_map_get_or(pending, reply_to, None)
            return acr_http__pool_actor_loop(limit, idle_ns, idle, (
                map_del(pending, reply_to)
                if ((not (cur is None)) and al_num_eq(al_at(cur, 2), claim_nonce))
                else pending
            ), hits, misses, next_sweep, seq)
        case AcrHttp__HttpPoolRelease(reply_to, claim_nonce):
            cur = al_map_get_or(pending, reply_to, None)
            if ((not (cur is None)) and al_num_eq(al_at(cur, 2), claim_nonce)):
                net.acr_tcp_close(al_at(cur, 0))
                return acr_http__pool_actor_loop(limit, idle_ns, idle, map_del(pending, reply_to), hits, misses, next_sweep, seq)
            else:
                return acr_http__pool_actor_loop(limit, idle_ns, idle, pending, hits, misses, next_sweep, seq)
        case AcrHttp__HttpPoolCheckin(reply_to, nonce, key, fd, hit, miss):
            entries = al_map_get_or(idle, key, None)
            live = (
                acr_http__pool_expire_entries(entries, now, None)
                if ((not (fd is None)) and (idle_ns > 0) and (al_len(entries) >= limit))
                else entries
            )
            retain = (al_bool((not (fd is None))) and (al_bool((idle_ns > 0)) and al_bool((al_len(live) < limit))))
            next_idle = (map_put(idle, key, cons(cons(fd, al_wrap((now + idle_ns))), live)) if al_truthy(retain) else (map_del(idle, key) if ((not (entries is None)) and (live is None)) else (map_put(idle, key, live) if ((not (entries is None)) and (al_len(live) < al_len(entries))) else idle)))
            if ((not (fd is None)) and (not al_truthy(retain))):
                net.acr_tcp_close(fd)
            send(reply_to, AcrHttp__HttpPoolReturned(self(), nonce))
            return acr_http__pool_actor_loop(limit, idle_ns, next_idle, pending, (al_wrap((hits + 1)) if al_truthy(hit) else hits), (al_wrap((misses + 1)) if al_truthy(miss) else misses), next_sweep, seq)
        case AcrHttp__HttpPoolStats(reply_to, nonce):
            s_idle = (
                acr_http__pool_expire_idle(idle, map_keys(idle), now, None)
                if ((not al_truthy(sweep_due)) and (al_len(idle) > 0))
                else idle
            )
            s_pending = (
                acr_http__pool_expire_pending(pending, map_keys(pending), now, None)
                if ((not al_truthy(sweep_due)) and (al_len(pending) > 0))
                else pending
            )
            send(
                reply_to,
                AcrHttp__HttpPoolCounts(
                    self(),
                    nonce,
                    {
                        sym("hits"): hits,
                        sym("misses"): misses,
                        sym("idle"): acr_http__pool_idle_count(s_idle, map_keys(s_idle))
                    }
                )
            )
            return acr_http__pool_actor_loop(limit, idle_ns, s_idle, s_pending, hits, misses, 0, seq)
        case AcrHttp__HttpPoolStop(reply_to, nonce):
            acr_http__pool_expire_idle(idle, map_keys(idle), now, True)
            acr_http__pool_expire_pending(pending, map_keys(pending), now, True)
            send(reply_to, AcrHttp__HttpPoolStopped(self(), nonce))
            return sym("stopped")
        case _:
            return acr_http__pool_actor_loop(limit, idle_ns, idle, pending, hits, misses, next_sweep, seq)

# Rejects caller-controlled framing and connection headers, including case aliases and lists.
# local
def acr_http__pool_headers_safe_p[K, U](headers: dict[K, U], keys: list[K]) -> bool:
    if (keys is None):
        return True
    else:
        name = acr_http__ascii_lower(acr_http__trim_ows(str(head(keys))))
        return (
            acr_http__pool_headers_safe_p(headers, tail(keys))
            if (not (al_equal(name, "transfer-encoding") or
                al_equal(name, "content-length") or
                al_equal(name, "connection")))
            else None
        )

# Runs caller-owned I/O and retries a failed cached exchange once, only for GET/HEAD/OPTIONS.
# local
# !caps: (!io !actors)
def acr_http__pool_caller_exchange(pool: Pid[AcrHttp__HttpPoolCmd], key: str, cached: int | None, host: str, port: int, method: str, wire: str, timeout_ms: int) -> dict[str, AcrHttp__HttpResponseValue] | None:
    clean = (al_bool((not (cached is None))) and al_bool((net.acr_tcp_read_opt(cached, 1, 0) is None)))
    fd = (
        cached
        if al_truthy(clean)
        else ((net.acr_tcp_close(cached) if (not (cached is None)) else None), net.acr_tcp_connect_opt(host, port, timeout_ms))[-1]
    )
    first = ([None, None, None] if (fd is None) else acr_http__pool_exchange(fd, wire, method, timeout_ms))
    retry = (
        (
            (al_bool((not al_truthy(al_at(first, 2)))) or al_bool((al_at(first, 0) is None))) and
            (al_equal(method, "GET") or (al_equal(method, "HEAD") or al_equal(method, "OPTIONS")))
        )
        if al_truthy(clean)
        else None
    )
    fresh = (
        ((net.acr_tcp_close(fd) if (not (fd is None)) else None), net.acr_tcp_connect_opt(host, port, timeout_ms))[-1]
        if al_truthy(retry)
        else fd
    )
    result = (
        (
            [None, None, None]
            if (fresh is None)
            else acr_http__pool_exchange(fresh, wire, method, timeout_ms)
        )
        if al_truthy(retry)
        else first
    )
    retain = (al_at(result, 1) if (not (fresh is None)) else None)
    hit = (
        (al_bool((not (al_at(first, 0) is None))) if al_truthy(al_at(first, 2)) else None)
        if al_truthy(clean)
        else None
    )
    if ((not (fresh is None)) and (not al_truthy(retain))):
        net.acr_tcp_close(fresh)
    nonce = net.acr_monotonic_ns()
    send(
        pool,
        AcrHttp__HttpPoolCheckin(
            self(),
            nonce,
            key,
            (fresh if al_truthy(retain) else None),
            hit,
            (True if (not al_truthy(clean)) else retry)
        )
    )
    __xar_msg = recv_timeout(2000)  # recv-match
    if __xar_msg is None:
        if (al_truthy(retain) and (not (fresh is None))):
            net.acr_tcp_close(fresh)
        None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrHttp__HttpPoolReturned(from_, tag) if (al_equal(from_, pool) and al_num_eq(tag, nonce)):
                True
    return al_at(result, 0)

# Starts a bounded per-origin idle pool; caller actors perform exchanges concurrently.
# !caps: (!io !actors)
def acr_http__acr_http_pool_start(max_idle_per_host: int, idle_timeout_ms: int) -> Pid[AcrHttp__HttpPoolCmd]:
    idle_ms = (0 if ((max_idle_per_host <= 0) or (idle_timeout_ms < 0)) else (86400000 if (idle_timeout_ms > 86400000) else idle_timeout_ms))
    return spawn(
        (lambda : acr_http__pool_actor_loop(max_idle_per_host, al_wrap((idle_ms * 1000000)), {}, {}, 0, 0, 0, 0)),
        None
    )

# Validates framing, checks out an idle socket, then performs TCP I/O in the caller.
# local
# !caps: (!io !actors)
def acr_http__pool_request_impl[K, U](pool: Pid[AcrHttp__HttpPoolCmd], host: str, port: int, method: str, path: str, headers: dict[K, U] | None, body: str, timeout_ms: int) -> dict[str, AcrHttp__HttpResponseValue] | None:
    req_path = (path if (al_len(path) > 0) else "/")
    if (not (al_truthy(acr_http__token_range_p(method, 0, al_len(method))) and
        al_truthy(acr_http__wire_atom_p(req_path)) and
        al_truthy(acr_http__wire_atom_p(host)) and
        ((headers is None) or al_truthy(acr_http__pool_headers_safe_p(headers, map_keys(headers)))))):
        return None
    else:
        wire = acr_http__format_http_request_wire(host, port, method, req_path, headers, body, True)
        nonce = net.acr_monotonic_ns()
        key = (host + ":" + str(port))
        io_ms = (15000 if (timeout_ms < 0) else (86400000 if (timeout_ms > 86400000) else timeout_ms))
        deadline = al_wrap((nonce + 2000000000))
        send(pool, AcrHttp__HttpPoolCheckout(self(), nonce, key, deadline))
        __xar_msg = recv_timeout(2000)  # recv-match
        if __xar_msg is None:
            return None
        else:
            __xar_m = __xar_msg[1]
            match __xar_m:
                case AcrHttp__HttpPoolSocket(from_, tag, claim_nonce, fd) if (al_equal(from_, pool) and al_num_eq(tag, nonce)):
                    if (net.acr_monotonic_ns() >= al_wrap((deadline - 50000000))):
                        if (not (fd is None)):
                            send(pool, AcrHttp__HttpPoolRelease(self(), claim_nonce))
                        return None
                    else:
                        if (not (fd is None)):
                            send(pool, AcrHttp__HttpPoolClaim(self(), claim_nonce))
                        return acr_http__pool_caller_exchange(pool, key, fd, host, port, method, wire, io_ms)

# Returns the response or nil; rejects caller Transfer-Encoding, Content-Length and Connection headers.
# !caps: (!io !actors)
def acr_http__acr_http_pool_request[K, U, R](pool: Pid[AcrHttp__HttpPoolCmd], host: str, port: int, method: str, path: str, headers: dict[K, U] | None, body: str, timeout_ms: int) -> R:
    response = (
        sym("response")
        if al_num_eq(0, 1)
        else acr_http__pool_request_impl(pool, host, port, method, path, headers, body, timeout_ms)
    )
    return response

# Returns counts of reused, newly opened, and currently cached sockets.
# !caps: (!io !actors)
def acr_http__acr_http_pool_stats(pool: Pid[AcrHttp__HttpPoolCmd]) -> dict[str, int]:
    nonce = sys_time_ns()
    send(pool, AcrHttp__HttpPoolStats(self(), nonce))
    __xar_msg = recv_timeout(2000)  # recv-match
    if __xar_msg is None:
        return {sym("hits"): 0, sym("misses"): 0, sym("idle"): 0}
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrHttp__HttpPoolCounts(from_, tag, counts) if (al_equal(from_, pool) and al_num_eq(tag, nonce)):
                return counts

# Stops the pool, releasing idle sockets before acknowledging completion.
# !caps: (!io !actors)
def acr_http__acr_http_pool_stop(pool: Pid[AcrHttp__HttpPoolCmd]) -> bool:
    nonce = sys_time_ns()
    send(pool, AcrHttp__HttpPoolStop(self(), nonce))
    __xar_msg = recv_timeout(2000)  # recv-match
    if __xar_msg is None:
        return None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrHttp__HttpPoolStopped(from_, tag) if (al_equal(from_, pool) and al_num_eq(tag, nonce)):
                return True

