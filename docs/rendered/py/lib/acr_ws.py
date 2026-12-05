# [Alien pure view (python) | 151 fns, 21 structs | 73 effectful]
# effects: spawn=9
from __future__ import annotations
from dataclasses import dataclass
from typing import Annotated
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
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_ws

# export: wsconn, wsmessage, wsserver, wsopts, make-wsopts, wsopts-max-frame-bytes, wsopts-read-timeout-ms, wsopts-write-timeout-ms, wsopts-accept-poll-ms, wsmessage-kind, wsmessage-data, wsmessage-code, wsconn-path, wsconn-headers, wsconn-is-client, wsconn-max-frame-bytes, acr-ws-sha1, acr-ws-base64-encode, acr-ws-accept-key, acr-ws-rand-bytes, acr-ws-default-opts, acr-ws-upgrade, acr-ws-serve-opts, acr-ws-serve, acr-ws-port, acr-ws-stop, acr-ws-connect-opts, acr-ws-connect, acr-ws-send-text, acr-ws-send-binary, acr-ws-send-fragment, acr-ws-ping, acr-ws-recv, acr-ws-recv-timeout, acr-ws-close, acr-wss-serve, acr-wss-serve-opts, acr-wss-connect-pinned, acr-wss-connect-ca

import acr_net as net

import acr_supervisor as sup

import acr_tls as tls

# Configuration options for WebSocket servers, upgrades, and clients.
# max-frame-bytes caps both single frames and reassembled fragmented messages (default 4 MiB).
@dataclass(frozen=True)
class AcrWs__WsOpts:
    max_frame_bytes: int
    read_timeout_ms: int
    write_timeout_ms: int
    accept_poll_ms: int

# Full-duplex-safe actor-native WebSocket connection handle.
# Dedicated writer and reader actors serialize concurrent sends and buffered reads across green actors.
@dataclass(frozen=True)
class AcrWs__WsConn:
    fd: int
    is_client: bool
    max_frame_bytes: int
    timeout_ms: int
    writer: Pid[AcrWs__WsWriterCmd]
    reader: Pid[AcrWs__WsReaderCmd]
    path: str
    headers: dict[str, str]

# Decoded WebSocket message returned by acr-ws-recv / acr-ws-recv-timeout.
# kind is one of 'text, 'binary, 'pong, 'close, or 'error; code is status code (0 for data/pong).
@dataclass(frozen=True)
class AcrWs__WsMessage:
    kind: str
    data: str
    code: int

# Running supervised WebSocket server handle.
@dataclass(frozen=True)
class AcrWs__WsServer:
    lfd: int
    port: int
    sup: Pid[AcrWs__WsSupCmd]
    reaper: Pid[AcrWs__WsReaperMsg]

# Control messages accepted by a lib/acr_supervisor.aln supervisor handle.
type AcrWs__WsSupCmd = sup.Supctl

# Notices a supervisor sends back to a reply-to handle, for example (list 'sup-stopped supervisor).
type AcrWs__WsSupNotice = sup.Supnotice

# Replies an actor owning a WsConn receives from the connection's dedicated writer and reader actors.
type AcrWs__WsConnReply = AcrWs__WsWriterReply | AcrWs__WsReaderReply

# Messages sent to a connection's dedicated writer actor.
@dataclass(frozen=True)
class AcrWs__WsWriteFrame:
    reply_to: Pid[AcrWs__WsWriterReply]
    opcode: int
    fin: bool
    payload: str

@dataclass(frozen=True)
class AcrWs__WsWriteClose:
    reply_to: Pid[AcrWs__WsWriterReply]
    code: int
    reason: str
    shutdown_fd: bool

@dataclass(frozen=True)
class AcrWs__WsWriterStop:
    reply_to: Pid[AcrWs__WsWriterReply]

@dataclass(frozen=True)
class AcrWs__WsWriteKeyUpdate:
    pass

AcrWs__WsWriterCmd = AcrWs__WsWriteFrame | AcrWs__WsWriteClose | AcrWs__WsWriterStop | AcrWs__WsWriteKeyUpdate

# Reply from writer actor confirming whether the frame/close completed, tagged with writer pid.
@dataclass(frozen=True)
class AcrWs__WsWriteAck:
    from_: Pid[AcrWs__WsWriterCmd]
    ok: bool
    already_closed: bool

AcrWs__WsWriterReply = AcrWs__WsWriteAck

# Messages sent to a connection's dedicated reader actor.
# WsReaderPumpData / WsReaderPumpEof carry decrypted plaintext from a WSS connection's TLS pump.
@dataclass(frozen=True)
class AcrWs__WsReadMsg:
    reply_to: Pid[AcrWs__WsReaderReply]
    timeout_ms: int

@dataclass(frozen=True)
class AcrWs__WsReaderDrainClose:
    reply_to: Pid[AcrWs__WsReaderReply]
    timeout_ms: int

@dataclass(frozen=True)
class AcrWs__WsReaderStop:
    reply_to: Pid[AcrWs__WsReaderReply]

@dataclass(frozen=True)
class AcrWs__WsReaderPumpData:
    chunk: str

@dataclass(frozen=True)
class AcrWs__WsReaderPumpEof:
    pass

AcrWs__WsReaderCmd = AcrWs__WsReadMsg | AcrWs__WsReaderDrainClose | AcrWs__WsReaderStop | AcrWs__WsReaderPumpData | AcrWs__WsReaderPumpEof

# Reply from reader actor carrying decoded message or nil on timeout/EOF, tagged with reader pid.
# Callers drain stale answers and kill a reader that misses its deadline, so tags never go stale.
@dataclass(frozen=True)
class AcrWs__WsReadAns:
    from_: Pid[AcrWs__WsReaderCmd]
    msg: AcrWs__WsMessage | None

AcrWs__WsReaderReply = AcrWs__WsReadAns

# Internal messages handled by the WebSocket server connection reaper actor.
@dataclass(frozen=True)
class AcrWs__WsReaperAccept:
    cfd: int

@dataclass(frozen=True)
class AcrWs__WsReaperTrack:
    cpid: Pid[AcrWs__WsConnReply]
    writer: Pid[AcrWs__WsWriterCmd]
    reader: Pid[AcrWs__WsReaderCmd]

@dataclass(frozen=True)
class AcrWs__WsReaperClosed:
    cpid: Pid[AcrWs__WsConnReply]

@dataclass(frozen=True)
class AcrWs__WsReaperStop:
    reply_to: Pid[AcrWs__WsReaperReply]

AcrWs__WsReaperMsg = AcrWs__WsReaperAccept | AcrWs__WsReaperTrack | AcrWs__WsReaperClosed | AcrWs__WsReaperStop

# Reply from the reaper actor confirming shutdown, tagged with the reaper pid.
@dataclass(frozen=True)
class AcrWs__WsReaperStopped:
    from_: Pid[AcrWs__WsReaperMsg]

AcrWs__WsReaperReply = AcrWs__WsReaperStopped

# Tracked resource record for one active server connection actor.
@dataclass(frozen=True)
class AcrWs__WsConnTrack:
    cfd: int
    writer: Pid[AcrWs__WsWriterCmd] | None
    reader: Pid[AcrWs__WsReaderCmd] | None

# Actors the reaper killed and still owes a 'down notice, kept one map per protocol so every
# tracked handle keeps its own invariant message type.
@dataclass(frozen=True)
class AcrWs__WsPendingDowns:
    conns: dict[Pid[AcrWs__WsConnReply], bool]
    writers: dict[Pid[AcrWs__WsWriterCmd], bool]
    readers: dict[Pid[AcrWs__WsReaderCmd], bool]

# Result of reading one raw WebSocket frame from the buffered TCP stream.
@dataclass(frozen=True)
class AcrWs__WsFrameOk:
    fin: bool
    rsv: int
    opcode: int
    masked: bool
    payload: str
    next_buf: str

@dataclass(frozen=True)
class AcrWs__WsFrameProtoErr:
    code: int
    detail: str
    next_buf: str

@dataclass(frozen=True)
class AcrWs__WsFrameTimeout:
    pass

@dataclass(frozen=True)
class AcrWs__WsFrameEof:
    pass

AcrWs__WsFrameRes = AcrWs__WsFrameOk | AcrWs__WsFrameProtoErr | AcrWs__WsFrameTimeout | AcrWs__WsFrameEof

# Result of reading an HTTP Upgrade header block from a socket.
@dataclass(frozen=True)
class AcrWs__WsHdrOk:
    block: str
    rest: str

@dataclass(frozen=True)
class AcrWs__WsHdrErr:
    tag: str
    detail: str

AcrWs__WsHdrReadRes = AcrWs__WsHdrOk | AcrWs__WsHdrErr

# Result of reading exact byte count from buffered TCP stream.
@dataclass(frozen=True)
class AcrWs__WsExactOk:
    data: str
    rest: str

@dataclass(frozen=True)
class AcrWs__WsExactTimeout:
    pass

@dataclass(frozen=True)
class AcrWs__WsExactErr:
    pass

AcrWs__WsExactRes = AcrWs__WsExactOk | AcrWs__WsExactTimeout | AcrWs__WsExactErr

# Outcome of one ws-read-message-loop invocation: decoded message, leftover buf, and terminal flag.
@dataclass(frozen=True)
class AcrWs__WsReadStep:
    msg: AcrWs__WsMessage | None
    next_buf: str
    terminal: bool

# Mask a fixnum to unsigned 32 bits.
# local
def acr_ws__u32(x: int) -> int:
    return (x & 4294967295)

# Add two 32-bit words modulo 2^32.
# local
def acr_ws__u32_plus_(a: int, b: int) -> int:
    return (al_wrap((a + b)) & 4294967295)

# Overflow-safe 32-bit left rotation by n (1 <= n <= 31) within 61-bit signed fixnums.
# local
def acr_ws__u32_rotl(v: int, n: int) -> int:
    v32 = (v & 4294967295)
    rshift = al_wrap((32 - n))
    lo_mask = al_wrap((al_wrap((1 << (rshift & 63))) - 1))
    return (al_wrap(((v32 & lo_mask) << (n & 63))) | (v32 >> (rshift & 63)))

# Encode an unsigned 32-bit word as 4 big-endian bytes.
# local
def acr_ws__bytes_u32_be(v: int) -> str:
    return (bytes_byte(((v >> 24) & 255)) + bytes_byte(((v >> 16) & 255)) + bytes_byte(((v >> 8) & 255)) + bytes_byte((v & 255)))

# Encode an unsigned 16-bit word as 2 big-endian bytes.
# local
def acr_ws__bytes_u16_be(v: int) -> str:
    return (bytes_byte(((v >> 8) & 255)) + bytes_byte((v & 255)))

# Read an unsigned 16-bit big-endian integer from s at byte offset i.
# local
def acr_ws__u16_be_at(s: str, i: int) -> int:
    return (al_wrap((al_at(s, i) << 8)) | al_at(s, al_wrap((i + 1))))

# Read an unsigned 32-bit big-endian integer from s at byte offset i.
# local
def acr_ws__u32_be_at(s: str, i: int) -> int:
    return (al_wrap((acr_ws__u16_be_at(s, i) << 16)) | acr_ws__u16_be_at(s, al_wrap((i + 2))))

# Build n zero bytes tail-recursively.
# local
def acr_ws__zero_bytes_loop(n: int, acc: list[str]) -> str:
    if (n <= 0):
        return bytes_concat(acc)
    elif (n >= 8):
        return acr_ws__zero_bytes_loop(al_wrap((n - 8)), cons(bytes_u64(0), acc))
    else:
        return acr_ws__zero_bytes_loop(0, cons(al_sub(bytes_u64(0), 0, n), acc))

# Return a string of n zero bytes.
# local
def acr_ws__zero_bytes(n: int) -> str:
    return acr_ws__zero_bytes_loop(n, None)

# Pad message according to RFC 3174 Section 4 (0x80, zero pad to 56 mod 64, 64-bit BE bit length).
# local
def acr_ws__sha1_pad(msg: str) -> str:
    ml = al_len(msg)
    ml_bits = (ml * 8)
    rem = (al_wrap((ml + 1)) % 64)
    zeros_needed = (al_wrap((56 - rem)) if (rem <= 56) else al_wrap((120 - rem)))
    hi_bits = al_int(al_div(ml_bits, 4294967296))
    lo_bits = al_int((ml_bits % 4294967296))
    return (msg + bytes_byte(128) + acr_ws__zero_bytes(zeros_needed) + acr_ws__bytes_u32_be(hi_bits) + acr_ws__bytes_u32_be(lo_bits))

# Fill the 80-word SHA-1 message schedule in-place on a uniquely owned 80-limb !i64-vec.
# local
def acr_ws__sha1_schedule(msg: str, off: int, t_idx: int, w: Annotated[list[int], 80]) -> Annotated[list[int], 80]:
    if (t_idx >= 80):
        return w
    else:
        word = (
            acr_ws__u32_be_at(msg, al_wrap((off + al_wrap((t_idx * 4)))))
            if (t_idx < 16)
            else acr_ws__u32_rotl(((al_vec_ref(w, al_wrap((t_idx - 3))) ^ al_vec_ref(w, al_wrap((t_idx - 8)))) ^ (al_vec_ref(w, al_wrap((t_idx - 14))) ^ al_vec_ref(w, al_wrap((t_idx - 16))))), 1)
        )
        w1: Annotated[list[int], 80] = i64_vec_set(w, t_idx, word)
        return acr_ws__sha1_schedule(msg, off, al_wrap((t_idx + 1)), w1)

# Run the 80 SHA-1 compression rounds on one 64-byte block and return updated (tuple h0..h4).
# local
def acr_ws__sha1_rounds(w: Annotated[list[int], 80], t_idx: int, a: int, b: int, c: int, d: int, e: int, h0: int, h1: int, h2: int, h3: int, h4: int) -> tuple[int, int, int, int, int]:
    if (t_idx >= 80):
        return [
            acr_ws__u32_plus_(h0, a),
            acr_ws__u32_plus_(h1, b),
            acr_ws__u32_plus_(h2, c),
            acr_ws__u32_plus_(h3, d),
            acr_ws__u32_plus_(h4, e)
        ]
    else:
        nb = (b ^ 4294967295)
        f = (((b & c) | (nb & d)) if (t_idx < 20) else (((b ^ c) ^ d) if (t_idx < 40) else ((((b & c) | (b & d)) | (c & d)) if (t_idx < 60) else ((b ^ c) ^ d))))
        k = (1518500249 if (t_idx < 20) else (1859775393 if (t_idx < 40) else (2400959708 if (t_idx < 60) else 3395469782)))
        temp = acr_ws__u32_plus_(acr_ws__u32_plus_(acr_ws__u32_plus_(acr_ws__u32_rotl(a, 5), f), acr_ws__u32_plus_(e, k)), al_vec_ref(w, t_idx))
        return acr_ws__sha1_rounds(w, al_wrap((t_idx + 1)), temp, a, acr_ws__u32_rotl(b, 30), c, d, h0, h1, h2, h3, h4)

# Process all 64-byte blocks of padded message and emit the 20-byte big-endian digest.
# local
def acr_ws__sha1_blocks(padded: str, off: int, n: int, h0: int, h1: int, h2: int, h3: int, h4: int) -> str:
    if (off >= n):
        return (acr_ws__bytes_u32_be(h0) + acr_ws__bytes_u32_be(h1) + acr_ws__bytes_u32_be(h2) + acr_ws__bytes_u32_be(h3) + acr_ws__bytes_u32_be(h4))
    else:
        w = acr_ws__sha1_schedule(padded, off, 0, ([0] * 80))
        nh = acr_ws__sha1_rounds(w, 0, h0, h1, h2, h3, h4, h0, h1, h2, h3, h4)
        return acr_ws__sha1_blocks(padded, al_wrap((off + 64)), n, al_at(nh, 0), al_at(nh, 1), al_at(nh, 2), al_at(nh, 3), al_at(nh, 4))

# Compute the raw 20-byte SHA-1 digest of msg (RFC 3174).
def acr_ws__acr_ws_sha1(msg: str) -> str:
    padded = acr_ws__sha1_pad(msg)
    return acr_ws__sha1_blocks(padded, 0, al_len(padded), 1732584193, 4023233417, 2562383102, 271733878, 3285377520)

# Map a 6-bit index 0..63 to its RFC 4648 standard Base64 character byte.
# local
def acr_ws__b64_char_byte(idx: int) -> str:
    return bytes_byte((al_wrap((65 + idx)) if (idx < 26) else (al_wrap((71 + idx)) if (idx < 52) else (al_wrap((idx - 4)) if (idx < 62) else (43 if al_num_eq(idx, 62) else 47)))))

# Encode 3-byte triplets from data[i..n) into reversed 4-char chunks.
# local
def acr_ws__b64_enc_loop(data: str, i: int, n: int, acc: list[str]) -> str:
    rem = al_wrap((n - i))
    if (rem <= 0):
        return bytes_concat(reverse(acc))
    elif (rem >= 3):
        b0 = al_at(data, i)
        b1 = al_at(data, al_wrap((i + 1)))
        b2 = al_at(data, al_wrap((i + 2)))
        c0 = acr_ws__b64_char_byte((b0 >> 2))
        c1 = acr_ws__b64_char_byte((al_wrap(((b0 & 3) << 4)) | (b1 >> 4)))
        c2 = acr_ws__b64_char_byte((al_wrap(((b1 & 15) << 2)) | (b2 >> 6)))
        c3 = acr_ws__b64_char_byte((b2 & 63))
        return acr_ws__b64_enc_loop(data, al_wrap((i + 3)), n, cons((c0 + c1 + c2 + c3), acc))
    elif al_num_eq(rem, 2):
        b0 = al_at(data, i)
        b1 = al_at(data, al_wrap((i + 1)))
        c0 = acr_ws__b64_char_byte((b0 >> 2))
        c1 = acr_ws__b64_char_byte((al_wrap(((b0 & 3) << 4)) | (b1 >> 4)))
        c2 = acr_ws__b64_char_byte(al_wrap(((b1 & 15) << 2)))
        return bytes_concat(reverse(cons((c0 + c1 + c2 + "="), acc)))
    else:
        b0 = al_at(data, i)
        c0 = acr_ws__b64_char_byte((b0 >> 2))
        c1 = acr_ws__b64_char_byte(al_wrap(((b0 & 3) << 4)))
        return bytes_concat(reverse(cons((c0 + c1 + "=="), acc)))

# Encode raw byte string data using standard RFC 4648 Base64 with '=' padding.
def acr_ws__acr_ws_base64_encode(data: str) -> str:
    return acr_ws__b64_enc_loop(data, 0, al_len(data), None)

# Compute RFC 6455 Sec-WebSocket-Accept = Base64(SHA-1(key + GUID)).
def acr_ws__acr_ws_accept_key(client_key: str) -> str:
    return acr_ws__acr_ws_base64_encode(acr_ws__acr_ws_sha1((client_key + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11")))

# Return t if c is a valid RFC 4648 Base64 data character (A-Z, a-z, 0-9, +, /).
# local
def acr_ws__b64_data_char_p(c: int) -> bool:
    return (
        (al_bool((c >= 65)) and al_bool((c <= 90))) or
        (
            (al_bool((c >= 97)) and al_bool((c <= 122))) or
            (
                (al_bool((c >= 48)) and al_bool((c <= 57))) or
                (al_bool(al_num_eq(c, 43)) or al_bool(al_num_eq(c, 47)))
            )
        )
    )

# Validate that s[i..end) contains only Base64 data characters.
# local
def acr_ws__b64_chars_ok_loop(s: str, i: int, end: int) -> bool:
    if (i >= end):
        return True
    elif al_truthy(acr_ws__b64_data_char_p(al_at(s, i))):
        return acr_ws__b64_chars_ok_loop(s, al_wrap((i + 1)), end)
    else:
        return None

# Return t if c is a valid final Base64 character for 16 bytes (zero low 4 pad bits: A, Q, g, w).
# local
def acr_ws__b64_pad4_char_p(c: int) -> bool:
    return (
        al_bool(al_num_eq(c, 65)) or
        (al_bool(al_num_eq(c, 81)) or (al_bool(al_num_eq(c, 103)) or al_bool(al_num_eq(c, 119))))
    )

# Validate an RFC 6455 Sec-WebSocket-Key: canonical Base64 of 16 bytes (24 chars ending in "[AQgw]==").
# local
def acr_ws__ws_valid_client_key_p(key: str) -> bool:
    return (
        (
            (
                (
                    acr_ws__b64_chars_ok_loop(key, 0, 21)
                    if al_truthy(acr_ws__b64_pad4_char_p(al_at(key, 21)))
                    else None
                )
                if al_num_eq(al_at(key, 23), 61)
                else None
            )
            if al_num_eq(al_at(key, 22), 61)
            else None
        )
        if al_num_eq(al_len(key), 24)
        else None
    )

# Constant-time byte-string equality check for Sec-WebSocket-Accept verification.
# local
def acr_ws__bytes_ct_eq_loop(a: str, b: str, i: int, n: int, diff: int) -> bool:
    if (i >= n):
        return al_bool(al_num_eq(diff, 0))
    else:
        return acr_ws__bytes_ct_eq_loop(a, b, al_wrap((i + 1)), n, (diff | (al_at(a, i) ^ al_at(b, i))))

# Constant-time equality comparison for two byte strings.
# local
def acr_ws__bytes_ct_eq(a: str, b: str) -> bool:
    na = al_len(a)
    nb = al_len(b)
    if (not al_num_eq(na, nb)):
        return None
    else:
        return acr_ws__bytes_ct_eq_loop(a, b, 0, na, 0)

# Read one fresh Linux kernel CSPRNG UUID via ACR dirty I/O pool (fails closed on error).
# local
# !caps: !fs-ro
def acr_ws__kernel_random_uuid() -> str:
    u = read_file("/proc/sys/kernel/random/uuid")
    if al_num_eq(al_len(u), 37):
        return u
    else:
        raise RuntimeError("acr_ws: could not read kernel CSPRNG UUID")

# Accumulate n cryptographic random bytes in 32-byte SHA-256 blocks from fresh kernel UUIDs.
# local
# !caps: !fs-ro
def acr_ws__rand_bytes_loop(rem: int, ctr: int, acc: list[str]) -> str:
    if (rem <= 0):
        return bytes_concat(reverse(acc))
    else:
        u0 = acr_ws__kernel_random_uuid()
        u1 = (acr_ws__kernel_random_uuid() if (rem > 16) else "")
        blk = sha256((u0 + ":" + u1 + ":" + str(ctr)))
        if (rem <= 32):
            return bytes_concat(reverse(cons(al_sub(blk, 0, rem), acc)))
        else:
            return acr_ws__rand_bytes_loop(al_wrap((rem - 32)), al_wrap((ctr + 1)), cons(blk, acc))

# Generate n cryptographic random bytes using Linux kernel CSPRNG entropy (0 <= n <= 1048576).
# !caps: !fs-ro
def acr_ws__acr_ws_rand_bytes(n: int) -> str:
    if (n <= 0):
        return ""
    elif (n > 1048576):
        raise RuntimeError("acr_ws: acr-ws-rand-bytes n exceeds maximum")
    else:
        return acr_ws__rand_bytes_loop(n, 0, None)

# Return t if byte b is HTTP optional whitespace (SP or HTAB).
# local
def acr_ws__ows_byte_p(b: int) -> bool:
    return (al_bool(al_num_eq(b, 32)) or al_bool(al_num_eq(b, 9)))

# Advance index past leading HTTP optional whitespace.
# local
def acr_ws__trim_left(s: str, i: int, n: int) -> int:
    if ((i >= n) or (not al_truthy(acr_ws__ows_byte_p(al_at(s, i))))):
        return i
    else:
        return acr_ws__trim_left(s, al_wrap((i + 1)), n)

# Retreat index past trailing HTTP optional whitespace.
# local
def acr_ws__trim_right(s: str, lo: int, hi: int) -> int:
    if ((hi <= lo) or (not al_truthy(acr_ws__ows_byte_p(al_at(s, al_wrap((hi - 1))))))):
        return hi
    else:
        return acr_ws__trim_right(s, lo, al_wrap((hi - 1)))

# Trim leading and trailing HTTP optional whitespace from s.
# local
def acr_ws__trim_ows(s: str) -> str:
    n = al_len(s)
    lo = acr_ws__trim_left(s, 0, n)
    hi = acr_ws__trim_right(s, lo, n)
    if (al_num_eq(lo, 0) and al_num_eq(hi, n)):
        return s
    else:
        return al_sub(s, lo, hi)

# Return t if byte b is an uppercase ASCII letter.
# local
def acr_ws__ascii_upper_p(b: int) -> bool:
    return (al_bool((b >= 65)) and al_bool((b <= 90)))

# Convert ASCII uppercase letters in s[i..n) to lowercase.
# local
def acr_ws__ascii_lower_loop(s: str, i: int, n: int, acc: list[str]) -> str:
    if (i >= n):
        return bytes_concat(reverse(acc))
    else:
        b = al_at(s, i)
        return acr_ws__ascii_lower_loop(s, al_wrap((i + 1)), n, cons(bytes_byte((al_wrap((b + 32)) if al_truthy(acr_ws__ascii_upper_p(b)) else b)), acc))

# Convert s to ASCII lowercase.
# local
def acr_ws__ascii_lower(s: str) -> str:
    return acr_ws__ascii_lower_loop(s, 0, al_len(s), None)

# Return t if s contains no SP, HTAB, CTL, or DEL bytes (safe in request-target / Host).
# local
def acr_ws__wire_atom_loop(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return True
    elif al_truthy((lambda b: (al_bool((b <= 32)) or al_bool(al_num_eq(b, 127))))(al_at(s, i))):
        return None
    else:
        return acr_ws__wire_atom_loop(s, al_wrap((i + 1)), n)

# Validate that s is non-empty and contains no whitespace or control bytes.
# local
def acr_ws__wire_atom_p(s: str) -> bool:
    return (acr_ws__wire_atom_loop(s, 0, al_len(s)) if (al_len(s) > 0) else None)

# Check whether comma-separated token list val contains token needle-lc (case-insensitive).
# local
def acr_ws__has_token_ci_loop(s: str, pos: int, n: int, needle_lc: str) -> bool:
    if (pos >= n):
        return None
    else:
        comma = bytes_find_byte(s, pos, 44)
        end = (n if (comma < 0) else comma)
        tok = acr_ws__ascii_lower(acr_ws__trim_ows(al_sub(s, pos, end)))
        if al_equal(tok, needle_lc):
            return True
        elif (comma < 0):
            return None
        else:
            return acr_ws__has_token_ci_loop(s, al_wrap((comma + 1)), n, needle_lc)

# Return t if comma-separated header value val contains token needle-lc.
# local
def acr_ws__header_has_token_ci(val: str, needle_lc: str) -> bool:
    return acr_ws__has_token_ci_loop(val, 0, al_len(val), needle_lc)

# Return t if byte b is a control byte other than HTAB.
# local
def acr_ws__ctl_byte_p(b: int) -> bool:
    return ((al_bool((b < 32)) and al_bool((not al_num_eq(b, 9)))) or al_bool(al_num_eq(b, 127)))

# Return t if s[i..n) contains no control bytes other than HTAB.
# local
def acr_ws__no_ctl_loop(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return True
    elif al_truthy(acr_ws__ctl_byte_p(al_at(s, i))):
        return None
    else:
        return acr_ws__no_ctl_loop(s, al_wrap((i + 1)), n)

# Return t if every LF in s from pos onward is preceded by CR.
# local
def acr_ws__lf_paired_loop(s: str, pos: int) -> bool:
    i = bytes_find_byte(s, pos, 10)
    if (i < 0):
        return True
    elif (al_num_eq(i, 0) or (not al_num_eq(al_at(s, al_wrap((i - 1))), 13))):
        return None
    else:
        return acr_ws__lf_paired_loop(s, al_wrap((i + 1)))

# Return t if every CR in s[pos..n) is followed by LF.
# local
def acr_ws__cr_paired_loop(s: str, pos: int, n: int) -> bool:
    i = bytes_find_byte(s, pos, 13)
    if (i < 0):
        return True
    elif ((al_wrap((i + 1)) >= n) or (not al_num_eq(al_at(s, al_wrap((i + 1))), 10))):
        return None
    else:
        return acr_ws__cr_paired_loop(s, al_wrap((i + 1)), n)

# Return t if an HTTP Upgrade header block has no NUL byte and no bare CR or bare LF.
# local
def acr_ws__head_framing_ok_p(blk: str) -> bool:
    return (
        (
            acr_ws__lf_paired_loop(blk, 0)
            if al_truthy(acr_ws__cr_paired_loop(blk, 0, al_len(blk)))
            else None
        )
        if (bytes_find_byte(blk, 0, 0) < 0)
        else None
    )

# Validate the field-name token directly in the source. No whitespace is allowed before the colon.
# local
def acr_ws__header_name_loop(s: str, i: int, end: int) -> bool:
    if al_num_eq(i, end):
        return True
    else:
        b = al_at(s, i)
        return (
            acr_ws__header_name_loop(s, al_wrap((i + 1)), end)
            if al_truthy((
                True
                if ((b >= 48) and (b <= 57))
                else al_or(
                    acr_ws__ascii_upper_p(b),
                    lambda: (
                        (al_bool((b >= 97)) and al_bool((b <= 122))) or
                        (
                            al_bool(al_num_eq(b, 33)) or
                            (
                                (al_bool((b >= 35)) and al_bool((b <= 39))) or
                                (
                                    al_bool(al_num_eq(b, 42)) or
                                    (
                                        al_bool(al_num_eq(b, 43)) or
                                        (
                                            al_bool(al_num_eq(b, 45)) or
                                            (
                                                al_bool(al_num_eq(b, 46)) or
                                                (
                                                    al_bool(al_num_eq(b, 94)) or
                                                    (
                                                        al_bool(al_num_eq(b, 95)) or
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
            ))
            else None
        )

# Parse HTTP header lines from raw[pos..n) into a lowercase-keyed map (joining duplicates with ", ").
# Reject obs-fold, invalid field names, and control bytes in values.
# local
def acr_ws__parse_headers_loop(raw: str, pos: int, n: int, acc: dict[str, str]) -> dict[str, str] | None:
    if (pos >= n):
        return acc
    else:
        crlf = string_find(raw, "\r\n", pos)
        eol = (crlf if (crlf >= 0) else n)
        next_pos = (al_wrap((crlf + 2)) if (crlf >= 0) else n)
        colon = bytes_find_byte(raw, pos, 58)
        if ((colon <= pos) or
            (colon >= eol) or
            (not al_truthy(acr_ws__header_name_loop(raw, pos, colon))) or
            (not al_truthy(acr_ws__no_ctl_loop(raw, al_wrap((colon + 1)), eol)))):
            return None
        else:
            k = acr_ws__ascii_lower(al_sub(raw, pos, colon))
            v = acr_ws__trim_ows(al_sub(raw, al_wrap((colon + 1)), eol))
            v1 = ((acc.get(k) + ", " + v) if (k in acc) else v)
            return acr_ws__parse_headers_loop(raw, next_pos, n, map_put(acc, k, v1))

# Read HTTP headers until "\r\n\r\n" (bounded by max-bytes), returning WsHdrReadRes.
# local
# !caps: !io
def acr_ws__read_http_hdr_block(fd: int, buf: str, max_bytes: int, timeout_ms: int, scan_from: int) -> AcrWs__WsHdrReadRes:
    blen = al_len(buf)
    if al_num_eq(blen, 0):
        want = (al_wrap((max_bytes + 4)) if (max_bytes < 4096) else 4096)
        chunk = net.acr_tcp_read_opt(fd, want, timeout_ms)
        if (chunk is None):
            return AcrWs__WsHdrErr(sym("timeout"), "header read timeout")
        elif al_num_eq(al_len(chunk), 0):
            return AcrWs__WsHdrErr(sym("eof"), "unexpected eof")
        else:
            return acr_ws__read_http_hdr_block(fd, chunk, max_bytes, timeout_ms, 0)
    else:
        idx = string_find(buf, "\r\n\r\n", scan_from)
        if (idx >= 0):
            if (idx > max_bytes):
                return AcrWs__WsHdrErr(sym("too-large"), "header too large")
            else:
                after = al_wrap((idx + 4))
                return AcrWs__WsHdrOk(al_sub(buf, 0, idx), ("" if al_num_eq(after, blen) else al_sub(buf, after, blen)))
        elif (blen >= al_wrap((max_bytes + 4))):
            return AcrWs__WsHdrErr(sym("too-large"), "header too large")
        else:
            rem = al_wrap((al_wrap((max_bytes + 4)) - blen))
            want = (rem if (rem < 4096) else 4096)
            chunk = net.acr_tcp_read_opt(fd, want, timeout_ms)
            if (chunk is None):
                return AcrWs__WsHdrErr(sym("timeout"), "header read timeout")
            elif al_num_eq(al_len(chunk), 0):
                return AcrWs__WsHdrErr(sym("eof"), "unexpected eof in headers")
            else:
                next_buf = (buf + chunk)
                next_scan = (al_wrap((blen - 3)) if (blen > 3) else 0)
                return acr_ws__read_http_hdr_block(fd, next_buf, max_bytes, timeout_ms, next_scan)

# Read remaining bytes into reversed chunk list until at least want bytes have been gathered.
# local
# !caps: !io
def acr_ws__read_exact_more(fd: int, want: int, got: int, timeout_ms: int, chunks: list[str]) -> AcrWs__WsExactRes:
    if (got >= want):
        joined = bytes_concat(reverse(chunks))
        jlen = al_len(joined)
        if al_num_eq(jlen, want):
            return AcrWs__WsExactOk(joined, "")
        else:
            return AcrWs__WsExactOk(al_sub(joined, 0, want), al_sub(joined, want, jlen))
    else:
        rem = al_wrap((want - got))
        ask = (4096 if (rem < 4096) else (65536 if (rem > 65536) else rem))
        chunk = net.acr_tcp_read_opt(fd, ask, timeout_ms)
        if (chunk is None):
            if al_num_eq(got, 0):
                return AcrWs__WsExactTimeout()
            else:
                return AcrWs__WsExactErr()
        elif al_num_eq(al_len(chunk), 0):
            return AcrWs__WsExactErr()
        else:
            return acr_ws__read_exact_more(fd, want, al_wrap((got + al_len(chunk))), timeout_ms, cons(chunk, chunks))

# Read exact want bytes from buffered TCP stream (fd + buf), preserving excess bytes in rest.
# local
# !caps: !io
def acr_ws__read_exact_buf(fd: int, buf: str, want: int, timeout_ms: int) -> AcrWs__WsExactRes:
    blen = al_len(buf)
    if (want <= 0):
        return AcrWs__WsExactOk("", buf)
    elif al_num_eq(blen, want):
        return AcrWs__WsExactOk(buf, "")
    elif (blen > want):
        return AcrWs__WsExactOk(al_sub(buf, 0, want), al_sub(buf, want, blen))
    elif al_num_eq(blen, 0):
        return acr_ws__read_exact_more(fd, want, 0, timeout_ms, None)
    else:
        return acr_ws__read_exact_more(fd, want, blen, timeout_ms, [buf])

# Write complete string data to fd within timeout-ms, returning t iff every byte was sent.
# local
# !caps: !io
def acr_ws__tcp_write_all(fd: int, data: str, timeout_ms: int) -> bool:
    nw = net.acr_tcp_write_opt(fd, data, timeout_ms)
    return (al_bool((not (nw is None))) and al_bool(al_num_eq(nw, al_len(data))))

# Prepend the last few non-word-aligned payload bytes (payload byte i at data[base + i]) in wire order.
# local
def acr_ws__xor_mask_tail(data: str, base: int, end: int, stop: int, mask_u32: int, acc: list[str]) -> list[str]:
    if al_num_eq(end, stop):
        return acc
    else:
        i = al_wrap((end - 1))
        k = ((mask_u32 >> (al_wrap(((i & 3) << 3)) & 63)) & 255)
        return acr_ws__xor_mask_tail(data, base, i, stop, mask_u32, cons(bytes_byte((al_at(data, al_wrap((base + i))) ^ k)), acc))

# XOR eight payload bytes per iteration using two fixnum-safe words, prepending the chunks in wire order
# without a reversal; returns the chunk list.
# local
def acr_ws__xor_mask_words(data: str, base: int, end: int, mask_u32: int, acc: list[str]) -> list[str]:
    if al_num_eq(end, 0):
        return acc
    else:
        i = al_wrap((end - 8))
        lo = bytes_u32((bytes_u32_at(data, al_wrap((base + i))) ^ mask_u32))
        hi = bytes_u32((bytes_u32_at(data, al_wrap((base + al_wrap((i + 4))))) ^ mask_u32))
        return acr_ws__xor_mask_words(data, base, i, mask_u32, cons(lo, cons(hi, acc)))

# RFC 6455 XOR masking/unmasking of the n bytes data[base..base+n) with a 4-byte key, as a wire-order chunk
# list (masking is relative to the payload start, so base only selects where the payload lies).
# local
def acr_ws__ws_xor_mask_chunks(data: str, base: int, n: int, mask_u32: int) -> list[str]:
    aligned = (n & -8)
    return acr_ws__xor_mask_words(data, base, aligned, mask_u32, acr_ws__xor_mask_tail(data, base, n, aligned, mask_u32, None))

# Unmask the payload directly from its enclosing buffer, with the key at mask-off.
# local
def acr_ws__ws_unmask(buf: str, base: int, n: int, mask_off: int) -> str:
    if al_num_eq(n, 0):
        return ""
    else:
        return bytes_concat(acr_ws__ws_xor_mask_chunks(buf, base, n, bytes_u32_at(buf, mask_off)))

# Encode the RFC 6455 payload-length field (7-bit, 16-bit or 64-bit form) with the mask bit mbit.
# local
def acr_ws__ws_len_hdr(plen: int, mbit: int) -> str:
    if (plen <= 125):
        return bytes_byte((mbit | plen))
    elif (plen <= 65535):
        return (bytes_byte((mbit | 126)) + acr_ws__bytes_u16_be(plen))
    else:
        return (bytes_byte((mbit | 127)) + acr_ws__bytes_u32_be((plen >> 32)) + acr_ws__bytes_u32_be((plen & 4294967295)))

# Encode one complete RFC 6455 frame (masked with 4-byte mask4 iff masked-p is true); a masked frame is
# assembled in one concatenation of the header and the masked payload chunks.
# local
def acr_ws__encode_ws_frame(opcode: int, fin: bool, masked_p: bool, mask4: str, payload: str) -> str:
    b0 = ((128 if al_truthy(fin) else 0) | (opcode & 15))
    plen = al_len(payload)
    if al_truthy(masked_p):
        return bytes_concat(
            cons(
                bytes_byte(b0),
                cons(
                    acr_ws__ws_len_hdr(plen, 128),
                    cons(mask4, acr_ws__ws_xor_mask_chunks(payload, 0, plen, bytes_u32_at(mask4, 0)))
                )
            )
        )
    else:
        return (bytes_byte(b0) + acr_ws__ws_len_hdr(plen, 0) + payload)

# Return t if byte b is a valid RFC 3629 UTF-8 continuation byte (0x80..0xBF).
# local
def acr_ws__utf8_cont_p(b: int) -> bool:
    return (al_bool((b >= 128)) and al_bool((b <= 191)))

# Strictly validate s[i..n) as RFC 3629 UTF-8 (rejects invalid leads, truncations, overlongs, surrogates, >U+10FFFF).
# local
def acr_ws__ws_valid_utf8_loop(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return True
    elif ((al_wrap((n - i)) >= 4) and al_num_eq((bytes_u32_at(s, i) & 2155905152), 0)):
        return acr_ws__ws_valid_utf8_loop(s, al_wrap((i + 4)), n)
    else:
        b0 = al_at(s, i)
        if (b0 <= 127):
            return acr_ws__ws_valid_utf8_loop(s, al_wrap((i + 1)), n)
        elif ((b0 >= 194) and (b0 <= 223)):
            if ((al_wrap((i + 1)) < n) and al_truthy(acr_ws__utf8_cont_p(al_at(s, al_wrap((i + 1)))))):
                return acr_ws__ws_valid_utf8_loop(s, al_wrap((i + 2)), n)
            else:
                return None
        elif al_num_eq(b0, 224):
            if ((al_wrap((i + 2)) < n) and
                al_truthy((lambda b1: (al_bool((b1 >= 160)) and al_bool((b1 <= 191))))(al_at(s, al_wrap((i + 1))))) and
                al_truthy(acr_ws__utf8_cont_p(al_at(s, al_wrap((i + 2)))))):
                return acr_ws__ws_valid_utf8_loop(s, al_wrap((i + 3)), n)
            else:
                return None
        elif (((b0 >= 225) and (b0 <= 236)) or ((b0 >= 238) and (b0 <= 239))):
            if ((al_wrap((i + 2)) < n) and
                al_truthy(acr_ws__utf8_cont_p(al_at(s, al_wrap((i + 1))))) and
                al_truthy(acr_ws__utf8_cont_p(al_at(s, al_wrap((i + 2)))))):
                return acr_ws__ws_valid_utf8_loop(s, al_wrap((i + 3)), n)
            else:
                return None
        elif al_num_eq(b0, 237):
            if ((al_wrap((i + 2)) < n) and
                al_truthy((lambda b1: (al_bool((b1 >= 128)) and al_bool((b1 <= 159))))(al_at(s, al_wrap((i + 1))))) and
                al_truthy(acr_ws__utf8_cont_p(al_at(s, al_wrap((i + 2)))))):
                return acr_ws__ws_valid_utf8_loop(s, al_wrap((i + 3)), n)
            else:
                return None
        elif al_num_eq(b0, 240):
            if ((al_wrap((i + 3)) < n) and
                al_truthy((lambda b1: (al_bool((b1 >= 144)) and al_bool((b1 <= 191))))(al_at(s, al_wrap((i + 1))))) and
                al_truthy(acr_ws__utf8_cont_p(al_at(s, al_wrap((i + 2))))) and
                al_truthy(acr_ws__utf8_cont_p(al_at(s, al_wrap((i + 3)))))):
                return acr_ws__ws_valid_utf8_loop(s, al_wrap((i + 4)), n)
            else:
                return None
        elif ((b0 >= 241) and (b0 <= 243)):
            if ((al_wrap((i + 3)) < n) and
                al_truthy(acr_ws__utf8_cont_p(al_at(s, al_wrap((i + 1))))) and
                al_truthy(acr_ws__utf8_cont_p(al_at(s, al_wrap((i + 2))))) and
                al_truthy(acr_ws__utf8_cont_p(al_at(s, al_wrap((i + 3)))))):
                return acr_ws__ws_valid_utf8_loop(s, al_wrap((i + 4)), n)
            else:
                return None
        elif al_num_eq(b0, 244):
            if ((al_wrap((i + 3)) < n) and
                al_truthy((lambda b1: (al_bool((b1 >= 128)) and al_bool((b1 <= 143))))(al_at(s, al_wrap((i + 1))))) and
                al_truthy(acr_ws__utf8_cont_p(al_at(s, al_wrap((i + 2))))) and
                al_truthy(acr_ws__utf8_cont_p(al_at(s, al_wrap((i + 3)))))):
                return acr_ws__ws_valid_utf8_loop(s, al_wrap((i + 4)), n)
            else:
                return None
        else:
            return None

# Return t iff byte string s is valid RFC 3629 UTF-8.
# local
def acr_ws__ws_valid_utf8_p(s: str) -> bool:
    return acr_ws__ws_valid_utf8_loop(s, 0, al_len(s))

# Retreat cut index past any trailing UTF-8 continuation bytes so s[0..cut) stays valid UTF-8.
# local
def acr_ws__utf8_truncate_loop(s: str, cut: int) -> int:
    if (cut <= 0):
        return 0
    elif al_truthy(acr_ws__utf8_cont_p(al_at(s, cut))):
        return acr_ws__utf8_truncate_loop(s, al_wrap((cut - 1)))
    else:
        return cut

# Truncate valid UTF-8 string s to at most max-bytes on a UTF-8 code-point boundary.
# local
def acr_ws__utf8_truncate(s: str, max_bytes: int) -> str:
    if (al_len(s) <= max_bytes):
        return s
    else:
        return al_sub(s, 0, acr_ws__utf8_truncate_loop(s, max_bytes))

# Encode a Close frame payload (2-byte big-endian code + UTF-8 reason truncated safely to <= 123 bytes).
# local
def acr_ws__encode_close_payload(code: int, reason: str) -> str:
    if (code <= 0):
        return ""
    else:
        return (acr_ws__bytes_u16_be(code) + acr_ws__utf8_truncate(reason, 123))

# Return t iff opcode is a valid RFC 6455 opcode (0, 1, 2, 8, 9, 10).
# local
def acr_ws__ws_valid_opcode_p(op: int) -> bool:
    return (
        al_bool(al_num_eq(op, 0)) or
        (
            al_bool(al_num_eq(op, 1)) or
            (
                al_bool(al_num_eq(op, 2)) or
                (al_bool(al_num_eq(op, 8)) or (al_bool(al_num_eq(op, 9)) or al_bool(al_num_eq(op, 10))))
            )
        )
    )

# Return t iff code is a legal RFC 6455 Section 7.4.1/7.4.2 on-the-wire close status code under the IANA
# WebSocket Close Code registry: 1000-1003, 1007-1014 (assigned), and 3000-4999 (registered/private use).
# Rejects 0-999, 1004-1006 and 1015 (reserved, MUST NOT appear on the wire), unassigned 1016-2999, and 5000+.
# local
def acr_ws__ws_valid_close_code_p(code: int) -> bool:
    return (
        (al_bool((code >= 1000)) and al_bool((code <= 1003))) or
        (
            (al_bool((code >= 1007)) and al_bool((code <= 1014))) or
            (al_bool((code >= 3000)) and al_bool((code <= 4999)))
        )
    )

# Read the payload (and optional 4-byte mask) of a validated frame header, returning WsFrameRes.
# local
# !caps: !io
def acr_ws__read_frame_payload(fd: int, buf: str, fin: bool, rsv: int, opcode: int, masked: bool, plen: int, timeout_ms: int) -> AcrWs__WsFrameRes:
    if al_truthy(masked):
        if (plen <= 1152921504606846971):
            match acr_ws__read_exact_buf(fd, buf, al_wrap((4 + plen)), timeout_ms):
                case AcrWs__WsExactOk(wire, rest):
                    return AcrWs__WsFrameOk(fin, rsv, opcode, True, acr_ws__ws_unmask(wire, 4, plen, 0), rest)
                case _:
                    return AcrWs__WsFrameEof()
        else:
            match acr_ws__read_exact_buf(fd, buf, 4, timeout_ms):
                case AcrWs__WsExactOk(key, rest):
                    match acr_ws__read_exact_buf(fd, rest, plen, timeout_ms):
                        case AcrWs__WsExactOk(wire, rest1):
                            return AcrWs__WsFrameOk(
                                fin,
                                rsv,
                                opcode,
                                True,
                                bytes_concat(acr_ws__ws_xor_mask_chunks(wire, 0, plen, bytes_u32_at(key, 0))),
                                rest1
                            )
                        case _:
                            return AcrWs__WsFrameEof()
                case _:
                    return AcrWs__WsFrameEof()
    else:
        match acr_ws__read_exact_buf(fd, buf, plen, timeout_ms):
            case AcrWs__WsExactOk(raw, buf1):
                return AcrWs__WsFrameOk(fin, rsv, opcode, None, raw, buf1)
            case _:
                return AcrWs__WsFrameEof()

# Payload length of a frame whose header starts buf when it passes every check read-one-frame applies (the
# 7/16/64-bit forms, minimal encoding, 64-bit MSB clear, max-frame-bytes), else -1; ext is the extended-length
# byte count (0, 2 or 8) and buf holds at least 2 + ext bytes.
# local
def acr_ws__ws_fast_plen(buf: str, len7: int, ext: int, max_frame_bytes: int) -> int:
    if al_num_eq(ext, 0):
        if (len7 > max_frame_bytes):
            return -1
        else:
            return len7
    elif al_num_eq(ext, 2):
        plen = acr_ws__u16_be_at(buf, 2)
        if ((plen < 126) or (plen > max_frame_bytes)):
            return -1
        else:
            return plen
    else:
        hi = acr_ws__u32_be_at(buf, 2)
        lo = acr_ws__u32_be_at(buf, 6)
        max_hi = (max_frame_bytes >> 32)
        max_lo = (max_frame_bytes & 4294967295)
        if ((not al_num_eq((hi & 2147483648), 0)) or
            (al_num_eq(hi, 0) and (lo < 65536)) or
            (hi > max_hi) or
            (al_num_eq(hi, max_hi) and (lo > max_lo))):
            return -1
        else:
            return (al_wrap((hi << 32)) | lo)

# Decode a valid frame lying entirely in buf in place: the header fields, mask and payload are read at their
# offsets, so only the payload and the leftover bytes are copied (the incremental path copies the remaining
# buffer once per header field). Returns nil when a check fails or bytes are missing; read-one-frame then runs
# the incremental path, which yields the canonical result (the same WsFrameOk for every frame accepted here).
# local
def acr_ws__read_frame_fast(buf: str, is_client: bool, max_frame_bytes: int) -> AcrWs__WsFrameRes | None:
    blen = al_len(buf)
    if (blen < 2):
        return None
    else:
        b0 = al_at(buf, 0)
        b1 = al_at(buf, 1)
        fin = al_bool((not al_num_eq((b0 & 128), 0)))
        opcode = (b0 & 15)
        masked = al_bool((not al_num_eq((b1 & 128), 0)))
        len7 = (b1 & 127)
        is_ctrl = al_bool((opcode >= 8))
        ext = (0 if (len7 <= 125) else (2 if al_num_eq(len7, 126) else 8))
        hdr = al_wrap((2 + ext))
        if ((not al_num_eq((b0 & 112), 0)) or
            (not al_truthy(acr_ws__ws_valid_opcode_p(opcode))) or
            (al_truthy(is_ctrl) and (not al_truthy(fin))) or
            (al_truthy(is_ctrl) and (len7 > 125)) or
            (not al_eq(masked, al_bool((not al_truthy(is_client))))) or
            (blen < hdr)):
            return None
        else:
            plen = acr_ws__ws_fast_plen(buf, len7, ext, max_frame_bytes)
            start = (al_wrap((hdr + 4)) if al_truthy(masked) else hdr)
            if ((plen < 0) or (blen < start) or (plen > al_wrap((blen - start)))):
                return None
            else:
                end = al_wrap((start + plen))
                return AcrWs__WsFrameOk(
                    fin,
                    0,
                    opcode,
                    masked,
                    ("" if al_num_eq(plen, 0) else (acr_ws__ws_unmask(buf, start, plen, hdr) if al_truthy(masked) else al_sub(buf, start, end))),
                    ("" if al_num_eq(end, blen) else al_sub(buf, end, blen))
                )

# Read and strictly validate one RFC 6455 frame from buffered TCP stream (fd + buf).
# Enforces RSV==0, valid opcodes, control frame <=125 & FIN==1, client/server masking rules,
# minimal length encoding, 64-bit MSB==0, and max-frame-bytes fail-closed before reading payload bytes.
# A complete valid frame already buffered is decoded in place by read-frame-fast.
# local
# !caps: !io
def acr_ws__read_one_frame(fd: int, buf: str, is_client: bool, max_frame_bytes: int, timeout_ms: int) -> AcrWs__WsFrameRes:
    fast = acr_ws__read_frame_fast(buf, is_client, max_frame_bytes)
    if (not (fast is None)):
        return fast
    else:
        return acr_ws__read_one_frame_slow(fd, buf, is_client, max_frame_bytes, timeout_ms)

# Incremental frame reader behind read-one-frame: consumes the header fields one read-exact-buf at a time,
# reading more bytes from fd as needed, and reports every protocol violation with its leftover buffer.
# local
# !caps: !io
def acr_ws__read_one_frame_slow(fd: int, buf: str, is_client: bool, max_frame_bytes: int, timeout_ms: int) -> AcrWs__WsFrameRes:
    match acr_ws__read_exact_buf(fd, buf, 2, timeout_ms):
        case AcrWs__WsExactTimeout():
            return AcrWs__WsFrameTimeout()
        case AcrWs__WsExactErr():
            return AcrWs__WsFrameEof()
        case AcrWs__WsExactOk(hdr2, buf1):
            b0 = al_at(hdr2, 0)
            b1 = al_at(hdr2, 1)
            fin = al_bool((not al_num_eq((b0 & 128), 0)))
            rsv = (b0 & 112)
            opcode = (b0 & 15)
            masked = al_bool((not al_num_eq((b1 & 128), 0)))
            len7 = (b1 & 127)
            is_ctrl = al_bool((opcode >= 8))
            if (not al_num_eq(rsv, 0)):
                return AcrWs__WsFrameProtoErr(1002, "non-zero RSV bits", buf1)
            elif (not al_truthy(acr_ws__ws_valid_opcode_p(opcode))):
                return AcrWs__WsFrameProtoErr(1002, "unsupported opcode", buf1)
            elif (al_truthy(is_ctrl) and (not al_truthy(fin))):
                return AcrWs__WsFrameProtoErr(1002, "fragmented control frame", buf1)
            elif (al_truthy(is_ctrl) and (len7 > 125)):
                return AcrWs__WsFrameProtoErr(1002, "control frame payload > 125", buf1)
            elif ((not al_truthy(is_client)) and (not al_truthy(masked))):
                return AcrWs__WsFrameProtoErr(1002, "unmasked client frame", buf1)
            elif (al_truthy(is_client) and al_truthy(masked)):
                return AcrWs__WsFrameProtoErr(1002, "masked server frame", buf1)
            elif (len7 <= 125):
                if (len7 > max_frame_bytes):
                    return AcrWs__WsFrameProtoErr(1009, "frame exceeds max-frame-bytes", buf1)
                else:
                    return acr_ws__read_frame_payload(fd, buf1, fin, rsv, opcode, masked, len7, timeout_ms)
            elif al_num_eq(len7, 126):
                match acr_ws__read_exact_buf(fd, buf1, 2, timeout_ms):
                    case AcrWs__WsExactOk(ext2, buf2):
                        plen = acr_ws__u16_be_at(ext2, 0)
                        if (plen < 126):
                            return AcrWs__WsFrameProtoErr(1002, "non-minimal 16-bit payload length", buf2)
                        elif (plen > max_frame_bytes):
                            return AcrWs__WsFrameProtoErr(1009, "frame exceeds max-frame-bytes", buf2)
                        else:
                            return acr_ws__read_frame_payload(fd, buf2, fin, rsv, opcode, masked, plen, timeout_ms)
                    case _:
                        return AcrWs__WsFrameEof()
            else:
                match acr_ws__read_exact_buf(fd, buf1, 8, timeout_ms):
                    case AcrWs__WsExactOk(ext8, buf2):
                        hi = acr_ws__u32_be_at(ext8, 0)
                        lo = acr_ws__u32_be_at(ext8, 4)
                        max_hi = (max_frame_bytes >> 32)
                        max_lo = (max_frame_bytes & 4294967295)
                        if (not al_num_eq((hi & 2147483648), 0)):
                            return AcrWs__WsFrameProtoErr(1002, "64-bit payload length has MSB set", buf2)
                        elif (al_num_eq(hi, 0) and (lo < 65536)):
                            return AcrWs__WsFrameProtoErr(1002, "non-minimal 64-bit payload length", buf2)
                        elif ((hi > max_hi) or (al_num_eq(hi, max_hi) and (lo > max_lo))):
                            return AcrWs__WsFrameProtoErr(1009, "frame exceeds max-frame-bytes", buf2)
                        else:
                            plen = (al_wrap((hi << 32)) | lo)
                            return acr_ws__read_frame_payload(fd, buf2, fin, rsv, opcode, masked, plen, timeout_ms)
                    case _:
                        return AcrWs__WsFrameEof()

# Discard writer acknowledgements left over from an earlier timed-out request (requests are synchronous).
# local
# !caps: !actors
def acr_ws__ws_flush_write_acks() -> bool:
    __xar_msg = recv_timeout(0)  # recv-match
    if __xar_msg is None:
        return True
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrWs__WsWriteAck(_, _, _):
                return acr_ws__ws_flush_write_acks()

# Synchronously request writer actor to transmit one frame, returning t on success.
# local
# !caps: !actors
def acr_ws__writer_send_frame(writer: Pid[AcrWs__WsWriterCmd], opcode: int, fin: bool, payload: str) -> bool:
    acr_ws__ws_flush_write_acks()
    me = self()
    send(writer, AcrWs__WsWriteFrame(me, opcode, fin, payload))
    __xar_msg = recv_timeout(30000)  # recv-match
    if __xar_msg is None:
        return None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrWs__WsWriteAck(from_, ok, _) if al_equal(from_, writer):
                return ok

# Synchronously request writer actor to send a Close frame (at most once), returning WsWriterReply.
# local
# !caps: !actors
def acr_ws__writer_send_close_ack(writer: Pid[AcrWs__WsWriterCmd], code: int, reason: str, shutdown_fd: bool) -> AcrWs__WsWriterReply:
    acr_ws__ws_flush_write_acks()
    me = self()
    send(writer, AcrWs__WsWriteClose(me, code, reason, shutdown_fd))
    __xar_msg = recv_timeout(15000)  # recv-match
    if __xar_msg is None:
        return AcrWs__WsWriteAck(writer, None, True)
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrWs__WsWriteAck(from_, ok, already) if al_equal(from_, writer):
                return AcrWs__WsWriteAck(from_, ok, already)

# Synchronously request writer actor to send a Close frame (at most once), returning t on success.
# local
# !caps: !actors
def acr_ws__writer_send_close(writer: Pid[AcrWs__WsWriterCmd], code: int, reason: str, shutdown_fd: bool) -> bool:
    match acr_ws__writer_send_close_ack(writer, code, reason, shutdown_fd):
        case AcrWs__WsWriteAck(_, ok, _):
            return ok

# Dedicated per-connection writer actor serializing all outgoing frames and close handshake on fd.
# local
# !caps: (!io !fs-ro !actors)
def acr_ws__ws_writer_loop(fd: int, is_client: bool, write_tmo: int, close_sent: bool, fd_closed: bool, owner: Pid[AcrWs__WsConnReply] | None) -> str:
    wself = self()
    __xar_msg = recv()  # recv-match
    match __xar_msg:
        case [_xa_m0, p, reason] if (_xa_m0 == sym("down") and ((not (owner is None)) and al_equal(p, owner))):
            if (al_eq(reason, sym("normal")) and (not al_truthy(fd_closed))):
                net.acr_tcp_close(fd)
            return sym("owner-down")
        case AcrWs__WsWriteFrame(reply_to, opcode, fin, payload):
            if (al_truthy(close_sent) or al_truthy(fd_closed)):
                send(reply_to, AcrWs__WsWriteAck(wself, None, True))
                return acr_ws__ws_writer_loop(fd, is_client, write_tmo, close_sent, fd_closed, owner)
            else:
                mask4 = (acr_ws__acr_ws_rand_bytes(4) if al_truthy(is_client) else "")
                wire = acr_ws__encode_ws_frame(opcode, fin, is_client, mask4, payload)
                ok = acr_ws__tcp_write_all(fd, wire, write_tmo)
                send(reply_to, AcrWs__WsWriteAck(wself, ok, None))
                return acr_ws__ws_writer_loop(fd, is_client, write_tmo, close_sent, fd_closed, owner)
        case AcrWs__WsWriteClose(reply_to, code, reason, shutdown_fd):
            already = close_sent
            ok = (
                True
                if (al_truthy(close_sent) or al_truthy(fd_closed))
                else (
                    lambda payload:
                        (
                            lambda mask4:
                                (
                                    lambda wire:
                                        acr_ws__tcp_write_all(fd, wire, write_tmo)
                                )(acr_ws__encode_ws_frame(8, True, is_client, mask4, payload))
                        )((acr_ws__acr_ws_rand_bytes(4) if al_truthy(is_client) else ""))
                )(acr_ws__encode_close_payload(code, reason))
            )
            _cl = (net.acr_tcp_close(fd) if (al_truthy(shutdown_fd) and (not al_truthy(fd_closed))) else None)
            next_closed = (fd_closed if al_truthy(fd_closed) else shutdown_fd)
            send(reply_to, AcrWs__WsWriteAck(wself, ok, already))
            return acr_ws__ws_writer_loop(fd, is_client, write_tmo, True, next_closed, owner)
        case AcrWs__WsWriterStop(reply_to):
            if (not al_truthy(fd_closed)):
                net.acr_tcp_close(fd)
            send(reply_to, AcrWs__WsWriteAck(wself, True, True))
            return sym("stopped")
        case _:
            return acr_ws__ws_writer_loop(fd, is_client, write_tmo, close_sent, fd_closed, owner)

# Read one complete WebSocket message (handling fragmentation, auto-Pong on Ping, and Close reply).
# local
# !caps: (!io !actors)
def acr_ws__ws_read_message_loop(fd: int, buf: str, is_client: bool, max_frame_bytes: int, timeout_ms: int, writer: Pid[AcrWs__WsWriterCmd], frag_op: int, frag_len: int, frag_parts: list[str]) -> AcrWs__WsReadStep:
    match acr_ws__read_one_frame(fd, buf, is_client, max_frame_bytes, timeout_ms):
        case AcrWs__WsFrameTimeout():
            if al_num_eq(frag_op, 0):
                return acr_ws__make_wsreadstep(None, buf, None)
            else:
                return acr_ws__make_wsreadstep(None, "", True)
        case AcrWs__WsFrameEof():
            return acr_ws__make_wsreadstep(None, "", True)
        case AcrWs__WsFrameProtoErr(code, detail, buf1):
            acr_ws__writer_send_close(writer, code, detail, None)
            return acr_ws__make_wsreadstep(acr_ws__make_wsmessage(sym("error"), detail, code), buf1, True)
        case AcrWs__WsFrameOk(fin, _rsv, opcode, _masked, payload, buf1):
            if al_num_eq(opcode, 9):
                acr_ws__writer_send_frame(writer, 10, True, payload)
                return acr_ws__ws_read_message_loop(fd, buf1, is_client, max_frame_bytes, timeout_ms, writer, frag_op, frag_len, frag_parts)
            elif al_num_eq(opcode, 10):
                if (frag_op > 0):
                    return acr_ws__ws_read_message_loop(fd, buf1, is_client, max_frame_bytes, timeout_ms, writer, frag_op, frag_len, frag_parts)
                else:
                    return acr_ws__make_wsreadstep(acr_ws__make_wsmessage(sym("pong"), payload, 0), buf1, None)
            elif al_num_eq(opcode, 8):
                plen = al_len(payload)
                if al_num_eq(plen, 0):
                    acr_ws__writer_send_close(writer, 0, "", None)
                    return acr_ws__make_wsreadstep(acr_ws__make_wsmessage(sym("close"), "", 1005), buf1, True)
                elif al_num_eq(plen, 1):
                    acr_ws__writer_send_close(writer, 1002, "invalid close payload length", None)
                    return acr_ws__make_wsreadstep(
                        acr_ws__make_wsmessage(sym("error"), "invalid close payload length", 1002),
                        buf1,
                        True
                    )
                else:
                    code = acr_ws__u16_be_at(payload, 0)
                    reason = (al_sub(payload, 2, plen) if (plen > 2) else "")
                    if (not al_truthy(acr_ws__ws_valid_close_code_p(code))):
                        acr_ws__writer_send_close(writer, 1002, "invalid close status code", None)
                        return acr_ws__make_wsreadstep(
                            acr_ws__make_wsmessage(sym("error"), "invalid close status code", 1002),
                            buf1,
                            True
                        )
                    elif (not al_truthy(acr_ws__ws_valid_utf8_p(reason))):
                        acr_ws__writer_send_close(writer, 1007, "invalid UTF-8 in close reason", None)
                        return acr_ws__make_wsreadstep(
                            acr_ws__make_wsmessage(sym("error"), "invalid UTF-8 in close reason", 1007),
                            buf1,
                            True
                        )
                    else:
                        acr_ws__writer_send_close(writer, code, reason, None)
                        return acr_ws__make_wsreadstep(acr_ws__make_wsmessage(sym("close"), reason, code), buf1, True)
            elif al_num_eq(opcode, 0):
                if al_num_eq(frag_op, 0):
                    acr_ws__writer_send_close(writer, 1002, "unexpected continuation frame", None)
                    return acr_ws__make_wsreadstep(
                        acr_ws__make_wsmessage(sym("error"), "unexpected continuation frame", 1002),
                        buf1,
                        True
                    )
                elif (al_len(payload) > al_wrap((max_frame_bytes - frag_len))):
                    acr_ws__writer_send_close(writer, 1009, "fragmented message exceeds max-frame-bytes", None)
                    return acr_ws__make_wsreadstep(
                        acr_ws__make_wsmessage(sym("error"), "fragmented message exceeds max-frame-bytes", 1009),
                        buf1,
                        True
                    )
                else:
                    parts1 = (frag_parts if al_num_eq(al_len(payload), 0) else cons(payload, frag_parts))
                    if al_truthy(fin):
                        full = bytes_concat(reverse(parts1))
                        if (al_num_eq(frag_op, 1) and (not al_truthy(acr_ws__ws_valid_utf8_p(full)))):
                            acr_ws__writer_send_close(writer, 1007, "invalid UTF-8 in text message", None)
                            return acr_ws__make_wsreadstep(
                                acr_ws__make_wsmessage(sym("error"), "invalid UTF-8 in text message", 1007),
                                buf1,
                                True
                            )
                        else:
                            kind = (sym("text") if al_num_eq(frag_op, 1) else sym("binary"))
                            return acr_ws__make_wsreadstep(acr_ws__make_wsmessage(kind, full, 0), buf1, None)
                    else:
                        return acr_ws__ws_read_message_loop(fd, buf1, is_client, max_frame_bytes, timeout_ms, writer, frag_op, al_wrap((frag_len + al_len(payload))), parts1)
            else:
                if (frag_op > 0):
                    acr_ws__writer_send_close(writer, 1002, "data frame interleaved in fragmented message", None)
                    return acr_ws__make_wsreadstep(
                        acr_ws__make_wsmessage(sym("error"), "data frame interleaved in fragmented message", 1002),
                        buf1,
                        True
                    )
                elif al_truthy(fin):
                    if (al_num_eq(opcode, 1) and (not al_truthy(acr_ws__ws_valid_utf8_p(payload)))):
                        acr_ws__writer_send_close(writer, 1007, "invalid UTF-8 in text frame", None)
                        return acr_ws__make_wsreadstep(
                            acr_ws__make_wsmessage(sym("error"), "invalid UTF-8 in text frame", 1007),
                            buf1,
                            True
                        )
                    else:
                        kind = (sym("text") if al_num_eq(opcode, 1) else sym("binary"))
                        return acr_ws__make_wsreadstep(acr_ws__make_wsmessage(kind, payload, 0), buf1, None)
                else:
                    return acr_ws__ws_read_message_loop(fd, buf1, is_client, max_frame_bytes, timeout_ms, writer, opcode, al_len(payload), (None if al_num_eq(al_len(payload), 0) else [payload]))

# After this side sent Close, keep reading (discarding in-flight data and Pong messages) until the
# peer's Close, a protocol error, EOF, or the shared deadline; returns the terminating message or nil.
# local
# !caps: (!io !actors)
def acr_ws__ws_drain_close_loop(fd: int, buf: str, is_client: bool, max_frame_bytes: int, writer: Pid[AcrWs__WsWriterCmd], deadline_ns: int) -> AcrWs__WsMessage | None:
    rem_ms = al_div((deadline_ns - sys_time_ns()), 1000000)
    if (rem_ms <= 0):
        return None
    else:
        step = acr_ws__ws_read_message_loop(fd, buf, is_client, max_frame_bytes, rem_ms, writer, 0, 0, None)
        msg = acr_ws__wsreadstep_msg(step)
        if ((msg is None) or al_truthy(acr_ws__wsreadstep_terminal(step))):
            return msg
        elif (al_eq(acr_ws__wsmessage_kind(msg), sym("close")) or
            al_eq(acr_ws__wsmessage_kind(msg), sym("error"))):
            return msg
        else:
            return acr_ws__ws_drain_close_loop(fd, acr_ws__wsreadstep_next_buf(step), is_client, max_frame_bytes, writer, deadline_ns)

# Dedicated per-connection reader actor owning the leftover byte buffer and reassembly state.
# Also collects the writer acknowledgements for the auto-Pong and Close frames it drives.
# local
# !caps: (!io !actors)
def acr_ws__ws_reader_loop(fd: int, buf: str, is_client: bool, max_frame_bytes: int, writer: Pid[AcrWs__WsWriterCmd], closed: bool, owner: Pid[AcrWs__WsConnReply] | None) -> str:
    rself = self()
    __xar_msg = recv()  # recv-match
    match __xar_msg:
        case [_xa_m0, p, _] if (_xa_m0 == sym("down") and ((not (owner is None)) and al_equal(p, owner))):
            return sym("owner-down")
        case AcrWs__WsReadMsg(reply_to, timeout_ms):
            if al_truthy(closed):
                send(reply_to, AcrWs__WsReadAns(rself, None))
                return acr_ws__ws_reader_loop(fd, "", is_client, max_frame_bytes, writer, True, owner)
            else:
                step = acr_ws__ws_read_message_loop(fd, buf, is_client, max_frame_bytes, timeout_ms, writer, 0, 0, None)
                msg = acr_ws__wsreadstep_msg(step)
                buf1 = acr_ws__wsreadstep_next_buf(step)
                is_term = acr_ws__wsreadstep_terminal(step)
                send(reply_to, AcrWs__WsReadAns(rself, msg))
                return acr_ws__ws_reader_loop(fd, ("" if al_truthy(is_term) else buf1), is_client, max_frame_bytes, writer, is_term, owner)
        case AcrWs__WsReaderDrainClose(reply_to, timeout_ms):
            if al_truthy(closed):
                send(reply_to, AcrWs__WsReadAns(rself, None))
                return sym("stopped")
            else:
                msg = acr_ws__ws_drain_close_loop(fd, buf, is_client, max_frame_bytes, writer, (sys_time_ns() + (timeout_ms * 1000000)))
                send(reply_to, AcrWs__WsReadAns(rself, msg))
                return sym("stopped")
        case AcrWs__WsReaderStop(reply_to):
            send(reply_to, AcrWs__WsReadAns(rself, None))
            return sym("stopped")
        case _:
            return acr_ws__ws_reader_loop(fd, buf, is_client, max_frame_bytes, writer, closed, owner)

# Construct a WsConn spawning its dedicated writer and reader green actors (monitoring owner when set).
# local
# !caps: (!io !fs-ro !actors)
def acr_ws__ws_make_conn(fd: int, is_client: bool, opts: AcrWs__WsOpts, leftover: str, path: str, headers: dict[str, str], owner: Pid[AcrWs__WsConnReply] | None) -> AcrWs__WsConn:
    max_fb = acr_ws__wsopts_max_frame_bytes(opts)
    rd_tmo = acr_ws__wsopts_read_timeout_ms(opts)
    wr_tmo = acr_ws__wsopts_write_timeout_ms(opts)
    writer = spawn(
        (lambda : ((monitor(owner) if (not (owner is None)) else None), acr_ws__ws_writer_loop(fd, is_client, wr_tmo, None, None, owner))[-1]),
        None
    )
    reader = spawn(
        (lambda : ((monitor(owner) if (not (owner is None)) else None), acr_ws__ws_reader_loop(fd, leftover, is_client, max_fb, writer, None, owner))[-1]),
        None
    )
    return acr_ws__make_wsconn(fd, is_client, max_fb, rd_tmo, writer, reader, path, headers)

# Return default WebSocket options (4 MiB max frame/message size, 30s read, 15s write, 200ms accept poll).
def acr_ws__acr_ws_default_opts() -> AcrWs__WsOpts:
    return acr_ws__make_wsopts(4194304, 30000, 15000, 200)

# Send an HTTP error response on a failed WebSocket Upgrade handshake.
# local
# !caps: !io
def acr_ws__send_upgrade_reject(fd: int, status_line: str, body: str, tmo: int) -> bool:
    wire = (status_line + "Content-Type: text/plain\r\n" + "Content-Length: " + str(al_len(body)) + "\r\n" + "Connection: close\r\n\r\n" + body)
    return acr_ws__tcp_write_all(fd, wire, tmo)

# Validate an HTTP/1.1 Upgrade request line "GET <path> HTTP/1.1", returning (? path).
# local
def acr_ws__parse_ws_req_line(line: str) -> str | None:
    sp1 = bytes_find_byte(line, 0, 32)
    if (sp1 <= 0):
        return None
    else:
        sp2 = bytes_find_byte(line, al_wrap((sp1 + 1)), 32)
        if ((sp2 <= al_wrap((sp1 + 1))) or (al_wrap((sp2 + 1)) >= al_len(line))):
            return None
        else:
            method = al_sub(line, 0, sp1)
            target = al_sub(line, al_wrap((sp1 + 1)), sp2)
            ver = al_sub(line, al_wrap((sp2 + 1)), al_len(line))
            if (al_equal(method, "GET") and
                al_equal(ver, "HTTP/1.1") and
                al_truthy(acr_ws__wire_atom_p(target))):
                return target
            else:
                return None

# Return t if Host header value is non-empty, trimmed, and free of whitespace, CR, LF, or control bytes.
# local
def acr_ws__ws_valid_host_p(host: str) -> bool:
    trimmed = acr_ws__trim_ows(host)
    return (
        (acr_ws__wire_atom_p(trimmed) if al_equal(trimmed, host) else None)
        if (al_len(trimmed) > 0)
        else None
    )

# Internal HTTP/1.1 Upgrade handshake allowing server connections to bind reader/writer lifetime to owner.
# local
# !caps: (!io !fs-ro !actors)
def acr_ws__ws_upgrade_impl(fd: int, opts: AcrWs__WsOpts, owner: Pid[AcrWs__WsConnReply] | None) -> AcrWs__WsConn | None:
    rd_tmo = acr_ws__wsopts_read_timeout_ms(opts)
    wr_tmo = acr_ws__wsopts_write_timeout_ms(opts)
    match acr_ws__read_http_hdr_block(fd, "", 16384, rd_tmo, 0):
        case AcrWs__WsHdrErr(_, _):
            return None
        case AcrWs__WsHdrOk(block, rest):
            blen = al_len(block)
            first_crlf = string_find(block, "\r\n", 0)
            rline = (al_sub(block, 0, first_crlf) if (first_crlf >= 0) else block)
            hdr_start = (al_wrap((first_crlf + 2)) if (first_crlf >= 0) else blen)
            path = (acr_ws__parse_ws_req_line(rline) if al_truthy(acr_ws__head_framing_ok_p(block)) else None)
            hdrs = (None if (path is None) else acr_ws__parse_headers_loop(block, hdr_start, blen, {}))
            if ((path is None) or (hdrs is None)):
                acr_ws__send_upgrade_reject(fd, "HTTP/1.1 400 Bad Request\r\n", "Bad WebSocket Upgrade Request", wr_tmo)
                return None
            elif (not al_equal(al_map_get_or(hdrs, "sec-websocket-version", ""), "13")):
                acr_ws__send_upgrade_reject(fd, "HTTP/1.1 426 Upgrade Required\r\nSec-WebSocket-Version: 13\r\n", "Unsupported WebSocket Version", wr_tmo)
                return None
            elif (not (al_truthy(acr_ws__ws_valid_host_p(al_map_get_or(hdrs, "host", ""))) and
                al_truthy(acr_ws__header_has_token_ci(al_map_get_or(hdrs, "upgrade", ""), "websocket")) and
                al_truthy(acr_ws__header_has_token_ci(al_map_get_or(hdrs, "connection", ""), "upgrade")) and
                al_truthy(acr_ws__ws_valid_client_key_p(al_map_get_or(hdrs, "sec-websocket-key", ""))))):
                acr_ws__send_upgrade_reject(fd, "HTTP/1.1 400 Bad Request\r\n", "Missing or Invalid WebSocket Headers", wr_tmo)
                return None
            else:
                accept = acr_ws__acr_ws_accept_key(hdrs.get("sec-websocket-key"))
                resp = ("HTTP/1.1 101 Switching Protocols\r\n" + "Upgrade: websocket\r\n" + "Connection: Upgrade\r\n" + "Sec-WebSocket-Accept: " + accept + "\r\n\r\n")
                if (not al_truthy(acr_ws__tcp_write_all(fd, resp, wr_tmo))):
                    return None
                else:
                    return acr_ws__ws_make_conn(fd, None, opts, rest, path, hdrs, owner)

# Upgrade an already-accepted TCP socket fd via RFC 6455 HTTP/1.1 Upgrade handshake.
# Returns WsConn on success, or sends 400/426 and returns nil on invalid handshake.
# !caps: (!io !fs-ro !actors)
def acr_ws__acr_ws_upgrade(fd: int, opts: AcrWs__WsOpts) -> AcrWs__WsConn | None:
    return acr_ws__ws_upgrade_impl(fd, opts, None)

# Validate HTTP/1.1 101 Switching Protocols response status line.
# local
def acr_ws__ws_status_101_p(line: str) -> bool:
    sp1 = bytes_find_byte(line, 0, 32)
    if (sp1 <= 0):
        return None
    else:
        ver = al_sub(line, 0, sp1)
        sp2 = bytes_find_byte(line, al_wrap((sp1 + 1)), 32)
        code = (
            al_sub(line, al_wrap((sp1 + 1)), sp2)
            if (sp2 >= 0)
            else al_sub(line, al_wrap((sp1 + 1)), al_len(line))
        )
        return (al_equal(ver, "HTTP/1.1") and al_equal(code, "101"))

# Connect as a WebSocket client to host:port at path with custom WsOpts.
# Generates a cryptographic 16-byte Sec-WebSocket-Key and verifies 101 + Sec-WebSocket-Accept exact match.
# !caps: (!io !fs-ro !actors)
def acr_ws__acr_ws_connect_opts(host: str, port: int, path: str, opts: AcrWs__WsOpts) -> AcrWs__WsConn | None:
    req_path = (path if (al_len(path) > 0) else "/")
    rd_tmo = acr_ws__wsopts_read_timeout_ms(opts)
    wr_tmo = acr_ws__wsopts_write_timeout_ms(opts)
    if (not (al_truthy(acr_ws__wire_atom_p(host)) and al_truthy(acr_ws__wire_atom_p(req_path)))):
        return None
    else:
        fd = net.acr_tcp_connect_opt(host, port, rd_tmo)
        if (fd is None):
            return None
        else:
            nonce16 = acr_ws__acr_ws_rand_bytes(16)
            ws_key = acr_ws__acr_ws_base64_encode(nonce16)
            expected_accept = acr_ws__acr_ws_accept_key(ws_key)
            req = ("GET " + req_path + " HTTP/1.1\r\n" + "Host: " + host + ":" + str(port) + "\r\n" + "Upgrade: websocket\r\n" + "Connection: Upgrade\r\n" + "Sec-WebSocket-Key: " + ws_key + "\r\n" + "Sec-WebSocket-Version: 13\r\n\r\n")
            if (not al_truthy(acr_ws__tcp_write_all(fd, req, wr_tmo))):
                net.acr_tcp_close(fd)
                return None
            else:
                match acr_ws__read_http_hdr_block(fd, "", 16384, rd_tmo, 0):
                    case AcrWs__WsHdrErr(_, _):
                        net.acr_tcp_close(fd)
                        return None
                    case AcrWs__WsHdrOk(block, rest):
                        blen = al_len(block)
                        first_crlf = string_find(block, "\r\n", 0)
                        sline = (al_sub(block, 0, first_crlf) if (first_crlf >= 0) else block)
                        hdr_start = (al_wrap((first_crlf + 2)) if (first_crlf >= 0) else blen)
                        hdrs = (
                            acr_ws__parse_headers_loop(block, hdr_start, blen, {})
                            if (al_truthy(acr_ws__head_framing_ok_p(block)) and al_truthy(acr_ws__ws_status_101_p(sline)))
                            else None
                        )
                        if ((not (hdrs is None)) and
                            al_truthy(acr_ws__header_has_token_ci(al_map_get_or(hdrs, "upgrade", ""), "websocket")) and
                            al_truthy(acr_ws__header_has_token_ci(al_map_get_or(hdrs, "connection", ""), "upgrade")) and
                            (not ("sec-websocket-protocol" in hdrs)) and
                            (not ("sec-websocket-extensions" in hdrs)) and
                            al_truthy(acr_ws__bytes_ct_eq(al_map_get_or(hdrs, "sec-websocket-accept", ""), expected_accept))):
                            return acr_ws__ws_make_conn(fd, True, opts, rest, req_path, hdrs, None)
                        else:
                            net.acr_tcp_close(fd)
                            return None

# Connect as a WebSocket client to host:port at path using default WsOpts.
# !caps: (!io !fs-ro !actors)
def acr_ws__acr_ws_connect(host: str, port: int, path: str) -> AcrWs__WsConn | None:
    return acr_ws__acr_ws_connect_opts(host, port, path, acr_ws__acr_ws_default_opts())

# Send a complete RFC 6455 text frame (opcode 0x1, FIN=1), rejecting invalid UTF-8 and returning t on success.
# !caps: !actors
def acr_ws__acr_ws_send_text(conn: AcrWs__WsConn, text: str) -> bool:
    if (not al_truthy(acr_ws__ws_valid_utf8_p(text))):
        return None
    else:
        return acr_ws__writer_send_frame(acr_ws__wsconn_writer(conn), 1, True, text)

# Send a complete RFC 6455 binary frame (opcode 0x2, FIN=1), returning t on success.
# !caps: !actors
def acr_ws__acr_ws_send_binary(conn: AcrWs__WsConn, data: str) -> bool:
    return acr_ws__writer_send_frame(acr_ws__wsconn_writer(conn), 2, True, data)

# Send an individual data or continuation frame (opcode 0x0/0x1/0x2, explicit fin flag).
# !caps: !actors
def acr_ws__acr_ws_send_fragment(conn: AcrWs__WsConn, opcode: int, fin: bool, payload: str) -> bool:
    if (not (al_num_eq(opcode, 0) or al_num_eq(opcode, 1) or al_num_eq(opcode, 2))):
        return None
    elif (al_num_eq(opcode, 1) and al_truthy(fin) and (not al_truthy(acr_ws__ws_valid_utf8_p(payload)))):
        return None
    else:
        return acr_ws__writer_send_frame(acr_ws__wsconn_writer(conn), opcode, fin, payload)

# Send an RFC 6455 Ping control frame (opcode 0x9, payload <= 125 bytes), returning t on success.
# !caps: !actors
def acr_ws__acr_ws_ping(conn: AcrWs__WsConn, payload: str) -> bool:
    if (al_len(payload) > 125):
        return None
    else:
        return acr_ws__writer_send_frame(acr_ws__wsconn_writer(conn), 9, True, payload)

# Discard reader answers left over from an earlier call; receives are synchronous, so none are current.
# local
# !caps: !actors
def acr_ws__ws_flush_read_answers() -> bool:
    __xar_msg = recv_timeout(0)  # recv-match
    if __xar_msg is None:
        return True
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrWs__WsReadAns(_, _):
                return acr_ws__ws_flush_read_answers()

# Retire a reader that missed its answer deadline: kill it, wait for its 'down so it can send nothing
# more, then drop any answer it sent meanwhile, so a late answer can never satisfy a later receive.
# local
# !caps: !actors
def acr_ws__ws_abandon_reader(reader: Pid[AcrWs__WsReaderCmd]) -> bool:
    monitor(reader)
    sup.exit_actor(reader, sym("kill"))
    __xar_msg = recv_timeout(1000)  # recv-match
    if __xar_msg is None:
        None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case [_xa_m0, p, _] if (_xa_m0 == sym("down") and al_equal(p, reader)):
                True
    return acr_ws__ws_flush_read_answers()

# Receive the next WebSocket message with explicit timeout-ms (handling fragmentation and Ping->Pong).
# Returns WsMessage on data/pong/close/protocol-error, or nil on EOF/timeout. A reader that does not
# answer within timeout-ms + 5 s is killed, so the connection then reads as closed.
# !caps: !actors
def acr_ws__acr_ws_recv_timeout(conn: AcrWs__WsConn, timeout_ms: int) -> AcrWs__WsMessage | None:
    me = self()
    reader = acr_ws__wsconn_reader(conn)
    acr_ws__ws_flush_read_answers()
    send(reader, AcrWs__WsReadMsg(me, timeout_ms))
    if (timeout_ms < 0):
        __xar_msg = recv()  # recv-match
        match __xar_msg:
            case AcrWs__WsReadAns(from_, msg) if al_equal(from_, reader):
                return msg
    else:
        __xar_msg = recv_timeout(al_wrap((timeout_ms + 5000)))  # recv-match
        if __xar_msg is None:
            acr_ws__ws_abandon_reader(reader)
            return None
        else:
            __xar_m = __xar_msg[1]
            match __xar_m:
                case AcrWs__WsReadAns(from_, msg) if al_equal(from_, reader):
                    return msg

# Receive the next WebSocket message using the connection's configured read timeout.
# !caps: !actors
def acr_ws__acr_ws_recv(conn: AcrWs__WsConn) -> AcrWs__WsMessage | None:
    return acr_ws__acr_ws_recv_timeout(conn, acr_ws__wsconn_timeout_ms(conn))

# Abandon a wedged Close handshake: kill the reader (and with it any TLS pump) and queue WsWriterStop,
# which the writer runs as soon as its bounded in-progress write returns, closing the socket exactly once.
# local
# !caps: !actors
def acr_ws__ws_force_teardown(conn: AcrWs__WsConn) -> bool:
    me = self()
    writer = acr_ws__wsconn_writer(conn)
    reader = acr_ws__wsconn_reader(conn)
    sup.exit_actor(reader, sym("kill"))
    send(writer, AcrWs__WsWriterStop(me))
    __xar_msg = recv_timeout(1000)  # recv-match
    if __xar_msg is None:
        None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case [_xa_m0, p, _] if (_xa_m0 == sym("down") and al_equal(p, reader)):
                True
    return acr_ws__ws_flush_read_answers()

# Perform a clean, idempotent RFC 6455 Close handshake (validating UTF-8 reason and wire close code),
# stop helper actors, drain monitor notices, and close fd. Returns nil for an invalid code/reason or
# when the writer could not finish within 5 s (the connection is then torn down forcibly).
# !caps: !actors
def acr_ws__acr_ws_close(conn: AcrWs__WsConn, code: int, reason: str) -> bool:
    if ((not al_truthy(acr_ws__ws_valid_utf8_p(reason))) or
        ((code <= 0) and (al_len(reason) > 0)) or
        ((code > 0) and (not al_truthy(acr_ws__ws_valid_close_code_p(code))))):
        return None
    else:
        me = self()
        writer = acr_ws__wsconn_writer(conn)
        reader = acr_ws__wsconn_reader(conn)
        acr_ws__ws_flush_read_answers()
        acr_ws__ws_flush_write_acks()
        monitor(writer)
        monitor(reader)
        send(writer, AcrWs__WsWriteClose(me, code, reason, None))
        w_state = (
            lambda __xar_msg:
                (
                    sym("timeout")
                    if (__xar_msg is None)
                    else (
                        lambda __xar_m:
                            (
                                (lambda from_, already: (sym("already") if al_truthy(already) else sym("sent")))(__xar_m.from_, __xar_m.already_closed)
                                if (isinstance(__xar_m, AcrWs__WsWriteAck) and (lambda from_, already: al_equal(from_, writer))(__xar_m.from_, __xar_m.already_closed))
                                else (
                                    (lambda p: sym("dead"))(head(tail(__xar_m)))
                                    if ((is_pair(__xar_m) and al_equal(head(__xar_m), sym("down")) and (is_pair(tail(__xar_m)) and True and (is_pair(tail(tail(__xar_m))) and True and (tail(tail(tail(__xar_m))) is None)))) and (lambda p: al_equal(p, writer))(head(tail(__xar_m))))
                                    else None
                                )
                            )
                    )(__xar_msg[1])
                )
        )(recv_timeout(5000))
        if al_eq(w_state, sym("dead")):
            __xar_msg = recv_timeout(50)  # recv-match
            if __xar_msg is None:
                True
            else:
                __xar_m = __xar_msg[1]
                match __xar_m:
                    case [_xa_m0, p, _] if (_xa_m0 == sym("down") and al_equal(p, reader)):
                        True
            return True
        elif al_eq(w_state, sym("timeout")):
            acr_ws__ws_force_teardown(conn)
            return None
        else:
            if al_eq(w_state, sym("sent")):
                send(reader, AcrWs__WsReaderDrainClose(me, 500))
            else:
                send(reader, AcrWs__WsReaderStop(me))
            answered = (
                lambda __xar_msg:
                    (
                        None
                        if (__xar_msg is None)
                        else (
                            lambda __xar_m:
                                (
                                    (lambda from_: True)(__xar_m.from_)
                                    if (isinstance(__xar_m, AcrWs__WsReadAns) and (lambda from_: al_equal(from_, reader))(__xar_m.from_))
                                    else (
                                        (lambda p: True)(head(tail(__xar_m)))
                                        if ((is_pair(__xar_m) and al_equal(head(__xar_m), sym("down")) and (is_pair(tail(__xar_m)) and True and (is_pair(tail(tail(__xar_m))) and True and (tail(tail(tail(__xar_m))) is None)))) and (lambda p: al_equal(p, reader))(head(tail(__xar_m))))
                                        else None
                                    )
                                )
                        )(__xar_msg[1])
                    )
            )(recv_timeout(1500))
            if al_truthy(answered):
                None
            else:
                sup.exit_actor(reader, sym("kill"))
            send(writer, AcrWs__WsWriterStop(me))
            __xar_msg = recv_timeout(2000)  # recv-match
            if __xar_msg is None:
                None
            else:
                __xar_m = __xar_msg[1]
                match __xar_m:
                    case AcrWs__WsWriteAck(from_, _, _) if al_equal(from_, writer):
                        True
                    case [_xa_m0, p, _] if (_xa_m0 == sym("down") and al_equal(p, writer)):
                        True
            __xar_msg = recv_timeout(200)  # recv-match
            if __xar_msg is None:
                None
            else:
                __xar_m = __xar_msg[1]
                match __xar_m:
                    case [_xa_m0, p, _] if (_xa_m0 == sym("down") and al_equal(p, writer)):
                        True
            __xar_msg = recv_timeout(200)  # recv-match
            if __xar_msg is None:
                None
            else:
                __xar_m = __xar_msg[1]
                match __xar_m:
                    case [_xa_m0, p, _] if (_xa_m0 == sym("down") and al_equal(p, reader)):
                        True
            acr_ws__ws_flush_read_answers()
            return True

# Per-connection green actor: performs Upgrade handshake, invokes user handler, and cleans up.
# local
# !caps: (!io !fs-ro !actors !e)
def acr_ws__ws_conn_actor[R](cfd: int, handler: Callable[[AcrWs__WsConn], R], opts: AcrWs__WsOpts, reaper: Pid[AcrWs__WsReaperMsg]) -> str:
    conn = acr_ws__ws_upgrade_impl(cfd, opts, self())
    if (conn is None):
        net.acr_tcp_close(cfd)
        send(reaper, AcrWs__WsReaperClosed(self()))
        return sym("bad-upgrade")
    else:
        send(reaper, AcrWs__WsReaperTrack(self(), acr_ws__wsconn_writer(conn), acr_ws__wsconn_reader(conn)))
        handler(conn)
        acr_ws__acr_ws_close(conn, 1000, "")
        send(reaper, AcrWs__WsReaperClosed(self()))
        return sym("ok")

# Cleanly close socket fd and terminate helper actors when a WebSocket connection actor crashes.
# local
# !caps: (!io !actors)
def acr_ws__ws_reaper_cleanup(tr: AcrWs__WsConnTrack) -> bool:
    w = acr_ws__wsconntrack_writer(tr)
    r = acr_ws__wsconntrack_reader(tr)
    net.acr_tcp_close(acr_ws__wsconntrack_cfd(tr))
    if (not (r is None)):
        sup.exit_actor(r, sym("kill"))
    if (not (w is None)):
        sup.exit_actor(w, sym("kill"))
    return True

# Close every active connection socket, monitor helper actors, kill all active actors, and return the
# grouped set of handles still owing a 'down notice.
# local
# !caps: (!io !actors)
def acr_ws__ws_reaper_kill_all(active: dict[Pid[AcrWs__WsConnReply], AcrWs__WsConnTrack], pids: list[Pid[AcrWs__WsConnReply]], pending: AcrWs__WsPendingDowns) -> AcrWs__WsPendingDowns:
    if (pids is None):
        return pending
    else:
        cpid = head(pids)
        tr = active.get(cpid)
        w = acr_ws__wsconntrack_writer(tr)
        r = acr_ws__wsconntrack_reader(tr)
        p1 = acr_ws__make_wspendingdowns(
            map_put(acr_ws__wspendingdowns_conns(pending), cpid, True),
            acr_ws__wspendingdowns_writers(pending),
            acr_ws__wspendingdowns_readers(pending)
        )
        p2 = (
            (monitor(r), acr_ws__make_wspendingdowns(
                acr_ws__wspendingdowns_conns(p1),
                acr_ws__wspendingdowns_writers(p1),
                map_put(acr_ws__wspendingdowns_readers(p1), r, True)
            ))[-1]
            if (not (r is None))
            else p1
        )
        p3 = (
            (monitor(w), acr_ws__make_wspendingdowns(
                acr_ws__wspendingdowns_conns(p2),
                map_put(acr_ws__wspendingdowns_writers(p2), w, True),
                acr_ws__wspendingdowns_readers(p2)
            ))[-1]
            if (not (w is None))
            else p2
        )
        net.acr_tcp_close(acr_ws__wsconntrack_cfd(tr))
        sup.exit_actor(cpid, sym("kill"))
        if (not (r is None)):
            sup.exit_actor(r, sym("kill"))
        if (not (w is None)):
            sup.exit_actor(w, sym("kill"))
        return acr_ws__ws_reaper_kill_all(active, tail(pids), p3)

# Count of killed actors still owing a 'down notice across all three protocol maps.
# local
def acr_ws__ws_pending_downs_count(pending: AcrWs__WsPendingDowns) -> int:
    return al_wrap((al_len(acr_ws__wspendingdowns_conns(pending)) + al_wrap((al_len(acr_ws__wspendingdowns_writers(pending)) + al_len(acr_ws__wspendingdowns_readers(pending))))))

# Wait for 'down from every killed connection/reader/writer actor (or deadline), cleaning up late arrivals.
# local
# !caps: (!io !actors)
def acr_ws__ws_reaper_await_downs(pending: AcrWs__WsPendingDowns, deadline_ns: int) -> bool:
    if al_num_eq(acr_ws__ws_pending_downs_count(pending), 0):
        return True
    else:
        rem_ms = al_div((deadline_ns - sys_time_ns()), 1000000)
        if (rem_ms <= 0):
            return None
        else:
            __xar_msg = recv_timeout(rem_ms)  # recv-match
            if __xar_msg is None:
                return None
            else:
                __xar_m = __xar_msg[1]
                match __xar_m:
                    case [_xa_m0, p, _] if _xa_m0 == sym("down"):
                        return acr_ws__ws_reaper_await_downs((
                            (
                                lambda cm, wm, rm:
                                    acr_ws__make_wspendingdowns(
                                        (map_del(cm, p) if (p in cm) else cm),
                                        (map_del(wm, p) if (p in wm) else wm),
                                        (map_del(rm, p) if (p in rm) else rm)
                                    )
                            )(acr_ws__wspendingdowns_conns(pending), acr_ws__wspendingdowns_writers(pending), acr_ws__wspendingdowns_readers(pending))
                            if al_truthy(pidp(p))
                            else pending
                        ), deadline_ns)
                    case AcrWs__WsReaperTrack(_, writer, reader):
                        monitor(reader)
                        monitor(writer)
                        sup.exit_actor(reader, sym("kill"))
                        sup.exit_actor(writer, sym("kill"))
                        return acr_ws__ws_reaper_await_downs(acr_ws__make_wspendingdowns(
                            acr_ws__wspendingdowns_conns(pending),
                            map_put(acr_ws__wspendingdowns_writers(pending), writer, True),
                            map_put(acr_ws__wspendingdowns_readers(pending), reader, True)
                        ), deadline_ns)
                    case AcrWs__WsReaperAccept(cfd):
                        net.acr_tcp_close(cfd)
                        return acr_ws__ws_reaper_await_downs(pending, deadline_ns)

# Connection spawner & crash-cleanup reaper for supervised WebSocket servers.
# local
# !caps: (!io !fs-ro !actors !e)
def acr_ws__ws_reaper_loop[R](handler: Callable[[AcrWs__WsConn], R], opts: AcrWs__WsOpts, reaper_self: Pid[AcrWs__WsReaperMsg], active: dict[Pid[AcrWs__WsConnReply], AcrWs__WsConnTrack]) -> str:
    __xar_msg = recv()  # recv-match
    match __xar_msg:
        case [_xa_m0, cpid, reason] if _xa_m0 == sym("down"):
            if (al_truthy(pidp(cpid)) and (cpid in active)):
                if (not al_eq(reason, sym("normal"))):
                    acr_ws__ws_reaper_cleanup(active.get(cpid))
                return acr_ws__ws_reaper_loop(handler, opts, reaper_self, map_del(active, cpid))
            else:
                return acr_ws__ws_reaper_loop(handler, opts, reaper_self, active)
        case AcrWs__WsReaperAccept(cfd):
            cpid = spawn((lambda : acr_ws__ws_conn_actor(cfd, handler, opts, reaper_self)), None)
            monitor(cpid)
            return acr_ws__ws_reaper_loop(handler, opts, reaper_self, map_put(active, cpid, acr_ws__make_wsconntrack(cfd, None, None)))
        case AcrWs__WsReaperTrack(cpid, writer, reader):
            if (cpid in active):
                tr = active.get(cpid)
                return acr_ws__ws_reaper_loop(handler, opts, reaper_self, map_put(active, cpid, acr_ws__make_wsconntrack(acr_ws__wsconntrack_cfd(tr), writer, reader)))
            else:
                return acr_ws__ws_reaper_loop(handler, opts, reaper_self, active)
        case AcrWs__WsReaperClosed(cpid):
            return acr_ws__ws_reaper_loop(handler, opts, reaper_self, (map_del(active, cpid) if (cpid in active) else active))
        case AcrWs__WsReaperStop(reply_to):
            pending = acr_ws__ws_reaper_kill_all(active, map_keys(active), acr_ws__make_wspendingdowns({}, {}, {}))
            acr_ws__ws_reaper_await_downs(pending, (sys_time_ns() + 2000000000))
            send(reply_to, AcrWs__WsReaperStopped(reaper_self))
            return sym("stopped")
        case _:
            return acr_ws__ws_reaper_loop(handler, opts, reaper_self, active)

# Supervised TCP accept loop forwarding each accepted socket to the WebSocket reaper.
# local
# !caps: (!io !actors)
def acr_ws__ws_accept_loop(lfd: int, reaper: Pid[AcrWs__WsReaperMsg], poll_ms: int) -> str:
    cfd = net.acr_tcp_accept_opt(lfd, poll_ms)
    if (not (cfd is None)):
        send(reaper, AcrWs__WsReaperAccept(cfd))
    return acr_ws__ws_accept_loop(lfd, reaper, poll_ms)

# Start a supervised green-actor WebSocket server on port (0 = ephemeral) with custom WsOpts.
# !caps: (!io !fs-ro !actors !e)
def acr_ws__acr_ws_serve_opts[R](port: int, handler: Callable[[AcrWs__WsConn], R], opts: AcrWs__WsOpts) -> AcrWs__WsServer | None:
    lp = net.acr_tcp_listen_opt(port)
    if (lp is None):
        return None
    else:
        lfd = head(lp)
        bound_port = tail(lp)
        poll_ms = acr_ws__wsopts_accept_poll_ms(opts)
        reaper = spawn((lambda : acr_ws__ws_reaper_loop(handler, opts, self(), {})), None)
        specs = [sup.acr_child_spec(sym("ws-listener"), (lambda : acr_ws__ws_accept_loop(lfd, reaper, poll_ms)))]
        sup_pid: Pid[AcrWs__WsSupCmd] = sup.start_supervisor_typed_opts(sym("one-for-one"), specs, 100, 60)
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
        return acr_ws__make_wsserver(lfd, bound_port, sup_pid, reaper)

# Start a supervised green-actor WebSocket server on port (0 = ephemeral) with default WsOpts.
# !caps: (!io !fs-ro !actors !e)
def acr_ws__acr_ws_serve[R](port: int, handler: Callable[[AcrWs__WsConn], R]) -> AcrWs__WsServer | None:
    return acr_ws__acr_ws_serve_opts(port, handler, acr_ws__acr_ws_default_opts())

# Return the bound TCP port number of a running WebSocket server.
def acr_ws__acr_ws_port(srv: AcrWs__WsServer) -> int:
    return acr_ws__wsserver_port(srv)

# Cleanly stop a running WebSocket server: stop supervisor, close listener socket, stop reaper.
# !caps: (!io !actors)
def acr_ws__acr_ws_stop(srv: AcrWs__WsServer) -> bool:
    sup_pid = acr_ws__wsserver_sup(srv)
    lfd = acr_ws__wsserver_lfd(srv)
    reaper = acr_ws__wsserver_reaper(srv)
    me = self()
    send(sup_pid, cons(sym("stop"), cons(me, None)))
    net.acr_tcp_close(lfd)
    __xar_msg = recv_timeout(5000)  # recv-match
    if __xar_msg is None:
        sym("timeout")
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case [_xa_m0, p] if (_xa_m0 == sym("sup-stopped") and al_equal(p, sup_pid)):
                sym("ok")
    send(reaper, AcrWs__WsReaperStop(me))
    __xar_msg = recv_timeout(5000)  # recv-match
    if __xar_msg is None:
        sym("timeout")
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrWs__WsReaperStopped(p) if al_equal(p, reaper):
                sym("ok")
    return True

# Result of reading an HTTP Upgrade header block from a TLS stream; both carry the latest TLS state.
@dataclass(frozen=True)
class AcrWs__WssTlsHdrOk:
    tconn: tls.Tlsconnection
    block: str
    rest: str

@dataclass(frozen=True)
class AcrWs__WssTlsHdrErr:
    tconn: tls.Tlsconnection
    tag: str
    detail: str

AcrWs__WssTlsHdr = AcrWs__WssTlsHdrOk | AcrWs__WssTlsHdrErr

# Result of parsing one WebSocket frame from buffered plaintext: bytes still needed past the offset,
# a complete frame and the bytes it used, or a protocol error with its close code.
@dataclass(frozen=True)
class AcrWs__WssParseNeed:
    need: int

@dataclass(frozen=True)
class AcrWs__WssParseFrame:
    fin: bool
    opcode: int
    payload: str
    used: int

@dataclass(frozen=True)
class AcrWs__WssParseErr:
    code: int
    detail: str

AcrWs__WssParse = AcrWs__WssParseNeed | AcrWs__WssParseFrame | AcrWs__WssParseErr

# Messages accepted by a WSS TLS pump actor: credits returned by the reader as it consumes chunks.
@dataclass(frozen=True)
class AcrWs__WssPumpCredit:
    n: int

AcrWs__WssPumpCmd = AcrWs__WssPumpCredit

# WSS reader buffering state: plaintext buf from off, unjoined chunks (newest first) with their byte
# count, bytes needed for progress, fragmented-message reassembly, pump EOF / terminal flags, and the
# auto-Pong window: whether a Pong awaits the writer's acknowledgement, and the latest unanswered Ping.
@dataclass(frozen=True)
class AcrWs__WssRd:
    buf: str
    off: int
    pend: list[str]
    pend_len: int
    need: int
    frag_op: int
    frag_len: int
    frag_parts: list[str]
    frag_count: int
    eof: bool
    closed: bool
    pong_out: bool
    pong_pend: str | None

# One reader step: the updated buffering state and the message to deliver (nil on timeout or EOF).
@dataclass(frozen=True)
class AcrWs__WssRdOut:
    st: AcrWs__WssRd
    msg: AcrWs__WsMessage | None

# Extract the underlying TCP socket descriptor from a TLSConnection.
# local
def acr_ws__wss_tls_fd(conn: tls.Tlsconnection) -> int:
    __xar_m = conn
    if False:
        return f
    else:
        return None

# Traffic secret protecting records this endpoint receives; it changes whenever the peer's KeyUpdate
# is applied, which lets the pump notice an update the writer may owe.
# local
def acr_ws__wss_peer_secret(conn: tls.Tlsconnection) -> str:
    __xar_m = conn
    if False:
        if al_truthy(client):
            return s_secret
        else:
            return c_secret
    else:
        return None

# True when the TLS state records that this endpoint owes the peer a KeyUpdate.
# local
def acr_ws__wss_update_owed_p(conn: tls.Tlsconnection) -> bool:
    return tls.acr_tls_update_owed(conn)

# Write complete plaintext data through TLS, returning the updated connection or nil (socket closed).
# local
# !caps: !io
def acr_ws__wss_tls_write_all(conn: tls.Tlsconnection, data: str) -> tls.Tlsconnection | None:
    return tls.acr_tls_write(conn, data)

# Milliseconds left before an absolute deadline (at least 1 while time remains, 0 once expired).
# local
# !caps: !io
def acr_ws__wss_ms_left(deadline_ns: int) -> int:
    left = (deadline_ns - sys_time_ns())
    if (left <= 0):
        return 0
    else:
        return (al_div(left, 1000000) + 1)

# Absolute deadline for a relative timeout, or -1 for an infinite (negative) timeout.
# local
# !caps: !io
def acr_ws__wss_deadline(timeout_ms: int) -> int:
    if (timeout_ms < 0):
        return -1
    else:
        return (sys_time_ns() + (timeout_ms * 1000000))

# Read HTTP headers from TLS until "\r\n\r\n" (bounded by max-bytes and one absolute deadline). A nil
# TLS read is terminal, so every error returns the latest state for the caller to close.
# local
# !caps: !io
def acr_ws__wss_tls_read_http_hdr(conn: tls.Tlsconnection, buf: str, max_bytes: int, deadline_ns: int, scan_from: int, empty_budget: int) -> AcrWs__WssTlsHdr:
    blen = al_len(buf)
    idx = (-1 if al_num_eq(blen, 0) else string_find(buf, "\r\n\r\n", scan_from))
    if (idx >= 0):
        if (idx > max_bytes):
            return AcrWs__WssTlsHdrErr(conn, sym("too-large"), "header too large")
        else:
            after = al_wrap((idx + 4))
            return AcrWs__WssTlsHdrOk(
                conn,
                al_sub(buf, 0, idx),
                ("" if al_num_eq(after, blen) else al_sub(buf, after, blen))
            )
    elif (blen >= al_wrap((max_bytes + 4))):
        return AcrWs__WssTlsHdrErr(conn, sym("too-large"), "header too large")
    else:
        ms = acr_ws__wss_ms_left(deadline_ns)
        if (ms <= 0):
            return AcrWs__WssTlsHdrErr(conn, sym("timeout"), "header read timeout")
        else:
            rd = tls.acr_tls_read(conn, ms)
            if (rd is None):
                return AcrWs__WssTlsHdrErr(conn, sym("eof"), "tls read failed")
            elif (not stringp(tail(rd))):
                return AcrWs__WssTlsHdrErr(head(rd), sym("eof"), "unexpected eof in headers")
            elif al_num_eq(al_len(tail(rd)), 0):
                if (empty_budget <= 0):
                    return AcrWs__WssTlsHdrErr(head(rd), sym("eof"), "empty record flood")
                else:
                    return acr_ws__wss_tls_read_http_hdr(head(rd), buf, max_bytes, deadline_ns, scan_from, al_wrap((empty_budget - 1)))
            else:
                return acr_ws__wss_tls_read_http_hdr(head(rd), (buf + tail(rd)), max_bytes, deadline_ns, (al_wrap((blen - 3)) if (blen > 3) else 0), 32)

# Finish parsing once header and payload length are known: wait for the whole frame, then unmask it.
# local
def acr_ws__wss_parse_body(buf: str, off: int, n: int, fin: bool, opcode: int, masked: bool, hlen: int, plen: int) -> AcrWs__WssParse:
    mlen = (4 if al_truthy(masked) else 0)
    total = al_wrap((al_wrap((hlen + mlen)) + plen))
    if (n < total):
        return AcrWs__WssParseNeed(total)
    else:
        pstart = al_wrap((off + al_wrap((hlen + mlen))))
        return AcrWs__WssParseFrame(
            fin,
            opcode,
            (
                acr_ws__ws_unmask(buf, pstart, plen, al_wrap((off + hlen)))
                if al_truthy(masked)
                else al_sub(buf, pstart, al_wrap((pstart + plen)))
            ),
            total
        )

# Parse and validate one RFC 6455 frame at buf[off..]: RSV, opcode, control-frame FIN and length,
# mask direction, minimal length encoding, and max-frame-bytes, reporting errors as soon as known.
# local
def acr_ws__wss_parse_frame(buf: str, off: int, is_client: bool, max_frame_bytes: int) -> AcrWs__WssParse:
    n = al_wrap((al_len(buf) - off))
    if (n < 2):
        return AcrWs__WssParseNeed(2)
    else:
        b0 = al_at(buf, off)
        b1 = al_at(buf, al_wrap((off + 1)))
        fin = al_bool((not al_num_eq((b0 & 128), 0)))
        rsv = (b0 & 112)
        opcode = (b0 & 15)
        masked = al_bool((not al_num_eq((b1 & 128), 0)))
        len7 = (b1 & 127)
        is_ctrl = al_bool((opcode >= 8))
        hlen = (4 if al_num_eq(len7, 126) else (10 if al_num_eq(len7, 127) else 2))
        if (not al_num_eq(rsv, 0)):
            return AcrWs__WssParseErr(1002, "non-zero RSV bits")
        elif (not al_truthy(acr_ws__ws_valid_opcode_p(opcode))):
            return AcrWs__WssParseErr(1002, "unsupported opcode")
        elif (al_truthy(is_ctrl) and (not al_truthy(fin))):
            return AcrWs__WssParseErr(1002, "fragmented control frame")
        elif (al_truthy(is_ctrl) and (len7 > 125)):
            return AcrWs__WssParseErr(1002, "control frame payload > 125")
        elif ((not al_truthy(is_client)) and (not al_truthy(masked))):
            return AcrWs__WssParseErr(1002, "unmasked client frame")
        elif (al_truthy(is_client) and al_truthy(masked)):
            return AcrWs__WssParseErr(1002, "masked server frame")
        elif (len7 <= 125):
            if (len7 > max_frame_bytes):
                return AcrWs__WssParseErr(1009, "frame exceeds max-frame-bytes")
            else:
                return acr_ws__wss_parse_body(buf, off, n, fin, opcode, masked, 2, len7)
        elif (n < hlen):
            return AcrWs__WssParseNeed(hlen)
        elif al_num_eq(len7, 126):
            plen = acr_ws__u16_be_at(buf, al_wrap((off + 2)))
            if (plen < 126):
                return AcrWs__WssParseErr(1002, "non-minimal 16-bit payload length")
            elif (plen > max_frame_bytes):
                return AcrWs__WssParseErr(1009, "frame exceeds max-frame-bytes")
            else:
                return acr_ws__wss_parse_body(buf, off, n, fin, opcode, masked, 4, plen)
        else:
            hi = acr_ws__u32_be_at(buf, al_wrap((off + 2)))
            lo = acr_ws__u32_be_at(buf, al_wrap((off + 6)))
            max_hi = (max_frame_bytes >> 32)
            max_lo = (max_frame_bytes & 4294967295)
            if (not al_num_eq((hi & 2147483648), 0)):
                return AcrWs__WssParseErr(1002, "64-bit payload length has MSB set")
            elif (al_num_eq(hi, 0) and (lo < 65536)):
                return AcrWs__WssParseErr(1002, "non-minimal 64-bit payload length")
            elif ((hi > max_hi) or (al_num_eq(hi, max_hi) and (lo > max_lo))):
                return AcrWs__WssParseErr(1009, "frame exceeds max-frame-bytes")
            else:
                return acr_ws__wss_parse_body(buf, off, n, fin, opcode, masked, 10, (al_wrap((hi << 32)) | lo))

# Maximum frames (including empty continuations) in one fragmented message.
# local
def acr_ws__wss_max_fragments() -> int:
    return 65536

# Plaintext chunks the pump may forward before it must wait for reader credit.
# local
def acr_ws__wss_pump_window() -> int:
    return 16

# Fresh reader state holding the plaintext left over from the HTTP upgrade.
# local
def acr_ws__wss_rd_init(leftover: str) -> AcrWs__WssRd:
    return acr_ws__make_wssrd(leftover, 0, None, 0, 2, 0, 0, None, 0, None, None, None, None)

# Copy a reader state with new buffer position, need, and fragment state.
# local
def acr_ws__wss_rd_with(st: AcrWs__WssRd, buf: str, off: int, need: int, frag_op: int, frag_len: int, frag_parts: list[str], frag_count: int) -> AcrWs__WssRd:
    return acr_ws__make_wssrd(
        buf,
        off,
        acr_ws__wssrd_pend(st),
        acr_ws__wssrd_pend_len(st),
        need,
        frag_op,
        frag_len,
        frag_parts,
        frag_count,
        acr_ws__wssrd_eof(st),
        acr_ws__wssrd_closed(st),
        acr_ws__wssrd_pong_out(st),
        acr_ws__wssrd_pong_pend(st)
    )

# Terminal reader state: every buffer released and further reads answered with nil.
# local
def acr_ws__wss_rd_closed(st: AcrWs__WssRd) -> AcrWs__WssRd:
    return acr_ws__make_wssrd("", 0, None, 0, 2, 0, 0, None, 0, True, True, None, None)

# Join pending chunks onto the unread tail of buf in one copy.
# local
def acr_ws__wss_rd_compact(st: AcrWs__WssRd) -> AcrWs__WssRd:
    buf = acr_ws__wssrd_buf(st)
    tail_2 = al_sub(buf, acr_ws__wssrd_off(st), al_len(buf))
    return acr_ws__make_wssrd(
        bytes_concat(cons(tail_2, reverse(acr_ws__wssrd_pend(st)))),
        0,
        None,
        0,
        acr_ws__wssrd_need(st),
        acr_ws__wssrd_frag_op(st),
        acr_ws__wssrd_frag_len(st),
        acr_ws__wssrd_frag_parts(st),
        acr_ws__wssrd_frag_count(st),
        acr_ws__wssrd_eof(st),
        acr_ws__wssrd_closed(st),
        acr_ws__wssrd_pong_out(st),
        acr_ws__wssrd_pong_pend(st)
    )

# Queue one plaintext chunk from the pump without copying the buffer.
# local
def acr_ws__wss_rd_add_chunk(st: AcrWs__WssRd, chunk: str) -> AcrWs__WssRd:
    return acr_ws__make_wssrd(
        acr_ws__wssrd_buf(st),
        acr_ws__wssrd_off(st),
        cons(chunk, acr_ws__wssrd_pend(st)),
        al_wrap((acr_ws__wssrd_pend_len(st) + al_len(chunk))),
        acr_ws__wssrd_need(st),
        acr_ws__wssrd_frag_op(st),
        acr_ws__wssrd_frag_len(st),
        acr_ws__wssrd_frag_parts(st),
        acr_ws__wssrd_frag_count(st),
        acr_ws__wssrd_eof(st),
        acr_ws__wssrd_closed(st),
        acr_ws__wssrd_pong_out(st),
        acr_ws__wssrd_pong_pend(st)
    )

# Record that the pump finished (TLS EOF, close_notify, or a terminal TLS error).
# local
def acr_ws__wss_rd_set_eof(st: AcrWs__WssRd) -> AcrWs__WssRd:
    return acr_ws__make_wssrd(
        acr_ws__wssrd_buf(st),
        acr_ws__wssrd_off(st),
        acr_ws__wssrd_pend(st),
        acr_ws__wssrd_pend_len(st),
        acr_ws__wssrd_need(st),
        acr_ws__wssrd_frag_op(st),
        acr_ws__wssrd_frag_len(st),
        acr_ws__wssrd_frag_parts(st),
        acr_ws__wssrd_frag_count(st),
        True,
        acr_ws__wssrd_closed(st),
        acr_ws__wssrd_pong_out(st),
        acr_ws__wssrd_pong_pend(st)
    )

# Copy a reader state with a new auto-Pong window (in-flight flag and pending Ping payload).
# local
def acr_ws__wss_rd_pong(st: AcrWs__WssRd, out: bool, pending: str | None) -> AcrWs__WssRd:
    return acr_ws__make_wssrd(
        acr_ws__wssrd_buf(st),
        acr_ws__wssrd_off(st),
        acr_ws__wssrd_pend(st),
        acr_ws__wssrd_pend_len(st),
        acr_ws__wssrd_need(st),
        acr_ws__wssrd_frag_op(st),
        acr_ws__wssrd_frag_len(st),
        acr_ws__wssrd_frag_parts(st),
        acr_ws__wssrd_frag_count(st),
        acr_ws__wssrd_eof(st),
        acr_ws__wssrd_closed(st),
        out,
        pending
    )

# Queue a frame on the writer without waiting for its acknowledgement, so a backpressured writer cannot
# stretch a receive past its deadline; the acknowledgement comes back to this reader.
# local
# !caps: !actors
def acr_ws__wss_post_frame(writer: Pid[AcrWs__WsWriterCmd], opcode: int, payload: str) -> bool:
    me: Pid[AcrWs__WsWriterReply] = self()
    return send(writer, AcrWs__WsWriteFrame(me, opcode, True, payload))

# Answer a Ping. At most one Pong is in flight: while the writer has not acknowledged it, only the
# latest Ping payload is remembered (RFC 6455 5.5.3), so a Ping flood cannot queue unbounded Pong
# records on the writer or acknowledgements on this reader.
# local
# !caps: !actors
def acr_ws__wss_rd_queue_pong(st: AcrWs__WssRd, writer: Pid[AcrWs__WsWriterCmd], payload: str) -> AcrWs__WssRd:
    if al_truthy(acr_ws__wssrd_pong_out(st)):
        return acr_ws__wss_rd_pong(st, True, payload)
    else:
        acr_ws__wss_post_frame(writer, 10, payload)
        return acr_ws__wss_rd_pong(st, True, None)

# A writer acknowledgement retires the in-flight Pong: send the latest pending Ping's Pong, if any,
# or leave the window empty. Terminal states ignore it (only the Close acknowledgement remains).
# local
# !caps: !actors
def acr_ws__wss_rd_pong_acked(st: AcrWs__WssRd, writer: Pid[AcrWs__WsWriterCmd]) -> AcrWs__WssRd:
    pending = acr_ws__wssrd_pong_pend(st)
    if al_truthy(acr_ws__wssrd_closed(st)):
        return st
    elif (pending is None):
        return acr_ws__wss_rd_pong(st, None, None)
    else:
        acr_ws__wss_post_frame(writer, 10, pending)
        return acr_ws__wss_rd_pong(st, True, None)

# Queue a Close frame (at most once per connection) on the writer, optionally closing the transport.
# local
# !caps: !actors
def acr_ws__wss_post_close(writer: Pid[AcrWs__WsWriterCmd], code: int, reason: str, shutdown: bool) -> bool:
    me: Pid[AcrWs__WsWriterReply] = self()
    return send(writer, AcrWs__WsWriteClose(me, code, reason, shutdown))

# Fail the connection with a protocol error: queue the Close and deliver a terminal 'error message.
# local
# !caps: !actors
def acr_ws__wss_rd_fail(writer: Pid[AcrWs__WsWriterCmd], code: int, detail: str) -> AcrWs__WssRdOut:
    acr_ws__wss_post_close(writer, code, detail, None)
    return acr_ws__make_wssrdout(
        acr_ws__wss_rd_closed(acr_ws__wss_rd_init("")),
        acr_ws__make_wsmessage(sym("error"), detail, code)
    )

# Handle a validated peer Close frame: check status code and UTF-8 reason, echo Close, and finish.
# local
# !caps: !actors
def acr_ws__wss_rd_close_frame(writer: Pid[AcrWs__WsWriterCmd], payload: str) -> AcrWs__WssRdOut:
    plen = al_len(payload)
    done = acr_ws__wss_rd_closed(acr_ws__wss_rd_init(""))
    if al_num_eq(plen, 0):
        acr_ws__wss_post_close(writer, 0, "", None)
        return acr_ws__make_wssrdout(done, acr_ws__make_wsmessage(sym("close"), "", 1005))
    elif al_num_eq(plen, 1):
        return acr_ws__wss_rd_fail(writer, 1002, "invalid close payload length")
    else:
        code = acr_ws__u16_be_at(payload, 0)
        reason = (al_sub(payload, 2, plen) if (plen > 2) else "")
        if (not al_truthy(acr_ws__ws_valid_close_code_p(code))):
            return acr_ws__wss_rd_fail(writer, 1002, "invalid close status code")
        elif (not al_truthy(acr_ws__ws_valid_utf8_p(reason))):
            return acr_ws__wss_rd_fail(writer, 1007, "invalid UTF-8 in close reason")
        else:
            acr_ws__wss_post_close(writer, code, reason, None)
            return acr_ws__make_wssrdout(done, acr_ws__make_wsmessage(sym("close"), reason, code))

# Wait (until the deadline, -1 = forever) for the pump's next chunk or EOF, returning credit for each
# chunk consumed and retiring the in-flight Pong on each writer acknowledgement; on timeout the state is
# returned with a nil message.
# local
# !caps: (!io !actors)
def acr_ws__wss_rd_wait(st: AcrWs__WssRd, is_client: bool, max_frame_bytes: int, writer: Pid[AcrWs__WsWriterCmd], pump: Pid[AcrWs__WssPumpCmd] | None, deadline_ns: int) -> AcrWs__WssRdOut:
    ms = (-1 if (deadline_ns < 0) else acr_ws__wss_ms_left(deadline_ns))
    if al_num_eq(ms, 0):
        return acr_ws__make_wssrdout(st, None)
    elif (ms < 0):
        __xar_msg = recv()  # recv-match
        match __xar_msg:
            case AcrWs__WsReaderPumpData(chunk):
                if (pump is None):
                    None
                else:
                    send(pump, AcrWs__WssPumpCredit(1))
                return acr_ws__wss_rd_next(acr_ws__wss_rd_add_chunk(st, chunk), is_client, max_frame_bytes, writer, pump, deadline_ns)
            case AcrWs__WsReaderPumpEof():
                return acr_ws__wss_rd_next(acr_ws__wss_rd_set_eof(st), is_client, max_frame_bytes, writer, pump, deadline_ns)
            case AcrWs__WsWriteAck(_, _, _):
                return acr_ws__wss_rd_wait(acr_ws__wss_rd_pong_acked(st, writer), is_client, max_frame_bytes, writer, pump, deadline_ns)
    else:
        __xar_msg = recv_timeout(ms)  # recv-match
        if __xar_msg is None:
            return acr_ws__make_wssrdout(st, None)
        else:
            __xar_m = __xar_msg[1]
            match __xar_m:
                case AcrWs__WsReaderPumpData(chunk):
                    if (pump is None):
                        None
                    else:
                        send(pump, AcrWs__WssPumpCredit(1))
                    return acr_ws__wss_rd_next(acr_ws__wss_rd_add_chunk(st, chunk), is_client, max_frame_bytes, writer, pump, deadline_ns)
                case AcrWs__WsReaderPumpEof():
                    return acr_ws__wss_rd_next(acr_ws__wss_rd_set_eof(st), is_client, max_frame_bytes, writer, pump, deadline_ns)
                case AcrWs__WsWriteAck(_, _, _):
                    return acr_ws__wss_rd_wait(acr_ws__wss_rd_pong_acked(st, writer), is_client, max_frame_bytes, writer, pump, deadline_ns)

# Apply one parsed frame: answer Pings through the one-Pong window, deliver Pongs outside fragmentation,
# finish on Close, and reassemble data/continuation frames with size, fragment-count, and UTF-8 checks.
# local
# !caps: (!io !actors)
def acr_ws__wss_rd_frame(st: AcrWs__WssRd, fin: bool, opcode: int, payload: str, used: int, is_client: bool, max_frame_bytes: int, writer: Pid[AcrWs__WsWriterCmd], pump: Pid[AcrWs__WssPumpCmd] | None, deadline_ns: int) -> AcrWs__WssRdOut:
    frag_op = acr_ws__wssrd_frag_op(st)
    frag_len = acr_ws__wssrd_frag_len(st)
    parts = acr_ws__wssrd_frag_parts(st)
    fcount = acr_ws__wssrd_frag_count(st)
    buf = acr_ws__wssrd_buf(st)
    off1 = al_wrap((acr_ws__wssrd_off(st) + used))
    plen = al_len(payload)
    if al_num_eq(opcode, 9):
        return acr_ws__wss_rd_next(acr_ws__wss_rd_queue_pong(acr_ws__wss_rd_with(st, buf, off1, 2, frag_op, frag_len, parts, fcount), writer, payload), is_client, max_frame_bytes, writer, pump, deadline_ns)
    elif al_num_eq(opcode, 10):
        st1 = acr_ws__wss_rd_with(st, buf, off1, 2, frag_op, frag_len, parts, fcount)
        if (frag_op > 0):
            return acr_ws__wss_rd_next(st1, is_client, max_frame_bytes, writer, pump, deadline_ns)
        else:
            return acr_ws__make_wssrdout(st1, acr_ws__make_wsmessage(sym("pong"), payload, 0))
    elif al_num_eq(opcode, 8):
        return acr_ws__wss_rd_close_frame(writer, payload)
    elif al_num_eq(opcode, 0):
        if al_num_eq(frag_op, 0):
            return acr_ws__wss_rd_fail(writer, 1002, "unexpected continuation frame")
        elif (plen > al_wrap((max_frame_bytes - frag_len))):
            return acr_ws__wss_rd_fail(writer, 1009, "fragmented message exceeds max-frame-bytes")
        elif (fcount >= acr_ws__wss_max_fragments()):
            return acr_ws__wss_rd_fail(writer, 1009, "fragmented message has too many frames")
        elif al_truthy(fin):
            full = bytes_concat(reverse((parts if al_num_eq(plen, 0) else cons(payload, parts))))
            if (al_num_eq(frag_op, 1) and (not al_truthy(acr_ws__ws_valid_utf8_p(full)))):
                return acr_ws__wss_rd_fail(writer, 1007, "invalid UTF-8 in text message")
            else:
                return acr_ws__make_wssrdout(
                    acr_ws__wss_rd_with(st, buf, off1, 2, 0, 0, None, 0),
                    acr_ws__make_wsmessage((sym("text") if al_num_eq(frag_op, 1) else sym("binary")), full, 0)
                )
        else:
            return acr_ws__wss_rd_next(acr_ws__wss_rd_with(st, buf, off1, 2, frag_op, al_wrap((frag_len + plen)), (parts if al_num_eq(plen, 0) else cons(payload, parts)), al_wrap((fcount + 1))), is_client, max_frame_bytes, writer, pump, deadline_ns)
    elif (frag_op > 0):
        return acr_ws__wss_rd_fail(writer, 1002, "data frame interleaved in fragmented message")
    elif al_truthy(fin):
        if (al_num_eq(opcode, 1) and (not al_truthy(acr_ws__ws_valid_utf8_p(payload)))):
            return acr_ws__wss_rd_fail(writer, 1007, "invalid UTF-8 in text frame")
        else:
            return acr_ws__make_wssrdout(
                acr_ws__wss_rd_with(st, buf, off1, 2, 0, 0, None, 0),
                acr_ws__make_wsmessage((sym("text") if al_num_eq(opcode, 1) else sym("binary")), payload, 0)
            )
    else:
        return acr_ws__wss_rd_next(acr_ws__wss_rd_with(st, buf, off1, 2, opcode, plen, (None if al_num_eq(plen, 0) else [payload]), 1), is_client, max_frame_bytes, writer, pump, deadline_ns)

# Produce the next complete message from buffered plaintext, pulling pump chunks until the deadline.
# Pending chunks are joined only once enough bytes for the next parse step have arrived.
# local
# !caps: (!io !actors)
def acr_ws__wss_rd_next(st: AcrWs__WssRd, is_client: bool, max_frame_bytes: int, writer: Pid[AcrWs__WsWriterCmd], pump: Pid[AcrWs__WssPumpCmd] | None, deadline_ns: int) -> AcrWs__WssRdOut:
    avail = al_wrap((al_wrap((al_len(acr_ws__wssrd_buf(st)) - acr_ws__wssrd_off(st))) + acr_ws__wssrd_pend_len(st)))
    if al_truthy(acr_ws__wssrd_closed(st)):
        return acr_ws__make_wssrdout(st, None)
    elif ((not (acr_ws__wssrd_pend(st) is None)) and (avail >= acr_ws__wssrd_need(st))):
        return acr_ws__wss_rd_next(acr_ws__wss_rd_compact(st), is_client, max_frame_bytes, writer, pump, deadline_ns)
    else:
        match acr_ws__wss_parse_frame(acr_ws__wssrd_buf(st), acr_ws__wssrd_off(st), is_client, max_frame_bytes):
            case AcrWs__WssParseErr(code, detail):
                return acr_ws__wss_rd_fail(writer, code, detail)
            case AcrWs__WssParseFrame(fin, opcode, payload, used):
                return acr_ws__wss_rd_frame(st, fin, opcode, payload, used, is_client, max_frame_bytes, writer, pump, deadline_ns)
            case AcrWs__WssParseNeed(k):
                st1 = acr_ws__wss_rd_with(st, acr_ws__wssrd_buf(st), acr_ws__wssrd_off(st), k, acr_ws__wssrd_frag_op(st), acr_ws__wssrd_frag_len(st), acr_ws__wssrd_frag_parts(st), acr_ws__wssrd_frag_count(st))
                if ((not (acr_ws__wssrd_pend(st) is None)) and (avail >= k)):
                    return acr_ws__wss_rd_next(acr_ws__wss_rd_compact(st1), is_client, max_frame_bytes, writer, pump, deadline_ns)
                elif al_truthy(acr_ws__wssrd_eof(st)):
                    return acr_ws__make_wssrdout(acr_ws__wss_rd_closed(st), None)
                else:
                    return acr_ws__wss_rd_wait(st1, is_client, max_frame_bytes, writer, pump, deadline_ns)

# After the peer's Close was requested, keep reading (discarding in-flight data and Pongs) until the
# peer's Close, a protocol error, EOF, or the shared deadline.
# local
# !caps: (!io !actors)
def acr_ws__wss_rd_drain(st: AcrWs__WssRd, is_client: bool, max_frame_bytes: int, writer: Pid[AcrWs__WsWriterCmd], pump: Pid[AcrWs__WssPumpCmd] | None, deadline_ns: int) -> AcrWs__WsMessage | None:
    out = acr_ws__wss_rd_next(st, is_client, max_frame_bytes, writer, pump, deadline_ns)
    msg = acr_ws__wssrdout_msg(out)
    st1 = acr_ws__wssrdout_st(out)
    if ((msg is None) or al_truthy(acr_ws__wssrd_closed(st1))):
        return msg
    elif (al_eq(acr_ws__wsmessage_kind(msg), sym("close")) or
        al_eq(acr_ws__wsmessage_kind(msg), sym("error"))):
        return msg
    else:
        return acr_ws__wss_rd_drain(st1, is_client, max_frame_bytes, writer, pump, deadline_ns)

# Collect returned credits without blocking, then block for credit while the window is full; a dead
# reader never returns credit, but its link then kills the pump.
# local
# !caps: !actors
def acr_ws__wss_pump_credits(inflight: int) -> int:
    if (inflight >= acr_ws__wss_pump_window()):
        __xar_msg = recv()  # recv-match
        match __xar_msg:
            case AcrWs__WssPumpCredit(n):
                return acr_ws__wss_pump_credits(al_wrap((inflight - n)))
    else:
        __xar_msg = recv_timeout(0)  # recv-match
        if __xar_msg is None:
            return inflight
        else:
            __xar_m = __xar_msg[1]
            match __xar_m:
                case AcrWs__WssPumpCredit(n):
                    return acr_ws__wss_pump_credits(al_wrap((inflight - n)))

# TLS receive pump: reads with no timeout and forwards plaintext to the reader. It never retries a nil
# read (terminal), and when a peer KeyUpdate leaves this side owing one it tells the writer before
# forwarding the data that followed, so replies to that data go out under the updated keys.
# local
# !caps: (!io !actors)
def acr_ws__wss_pump_loop(conn: tls.Tlsconnection, reader: Pid[AcrWs__WsReaderCmd], writer: Pid[AcrWs__WsWriterCmd], peer_secret: str, inflight: int) -> str:
    credit = acr_ws__wss_pump_credits(inflight)
    rd = tls.acr_tls_read(conn, -1)
    if (rd is None):
        send(reader, AcrWs__WsReaderPumpEof())
        return sym("tls-error")
    elif (not stringp(tail(rd))):
        send(reader, AcrWs__WsReaderPumpEof())
        return sym("close-notify")
    else:
        c1 = head(rd)
        chunk = tail(rd)
        sec1 = acr_ws__wss_peer_secret(c1)
        if (al_truthy(acr_ws__wss_update_owed_p(c1)) and (not al_equal(sec1, peer_secret))):
            send(writer, AcrWs__WsWriteKeyUpdate())
        if al_num_eq(al_len(chunk), 0):
            return acr_ws__wss_pump_loop(c1, reader, writer, sec1, credit)
        else:
            send(reader, AcrWs__WsReaderPumpData(chunk))
            return acr_ws__wss_pump_loop(c1, reader, writer, sec1, al_wrap((credit + 1)))

# Dedicated WSS writer actor serializing outgoing frames through TLS (never reuses AEAD nonces). It
# also answers a KeyUpdate the peer requested and sends close_notify with its latest state.
# local
# !caps: (!io !fs-ro !actors)
def acr_ws__wss_writer_loop(conn: tls.Tlsconnection | None, is_client: bool, close_sent: bool, conn_closed: bool, owner: Pid[AcrWs__WsConnReply] | None) -> str:
    wself = self()
    __xar_msg = recv()  # recv-match
    match __xar_msg:
        case [_xa_m0, p, reason] if (_xa_m0 == sym("down") and ((not (owner is None)) and al_equal(p, owner))):
            if (al_eq(reason, sym("normal")) and (not al_truthy(conn_closed)) and (not (conn is None))):
                tls.acr_tls_close(conn)
            return sym("owner-down")
        case AcrWs__WsWriteFrame(reply_to, opcode, fin, payload):
            if (al_truthy(close_sent) or al_truthy(conn_closed) or (conn is None)):
                send(reply_to, AcrWs__WsWriteAck(wself, None, True))
                return acr_ws__wss_writer_loop(conn, is_client, close_sent, conn_closed, owner)
            else:
                mask4 = (acr_ws__acr_ws_rand_bytes(4) if al_truthy(is_client) else "")
                wire = acr_ws__encode_ws_frame(opcode, fin, is_client, mask4, payload)
                c1 = acr_ws__wss_tls_write_all(conn, wire)
                ok = al_bool((not (c1 is None)))
                send(reply_to, AcrWs__WsWriteAck(wself, ok, None))
                return acr_ws__wss_writer_loop((c1 if al_truthy(ok) else conn), is_client, close_sent, al_bool((not al_truthy(ok))), owner)
        case AcrWs__WsWriteKeyUpdate():
            if (al_truthy(conn_closed) or (conn is None)):
                return acr_ws__wss_writer_loop(conn, is_client, close_sent, conn_closed, owner)
            else:
                c1 = tls.acr_tls_key_update(conn, None)
                return acr_ws__wss_writer_loop((conn if (c1 is None) else c1), is_client, close_sent, al_bool((c1 is None)), owner)
        case AcrWs__WsWriteClose(reply_to, code, reason, shutdown_fd):
            already = close_sent
            c1 = (
                conn
                if (al_truthy(close_sent) or al_truthy(conn_closed) or (conn is None))
                else (
                    lambda payload:
                        (
                            lambda mask4:
                                (
                                    lambda wire:
                                        acr_ws__wss_tls_write_all(conn, wire)
                                )(acr_ws__encode_ws_frame(8, True, is_client, mask4, payload))
                        )((acr_ws__acr_ws_rand_bytes(4) if al_truthy(is_client) else ""))
                )(acr_ws__encode_close_payload(code, reason))
            )
            ok = (
                close_sent
                if al_truthy(close_sent)
                else (
                    conn_closed
                    if al_truthy(conn_closed)
                    else (al_bool((conn is None)) or al_bool((not (c1 is None))))
                )
            )
            write_failed = (
                al_bool((not al_truthy(close_sent))) and
                (
                    al_bool((not al_truthy(conn_closed))) and
                    (al_bool((not (conn is None))) and al_bool((c1 is None)))
                )
            )
            already_closed = (conn_closed if al_truthy(conn_closed) else write_failed)
            _cl = (
                tls.acr_tls_close(c1)
                if (al_truthy(shutdown_fd) and (not al_truthy(already_closed)) and (not (c1 is None)))
                else None
            )
            next_closed = (already_closed if al_truthy(already_closed) else shutdown_fd)
            send(reply_to, AcrWs__WsWriteAck(wself, ok, already))
            return acr_ws__wss_writer_loop((conn if (c1 is None) else c1), is_client, True, next_closed, owner)
        case AcrWs__WsWriterStop(reply_to):
            if ((not al_truthy(conn_closed)) and (not (conn is None))):
                tls.acr_tls_close(conn)
            send(reply_to, AcrWs__WsWriteAck(wself, True, True))
            return sym("stopped")
        case _:
            return acr_ws__wss_writer_loop(conn, is_client, close_sent, conn_closed, owner)

# Unlink (so its death cannot propagate back to the reader), kill the pump if still running, and wait
# briefly for its 'down so it is gone before the writer closes the socket.
# local
# !caps: !actors
def acr_ws__wss_stop_pump(pump: Pid[AcrWs__WssPumpCmd] | None) -> bool:
    if (pump is None):
        return True
    else:
        sup.unlink(pump)
        monitor(pump)
        sup.exit_actor(pump, sym("kill"))
        __xar_msg = recv_timeout(1000)  # recv-match
        if __xar_msg is None:
            return None
        else:
            __xar_m = __xar_msg[1]
            match __xar_m:
                case [_xa_m0, p, _] if (_xa_m0 == sym("down") and al_equal(p, pump)):
                    return True

# React to the reader reaching a terminal state: stop the pump, and on a client (which has no owning
# connection actor) ask the writer to close the transport so a dropped handle leaks nothing.
# local
# !caps: !actors
def acr_ws__wss_rd_terminal(is_client: bool, writer: Pid[AcrWs__WsWriterCmd], pump: Pid[AcrWs__WssPumpCmd] | None, owner: Pid[AcrWs__WsConnReply] | None) -> bool:
    acr_ws__wss_stop_pump(pump)
    if (al_truthy(is_client) and (owner is None)):
        return acr_ws__wss_post_close(writer, 0, "", True)
    else:
        return None

# Dedicated WSS reader actor: owns buffered plaintext and reassembly state, answers each request by its
# deadline, and leaves pump chunks in its mailbox between requests (preserving TLS backpressure).
# local
# !caps: (!io !actors)
def acr_ws__wss_reader_loop(st: AcrWs__WssRd, is_client: bool, max_frame_bytes: int, writer: Pid[AcrWs__WsWriterCmd], pump: Pid[AcrWs__WssPumpCmd] | None, owner: Pid[AcrWs__WsConnReply] | None) -> str:
    rself = self()
    __xar_msg = recv()  # recv-match
    match __xar_msg:
        case [_xa_m0, p, _] if (_xa_m0 == sym("down") and ((not (owner is None)) and al_equal(p, owner))):
            acr_ws__wss_stop_pump(pump)
            return sym("owner-down")
        case AcrWs__WsReadMsg(reply_to, timeout_ms):
            out = acr_ws__wss_rd_next(st, is_client, max_frame_bytes, writer, pump, acr_ws__wss_deadline(timeout_ms))
            st1 = acr_ws__wssrdout_st(out)
            now_closed = (
                al_bool((not al_truthy(acr_ws__wssrd_closed(st))))
                if al_truthy(acr_ws__wssrd_closed(st1))
                else None
            )
            if al_truthy(now_closed):
                acr_ws__wss_rd_terminal(is_client, writer, pump, owner)
            send(reply_to, AcrWs__WsReadAns(rself, acr_ws__wssrdout_msg(out)))
            return acr_ws__wss_reader_loop(st1, is_client, max_frame_bytes, writer, (None if al_truthy(acr_ws__wssrd_closed(st1)) else pump), owner)
        case AcrWs__WsReaderDrainClose(reply_to, timeout_ms):
            msg = (
                None
                if al_truthy(acr_ws__wssrd_closed(st))
                else acr_ws__wss_rd_drain(st, is_client, max_frame_bytes, writer, pump, acr_ws__wss_deadline(timeout_ms))
            )
            acr_ws__wss_stop_pump(pump)
            send(reply_to, AcrWs__WsReadAns(rself, msg))
            return sym("stopped")
        case AcrWs__WsReaderStop(reply_to):
            acr_ws__wss_stop_pump(pump)
            send(reply_to, AcrWs__WsReadAns(rself, None))
            return sym("stopped")
        case AcrWs__WsWriteAck(_, _, _):
            return acr_ws__wss_reader_loop(acr_ws__wss_rd_pong_acked(st, writer), is_client, max_frame_bytes, writer, pump, owner)
        case [_xa_m0, _, _] if _xa_m0 == sym("down"):
            return acr_ws__wss_reader_loop(st, is_client, max_frame_bytes, writer, pump, owner)

# Construct a WsConn for WSS: the writer gets the sending half of the TLS state and the reader spawns a
# linked pump with the receiving half (so killing the reader also stops the pump).
# local
# !caps: (!io !fs-ro !actors)
def acr_ws__wss_make_conn(conn: tls.Tlsconnection, is_client: bool, opts: AcrWs__WsOpts, leftover: str, path: str, headers: dict[str, str], owner: Pid[AcrWs__WsConnReply] | None) -> AcrWs__WsConn:
    max_fb = acr_ws__wsopts_max_frame_bytes(opts)
    rd_tmo = acr_ws__wsopts_read_timeout_ms(opts)
    fd = acr_ws__wss_tls_fd(conn)
    writer: Pid[AcrWs__WsWriterCmd] = spawn(
        (lambda : ((monitor(owner) if (not (owner is None)) else None), acr_ws__wss_writer_loop(conn, is_client, None, None, owner))[-1]),
        None
    )
    reader: Pid[AcrWs__WsReaderCmd] = spawn(
        (lambda : ((monitor(owner) if (not (owner is None)) else None), (
            lambda rself:
                (
                    lambda pump:
                        acr_ws__wss_reader_loop(acr_ws__wss_rd_init(leftover), is_client, max_fb, writer, pump, owner)
                )(spawn(
                        (lambda : (sup.link(rself), acr_ws__wss_pump_loop(conn, rself, writer, acr_ws__wss_peer_secret(conn), 0))[-1]),
                        None
                    ))
        )(self()))[-1]),
        None
    )
    return acr_ws__make_wsconn(fd, is_client, max_fb, rd_tmo, writer, reader, path, headers)

# Send an HTTP rejection over TLS, then close with the state returned by that write (never an older
# one, so close_notify cannot reuse the response's AEAD nonce); a nil write already closed the socket.
# local
# !caps: !io
def acr_ws__wss_reject(conn: tls.Tlsconnection, wire: str) -> bool:
    c1 = acr_ws__wss_tls_write_all(conn, wire)
    if (c1 is None):
        return None
    else:
        return tls.acr_tls_close(c1)

# Perform HTTP/1.1 WebSocket Upgrade over an accepted TLS 1.3 connection. On any failure the TLS
# connection is closed here with its latest state and nil returned; the caller must not close it again.
# local
# !caps: (!io !fs-ro !actors)
def acr_ws__wss_upgrade_impl(tls_conn: tls.Tlsconnection, opts: AcrWs__WsOpts, owner: Pid[AcrWs__WsConnReply] | None) -> AcrWs__WsConn | None:
    rd_tmo = acr_ws__wsopts_read_timeout_ms(opts)
    match acr_ws__wss_tls_read_http_hdr(tls_conn, "", 16384, acr_ws__wss_deadline((rd_tmo if (rd_tmo > 0) else 15000)), 0, 32):
        case AcrWs__WssTlsHdrErr(c1, _, _):
            tls.acr_tls_close(c1)
            return None
        case AcrWs__WssTlsHdrOk(c1, block, rest):
            blen = al_len(block)
            first_crlf = string_find(block, "\r\n", 0)
            rline = (al_sub(block, 0, first_crlf) if (first_crlf >= 0) else block)
            hdr_start = (al_wrap((first_crlf + 2)) if (first_crlf >= 0) else blen)
            path = (acr_ws__parse_ws_req_line(rline) if al_truthy(acr_ws__head_framing_ok_p(block)) else None)
            hdrs = (None if (path is None) else acr_ws__parse_headers_loop(block, hdr_start, blen, {}))
            if ((path is None) or (hdrs is None)):
                acr_ws__wss_reject(c1, "HTTP/1.1 400 Bad Request\r\nContent-Length: 0\r\nConnection: close\r\n\r\n")
                return None
            elif (not al_equal(al_map_get_or(hdrs, "sec-websocket-version", ""), "13")):
                acr_ws__wss_reject(c1, ("HTTP/1.1 426 Upgrade Required\r\nSec-WebSocket-Version: 13\r\n" + "Content-Length: 0\r\nConnection: close\r\n\r\n"))
                return None
            elif (not (al_truthy(acr_ws__ws_valid_host_p(al_map_get_or(hdrs, "host", ""))) and
                al_truthy(acr_ws__header_has_token_ci(al_map_get_or(hdrs, "upgrade", ""), "websocket")) and
                al_truthy(acr_ws__header_has_token_ci(al_map_get_or(hdrs, "connection", ""), "upgrade")) and
                al_truthy(acr_ws__ws_valid_client_key_p(al_map_get_or(hdrs, "sec-websocket-key", ""))))):
                acr_ws__wss_reject(c1, "HTTP/1.1 400 Bad Request\r\nContent-Length: 0\r\nConnection: close\r\n\r\n")
                return None
            else:
                accept = acr_ws__acr_ws_accept_key(hdrs.get("sec-websocket-key"))
                resp = ("HTTP/1.1 101 Switching Protocols\r\n" + "Upgrade: websocket\r\n" + "Connection: Upgrade\r\n" + "Sec-WebSocket-Accept: " + accept + "\r\n\r\n")
                c2 = acr_ws__wss_tls_write_all(c1, resp)
                if (c2 is None):
                    return None
                else:
                    return acr_ws__wss_make_conn(c2, None, opts, rest, path, hdrs, owner)

# Complete client-side HTTP/1.1 WebSocket Upgrade over an established TLS 1.3 connection, closing the
# TLS connection with its latest state on any failure.
# local
# !caps: (!io !fs-ro !actors)
def acr_ws__wss_client_upgrade(tls_conn: tls.Tlsconnection, host: str, port: int, req_path: str, opts: AcrWs__WsOpts) -> AcrWs__WsConn | None:
    rd_tmo = acr_ws__wsopts_read_timeout_ms(opts)
    nonce16 = acr_ws__acr_ws_rand_bytes(16)
    ws_key = acr_ws__acr_ws_base64_encode(nonce16)
    expected_accept = acr_ws__acr_ws_accept_key(ws_key)
    req = ("GET " + req_path + " HTTP/1.1\r\n" + "Host: " + host + ":" + str(port) + "\r\n" + "Upgrade: websocket\r\n" + "Connection: Upgrade\r\n" + "Sec-WebSocket-Key: " + ws_key + "\r\n" + "Sec-WebSocket-Version: 13\r\n\r\n")
    c1 = acr_ws__wss_tls_write_all(tls_conn, req)
    if (c1 is None):
        return None
    else:
        match acr_ws__wss_tls_read_http_hdr(c1, "", 16384, acr_ws__wss_deadline((rd_tmo if (rd_tmo > 0) else 15000)), 0, 32):
            case AcrWs__WssTlsHdrErr(c2, _, _):
                tls.acr_tls_close(c2)
                return None
            case AcrWs__WssTlsHdrOk(c2, block, rest):
                blen = al_len(block)
                first_crlf = string_find(block, "\r\n", 0)
                sline = (al_sub(block, 0, first_crlf) if (first_crlf >= 0) else block)
                hdr_start = (al_wrap((first_crlf + 2)) if (first_crlf >= 0) else blen)
                hdrs = (
                    acr_ws__parse_headers_loop(block, hdr_start, blen, {})
                    if (al_truthy(acr_ws__head_framing_ok_p(block)) and al_truthy(acr_ws__ws_status_101_p(sline)))
                    else None
                )
                if ((not (hdrs is None)) and
                    al_truthy(acr_ws__header_has_token_ci(al_map_get_or(hdrs, "upgrade", ""), "websocket")) and
                    al_truthy(acr_ws__header_has_token_ci(al_map_get_or(hdrs, "connection", ""), "upgrade")) and
                    (not ("sec-websocket-protocol" in hdrs)) and
                    (not ("sec-websocket-extensions" in hdrs)) and
                    al_truthy(acr_ws__bytes_ct_eq(al_map_get_or(hdrs, "sec-websocket-accept", ""), expected_accept))):
                    return acr_ws__wss_make_conn(c2, True, opts, rest, req_path, hdrs, None)
                else:
                    tls.acr_tls_close(c2)
                    return None

# Connect as a WSS client with Ed25519 public key pinning.
# !caps: (!io !fs-ro !actors)
def acr_ws__acr_wss_connect_pinned(host: str, port: int, path: str, expected_pub: str, opts: AcrWs__WsOpts) -> AcrWs__WsConn | None:
    req_path = (path if (al_len(path) > 0) else "/")
    rd_tmo = acr_ws__wsopts_read_timeout_ms(opts)
    if (not (al_truthy(acr_ws__wire_atom_p(host)) and al_truthy(acr_ws__wire_atom_p(req_path)))):
        return None
    else:
        tls_conn = tls.acr_tls_connect_pinned(host, port, expected_pub, rd_tmo)
        if (tls_conn is None):
            return None
        else:
            return acr_ws__wss_client_upgrade(tls_conn, host, port, req_path, opts)

# Connect as a WSS client with CA-based certificate validation.
# !caps: (!io !fs-ro !actors)
def acr_ws__acr_wss_connect_ca(host: str, port: int, sni: str, path: str, ca_pem_or_path: str, opts: AcrWs__WsOpts) -> AcrWs__WsConn | None:
    req_path = (path if (al_len(path) > 0) else "/")
    if (not (al_truthy(acr_ws__wire_atom_p(host)) and al_truthy(acr_ws__wire_atom_p(req_path)))):
        return None
    else:
        tls_conn = tls.acr_tls_connect_ca(host, port, sni, ca_pem_or_path)
        if (tls_conn is None):
            return None
        else:
            return acr_ws__wss_client_upgrade(tls_conn, host, port, req_path, opts)

# Per-connection WSS green actor: runs the TLS handshake on the raw socket the reaper already tracks
# (so a stalled client blocks only itself and is closed on stop), then upgrades and runs the handler.
# local
# !caps: (!io !fs-ro !actors !e)
def acr_ws__wss_conn_actor[R](cfd: int, cert_der: str, priv_seed: str, handler: Callable[[AcrWs__WsConn], R], opts: AcrWs__WsOpts, reaper: Pid[AcrWs__WsReaperMsg]) -> str:
    rd_tmo = acr_ws__wsopts_read_timeout_ms(opts)
    tls_conn = tls.acr_tls_accept_fd(cfd, cert_der, priv_seed, (rd_tmo if (rd_tmo > 0) else 15000))
    if (tls_conn is None):
        send(reaper, AcrWs__WsReaperClosed(self()))
        return sym("bad-handshake")
    else:
        ws_conn = acr_ws__wss_upgrade_impl(tls_conn, opts, self())
        if (ws_conn is None):
            send(reaper, AcrWs__WsReaperClosed(self()))
            return sym("bad-upgrade")
        else:
            send(
                reaper,
                AcrWs__WsReaperTrack(self(), acr_ws__wsconn_writer(ws_conn), acr_ws__wsconn_reader(ws_conn))
            )
            handler(ws_conn)
            acr_ws__acr_ws_close(ws_conn, 1000, "")
            send(reaper, AcrWs__WsReaperClosed(self()))
            return sym("ok")

# WSS reaper: takes ownership of each accepted socket before its handshake, spawns its connection
# actor, and closes sockets / kills helpers of crashed or (on stop) still-running connections.
# local
# !caps: (!io !fs-ro !actors !e)
def acr_ws__wss_reaper_loop[R](cert_der: str, priv_seed: str, handler: Callable[[AcrWs__WsConn], R], opts: AcrWs__WsOpts, reaper_self: Pid[AcrWs__WsReaperMsg], active: dict[Pid[AcrWs__WsConnReply], AcrWs__WsConnTrack]) -> str:
    __xar_msg = recv()  # recv-match
    match __xar_msg:
        case [_xa_m0, cpid, reason] if _xa_m0 == sym("down"):
            if (al_truthy(pidp(cpid)) and (cpid in active)):
                if (not al_eq(reason, sym("normal"))):
                    acr_ws__ws_reaper_cleanup(active.get(cpid))
                return acr_ws__wss_reaper_loop(cert_der, priv_seed, handler, opts, reaper_self, map_del(active, cpid))
            else:
                return acr_ws__wss_reaper_loop(cert_der, priv_seed, handler, opts, reaper_self, active)
        case AcrWs__WsReaperAccept(cfd):
            cpid = spawn((lambda : acr_ws__wss_conn_actor(cfd, cert_der, priv_seed, handler, opts, reaper_self)), None)
            monitor(cpid)
            return acr_ws__wss_reaper_loop(cert_der, priv_seed, handler, opts, reaper_self, map_put(active, cpid, acr_ws__make_wsconntrack(cfd, None, None)))
        case AcrWs__WsReaperTrack(cpid, writer, reader):
            if (cpid in active):
                tr = active.get(cpid)
                return acr_ws__wss_reaper_loop(cert_der, priv_seed, handler, opts, reaper_self, map_put(active, cpid, acr_ws__make_wsconntrack(acr_ws__wsconntrack_cfd(tr), writer, reader)))
            else:
                return acr_ws__wss_reaper_loop(cert_der, priv_seed, handler, opts, reaper_self, active)
        case AcrWs__WsReaperClosed(cpid):
            return acr_ws__wss_reaper_loop(cert_der, priv_seed, handler, opts, reaper_self, (map_del(active, cpid) if (cpid in active) else active))
        case AcrWs__WsReaperStop(reply_to):
            pending = acr_ws__ws_reaper_kill_all(active, map_keys(active), acr_ws__make_wspendingdowns({}, {}, {}))
            acr_ws__ws_reaper_await_downs(pending, (sys_time_ns() + 2000000000))
            send(reply_to, AcrWs__WsReaperStopped(reaper_self))
            return sym("stopped")
        case _:
            return acr_ws__wss_reaper_loop(cert_der, priv_seed, handler, opts, reaper_self, active)

# Start a supervised green-actor WSS server on port (0 = ephemeral) with custom WsOpts. The accept loop
# only accepts raw TCP (polling every accept-poll-ms); each TLS handshake runs in its own actor, bounded
# by read-timeout-ms (15 s when <= 0). TLS record writes use acr_tls's fixed per-record write timeout.
# !caps: (!io !fs-ro !actors !e)
def acr_ws__acr_wss_serve_opts[R](port: int, cert_der: str, priv_seed: str, handler: Callable[[AcrWs__WsConn], R], opts: AcrWs__WsOpts) -> AcrWs__WsServer | None:
    lp = net.acr_tcp_listen_opt(port)
    if (lp is None):
        return None
    else:
        lfd = head(lp)
        bound_port = tail(lp)
        poll_ms = acr_ws__wsopts_accept_poll_ms(opts)
        reaper = spawn((lambda : acr_ws__wss_reaper_loop(cert_der, priv_seed, handler, opts, self(), {})), None)
        specs = [sup.acr_child_spec(sym("wss-listener"), (lambda : acr_ws__ws_accept_loop(lfd, reaper, poll_ms)))]
        sup_pid: Pid[AcrWs__WsSupCmd] = sup.start_supervisor_typed_opts(sym("one-for-one"), specs, 100, 60)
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
        return acr_ws__make_wsserver(lfd, bound_port, sup_pid, reaper)

# Start a supervised green-actor WSS server on port (0 = ephemeral) with default WsOpts.
# !caps: (!io !fs-ro !actors !e)
def acr_ws__acr_wss_serve[R](port: int, cert_der: str, priv_seed: str, handler: Callable[[AcrWs__WsConn], R]) -> AcrWs__WsServer | None:
    return acr_ws__acr_wss_serve_opts(port, cert_der, priv_seed, handler, acr_ws__acr_ws_default_opts())

