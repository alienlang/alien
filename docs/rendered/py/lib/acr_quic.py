# [Alien pure view (python) | 293 fns, 25 structs | 46 effectful]
# effects: spawn=5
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
def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand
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
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_quic

# export: quicconfig, quicidentity, quicconn, quiclistener, quicstats, qkeys, qhdr, qpacket, qframe, fpadding, fping, fack, fresetstream, fstopsending, fcrypto, fnewtoken, fstream, fmaxdata, fmaxstreamdata, fmaxstreams, fblocked, fpathchallenge, fpathresponse, fconnclose, fhandshakedone, qmsg, qreply, qrbool, qrint, qrdata, qrconn, qrinfo, make-quicconfig, quicconfig-alpn, quicconfig-drop-every, quicconfig-pub, quicidentity-seed, quicidentity-pub, make-qkeys, qkeys-key, qkeys-iv, qkeys-hp, qhdr-long, qhdr-ptype, qhdr-dcid, qhdr-scid, qhdr-token, qhdr-pnoff, qhdr-end, qpacket-pn, qpacket-payload, make-quicconn, quicconn-pid, quicconn-client, quiclistener-port, quicstats-state, quicstats-cwnd, quicstats-ssthresh, quicstats-bif, quicstats-sent, quicstats-recv, quicstats-lost, quicstats-retx, quicstats-dropped, quicstats-srtt-us, quicstats-peer-code, quicstats-local-code, quicstats-streams, quic-hex, quic-unhex, quic-vlq-len, quic-vlq-encode, quic-vlq-decode, quic-vlq-decode-min, quic-pn-encode-len, quic-pn-decode, quic-encode-frame, quic-encode-frames, quic-decode-frames, quic-initial-secrets, quic-derive-keys, quic-protect-long, quic-protect-short, quic-parse-header, quic-unprotect, quic-new-identity, quic-server-config, quic-client-config, quic-config-with-drop, quic-config-with-windows, quic-listen, quic-listener-port, quic-listener-conns, quic-accept, quic-accept-async, quic-listener-close, quic-pn-window-add, quic-pn-window-dup, quic-debug-frames, quic-debug-dgrams, quic-debug-acks, quic-connect, quic-open-stream, quic-stream-send, quic-stream-recv, quic-stream-reset, quic-accept-stream, quic-accept-stream-async, quic-close, quic-stats

import acr_net

import acr_tls as tls

import acr_supervisor as sup

# Encode the low 8 bits of v as one byte.
# local
def acr_quic__b1(v: int) -> str:
    return bytes_byte((v & 255))

# Encode the low 16 bits of v big-endian.
# local
def acr_quic__be16(v: int) -> str:
    return (acr_quic__b1((v >> 8)) + acr_quic__b1(v))

# Encode the low 24 bits of v big-endian (handshake message lengths).
# local
def acr_quic__be24(v: int) -> str:
    return (acr_quic__b1((v >> 16)) + acr_quic__b1((v >> 8)) + acr_quic__b1(v))

# Encode the low 32 bits of v big-endian.
# local
def acr_quic__be32(v: int) -> str:
    return (acr_quic__be16((v >> 16)) + acr_quic__be16(v))

# Encode a non-negative fixnum as 8 big-endian bytes (AEAD nonce packet number).
# local
def acr_quic__be64(v: int) -> str:
    return (acr_quic__be32((v >> 32)) + acr_quic__be32(v))

# Read a big-endian 24-bit integer at offset i.
# local
def acr_quic__rd24(s: str, i: int) -> int:
    return (al_wrap((al_at(s, i) << 16)) | (al_wrap((al_at(s, al_wrap((i + 1))) << 8)) | al_at(s, al_wrap((i + 2)))))

# Read a big-endian 32-bit integer at offset i.
# local
def acr_quic__rd32(s: str, i: int) -> int:
    return (al_wrap((acr_quic__rd24(s, i) << 8)) | al_at(s, al_wrap((i + 3))))

# Fold a bounded big-endian byte span into an integer for packet numbers and varints.
# local
def acr_quic__be_int(s: str, i: int, end: int, acc: int) -> int:
    if (i >= end):
        return acc
    else:
        return acr_quic__be_int(s, al_wrap((i + 1)), end, (al_wrap((acc << 8)) | al_at(s, i)))

# Accumulate n copies of byte b into chunk list acc.
# local
def acr_quic__rep_loop(n: int, b: str, acc: list[str]) -> str:
    if (n <= 0):
        return bytes_concat(acc)
    else:
        return acr_quic__rep_loop(al_wrap((n - 1)), b, cons(b, acc))

# Build n zero bytes for padding, nonces and HKDF inputs.
# local
def acr_quic__zeros(n: int) -> str:
    if (n <= 0):
        return ""
    else:
        return acr_quic__zeros_pos(n)

# n > 0 zero bytes built from 8-byte chunks.
# local
def acr_quic__zeros_pos(n: int) -> str:
    return acr_quic__rep_loop((n >> 3), bytes_u64(0), [al_sub(bytes_u64(0), 0, (n & 7))])

# XOR two byte strings over the length of a, building the result back to front.
# local
def acr_quic__xor_loop(a: str, b: str, i: int, acc: list[str]) -> str:
    if (i < 0):
        return bytes_concat(acc)
    else:
        return acr_quic__xor_loop(a, b, al_wrap((i - 1)), cons(acr_quic__b1((al_at(a, i) ^ al_at(b, i))), acc))

# XOR equal-length byte strings (nonce construction and header protection masks).
# local
def acr_quic__xor_bytes(a: str, b: str) -> str:
    return acr_quic__xor_loop(a, b, al_wrap((al_len(a) - 1)), None)

# Accumulate byte differences so the comparison time depends only on the length.
# local
def acr_quic__ct_eq_loop(a: str, b: str, i: int, d: int) -> bool:
    if (i >= al_len(a)):
        return al_bool(al_num_eq(d, 0))
    else:
        return acr_quic__ct_eq_loop(a, b, al_wrap((i + 1)), (d | (al_at(a, i) ^ al_at(b, i))))

# Constant-time equality for Finished verification.
# local
def acr_quic__ct_eq(a: str, b: str) -> bool:
    return (acr_quic__ct_eq_loop(a, b, 0, 0) if al_num_eq(al_len(a), al_len(b)) else None)

# Smaller of two fixnums.
# local
def acr_quic__imin(a: int, b: int) -> int:
    if (a < b):
        return a
    else:
        return b

# Larger of two fixnums.
# local
def acr_quic__imax(a: int, b: int) -> int:
    if (a > b):
        return a
    else:
        return b

# Lowercase hex digit for a nibble.
# local
def acr_quic__hex_nib(v: int) -> str:
    return bytes_byte((al_wrap((48 + v)) if (v < 10) else al_wrap((87 + v))))

# Hex-encode s from the end so the chunk list comes out in order.
# local
def acr_quic__hex_loop(s: str, i: int, acc: list[str]) -> str:
    if (i < 0):
        return bytes_concat(acc)
    else:
        return acr_quic__hex_loop(s, al_wrap((i - 1)), cons(acr_quic__hex_nib((al_at(s, i) >> 4)), cons(acr_quic__hex_nib((al_at(s, i) & 15)), acc)))

# Lowercase hex encoding of a byte string, used by tests and diagnostics.
def acr_quic__quic_hex(s: str) -> str:
    return acr_quic__hex_loop(s, al_wrap((al_len(s) - 1)), None)

# Decode one hex digit to 0..15, or -1 when invalid.
# local
def acr_quic__unhex_val(c: int) -> int:
    if ((c >= 48) and (c <= 57)):
        return al_wrap((c - 48))
    elif ((c >= 97) and (c <= 102)):
        return al_wrap((c - 87))
    elif ((c >= 65) and (c <= 70)):
        return al_wrap((c - 55))
    else:
        return -1

# Decode hex pairs from offset i, failing on any invalid digit.
# local
def acr_quic__unhex_loop(s: str, i: int, acc: list[str]) -> str | None:
    if (i >= al_len(s)):
        return bytes_concat(reverse(acc))
    else:
        h = acr_quic__unhex_val(al_at(s, i))
        l = acr_quic__unhex_val(al_at(s, al_wrap((i + 1))))
        if ((h < 0) or (l < 0)):
            return None
        else:
            return acr_quic__unhex_loop(s, al_wrap((i + 2)), cons(acr_quic__b1((al_wrap((h << 4)) | l)), acc))

# Decode a hex string to bytes, or nil for odd length or invalid digits.
def acr_quic__quic_unhex(s: str) -> str | None:
    if al_num_eq((al_len(s) & 1), 1):
        return None
    else:
        return acr_quic__unhex_loop(s, 0, None)

# Decode a trusted constant hex string, failing loudly on a typo.
# local
def acr_quic__hexc(s: str) -> str:
    r = acr_quic__quic_unhex(s)
    if (r is None):
        raise RuntimeError("acr_quic: bad hex constant")
    else:
        return r

# Largest varint this implementation represents (fixnum ceiling 2^60-1, below the RFC's 2^62-1).
# local
def acr_quic__vlq_ceiling() -> int:
    return 1152921504606846975

# Minimal encoded size of v in bytes (1, 2, 4 or 8).
def acr_quic__quic_vlq_len(v: int) -> int:
    if (v < 64):
        return 1
    elif (v < 16384):
        return 2
    elif (v < 1073741824):
        return 4
    else:
        return 8

# Minimal varint encoding of v, or nil when v is negative or above the fixnum ceiling.
def acr_quic__quic_vlq_encode(v: int) -> str | None:
    if ((v < 0) or (v > acr_quic__vlq_ceiling())):
        return None
    elif (v < 64):
        return acr_quic__b1(v)
    elif (v < 16384):
        return acr_quic__be16((v | 16384))
    elif (v < 1073741824):
        return acr_quic__be32((v | 2147483648))
    else:
        return (acr_quic__be32(((v >> 32) | 3221225472)) + acr_quic__be32(v))

# Encode a varint the implementation produced itself; an out-of-range value is a bug.
# local
def acr_quic__vlq(v: int) -> str:
    e = acr_quic__quic_vlq_encode(v)
    if (e is None):
        raise RuntimeError("acr_quic: varint out of range")
    else:
        return e

# Encoded size announced by the two high bits of the first byte.
# local
def acr_quic__vlq_size_at(s: str, off: int) -> int:
    return al_wrap((1 << ((al_at(s, off) >> 6) & 63)))

# True when a complete varint fits before end and its value stays within the fixnum ceiling.
# local
def acr_quic__vlq_ok(s: str, off: int, end: int) -> bool:
    return (
        al_bool((off >= 0)) and
        (
            al_bool((off < end)) and
            (
                al_bool((al_wrap((off + acr_quic__vlq_size_at(s, off))) <= end)) and
                (al_bool((al_at(s, off) < 192)) or al_bool(((al_at(s, off) & 63) < 16)))
            )
        )
    )

# Value of the varint at off (caller has checked vlq-ok).
# local
def acr_quic__vlq_at(s: str, off: int) -> int:
    return acr_quic__be_int(s, al_wrap((off + 1)), al_wrap((off + acr_quic__vlq_size_at(s, off))), (al_at(s, off) & 63))

# Decode a varint at off as (value . next-offset), or nil when truncated or overflowing.
def acr_quic__quic_vlq_decode(s: str, off: int) -> tuple[int, int] | None:
    if al_truthy(acr_quic__vlq_ok(s, off, al_len(s))):
        return cons(acr_quic__vlq_at(s, off), al_wrap((off + acr_quic__vlq_size_at(s, off))))
    else:
        return None

# Like quic-vlq-decode but also rejects non-minimal encodings (required for frame types).
def acr_quic__quic_vlq_decode_min(s: str, off: int) -> tuple[int, int] | None:
    if (al_truthy(acr_quic__vlq_ok(s, off, al_len(s))) and
        al_num_eq(acr_quic__vlq_size_at(s, off), acr_quic__quic_vlq_len(acr_quic__vlq_at(s, off)))):
        return cons(acr_quic__vlq_at(s, off), al_wrap((off + acr_quic__vlq_size_at(s, off))))
    else:
        return None

# Read n consecutive varints before end as (values . next-offset), or nil when malformed.
# local
def acr_quic__vlqs(s: str, off: int, end: int, n: int, acc: list[int]) -> tuple[list[int], int] | None:
    if (n <= 0):
        return cons(reverse(acc), off)
    elif al_truthy(acr_quic__vlq_ok(s, off, end)):
        return acr_quic__vlqs(s, al_wrap((off + acr_quic__vlq_size_at(s, off))), end, al_wrap((n - 1)), cons(acr_quic__vlq_at(s, off), acc))
    else:
        return None

# Bytes needed to encode pn so the peer can recover it given our largest acknowledged packet.
def acr_quic__quic_pn_encode_len(pn: int, largest_acked: int) -> int:
    num = (al_wrap((pn + 1)) if (largest_acked < 0) else al_wrap((pn - largest_acked)))
    if (num < 128):
        return 1
    elif (num < 32768):
        return 2
    elif (num < 8388608):
        return 3
    else:
        return 4

# Recover a full packet number from its truncated nbits encoding (RFC 9000 Appendix A.3).
def acr_quic__quic_pn_decode(largest: int, truncated: int, nbits: int) -> int:
    expected = (0 if (largest < 0) else (acr_quic__vlq_ceiling() if (largest >= acr_quic__vlq_ceiling()) else al_wrap((largest + 1))))
    win = al_wrap((1 << (acr_quic__imax(1, acr_quic__imin(32, nbits)) & 63)))
    hwin = (win >> 1)
    mask = al_wrap((win - 1))
    cand = (al_wrap((expected - (expected & mask))) | truncated)
    if ((cand <= al_wrap((expected - hwin))) and (cand < al_wrap((acr_quic__vlq_ceiling() - win)))):
        return al_wrap((cand + win))
    elif ((al_wrap((cand - hwin)) > expected) and (cand >= win)):
        return al_wrap((cand - win))
    else:
        return cand

# Low n bytes of pn, big-endian.
# local
def acr_quic__pn_bytes(pn: int, n: int) -> str:
    return al_sub(acr_quic__be32(pn), al_wrap((4 - n)), 4)

# QUIC frames; FAck ranges are descending (largest . smallest) pairs, FBlocked kind is the
# wire type 0x14..0x17 (DATA_BLOCKED, STREAM_DATA_BLOCKED, STREAMS_BLOCKED bidi/uni).
@dataclass(frozen=True)
class AcrQuic__FPadding:
    n: int

@dataclass(frozen=True)
class AcrQuic__FPing:
    pass

@dataclass(frozen=True)
class AcrQuic__FAck:
    delay: int
    ranges: list[tuple[int, int]]

@dataclass(frozen=True)
class AcrQuic__FResetStream:
    sid: int
    code: int
    final: int

@dataclass(frozen=True)
class AcrQuic__FStopSending:
    sid: int
    code: int

@dataclass(frozen=True)
class AcrQuic__FCrypto:
    off: int
    data: str

@dataclass(frozen=True)
class AcrQuic__FNewToken:
    token: str

@dataclass(frozen=True)
class AcrQuic__FStream:
    sid: int
    off: int
    data: str
    fin: bool

@dataclass(frozen=True)
class AcrQuic__FMaxData:
    limit: int

@dataclass(frozen=True)
class AcrQuic__FMaxStreamData:
    sid: int
    limit: int

@dataclass(frozen=True)
class AcrQuic__FMaxStreams:
    bidi: bool
    limit: int

@dataclass(frozen=True)
class AcrQuic__FBlocked:
    kind: int
    sid: int
    limit: int

@dataclass(frozen=True)
class AcrQuic__FPathChallenge:
    data: str

@dataclass(frozen=True)
class AcrQuic__FPathResponse:
    data: str

@dataclass(frozen=True)
class AcrQuic__FConnClose:
    app: bool
    code: int
    ftype: int
    reason: str

@dataclass(frozen=True)
class AcrQuic__FHandshakeDone:
    pass

AcrQuic__QFrame = AcrQuic__FPadding | AcrQuic__FPing | AcrQuic__FAck | AcrQuic__FResetStream | AcrQuic__FStopSending | AcrQuic__FCrypto | AcrQuic__FNewToken | AcrQuic__FStream | AcrQuic__FMaxData | AcrQuic__FMaxStreamData | AcrQuic__FMaxStreams | AcrQuic__FBlocked | AcrQuic__FPathChallenge | AcrQuic__FPathResponse | AcrQuic__FConnClose | AcrQuic__FHandshakeDone

# Encode the additional ACK ranges as gap/length varint pairs after the first range.
# local
def acr_quic__enc_ack_ranges(prev_lo: int, rs: list[tuple[int, int]], acc: list[str]) -> str:
    if (rs is None):
        return bytes_concat(reverse(acc))
    else:
        hi = head(head(rs))
        lo = tail(head(rs))
        return acr_quic__enc_ack_ranges(lo, tail(rs), cons(
            (acr_quic__vlq(al_wrap((al_wrap((prev_lo - hi)) - 2))) + acr_quic__vlq(al_wrap((hi - lo)))),
            acc
        ))

# Encode an ACK frame (type 0x02) from descending ranges.
# local
def acr_quic__enc_ack(delay: int, rs: list[tuple[int, int]]) -> str:
    hi = head(head(rs))
    lo = tail(head(rs))
    return (acr_quic__b1(2) + acr_quic__vlq(hi) + acr_quic__vlq(delay) + acr_quic__vlq(al_wrap((al_len(rs) - 1))) + acr_quic__vlq(al_wrap((hi - lo))) + acr_quic__enc_ack_ranges(lo, tail(rs), None))

# Wire encoding of one frame; STREAM frames always carry an explicit length.
def acr_quic__quic_encode_frame(f: AcrQuic__QFrame) -> str:
    match f:
        case AcrQuic__FPadding(n):
            return acr_quic__zeros(n)
        case AcrQuic__FPing():
            return acr_quic__b1(1)
        case AcrQuic__FAck(delay, rs):
            return acr_quic__enc_ack(delay, rs)
        case AcrQuic__FResetStream(sid, code, fin):
            return (acr_quic__b1(4) + acr_quic__vlq(sid) + acr_quic__vlq(code) + acr_quic__vlq(fin))
        case AcrQuic__FStopSending(sid, code):
            return (acr_quic__b1(5) + acr_quic__vlq(sid) + acr_quic__vlq(code))
        case AcrQuic__FCrypto(off, d):
            return (acr_quic__b1(6) + acr_quic__vlq(off) + acr_quic__vlq(al_len(d)) + d)
        case AcrQuic__FNewToken(tk):
            return (acr_quic__b1(7) + acr_quic__vlq(al_len(tk)) + tk)
        case AcrQuic__FStream(sid, off, d, fin):
            return (acr_quic__b1((10 | ((4 if (off > 0) else 0) | (1 if al_truthy(fin) else 0)))) + acr_quic__vlq(sid) + (acr_quic__vlq(off) if (off > 0) else "") + acr_quic__vlq(al_len(d)) + d)
        case AcrQuic__FMaxData(n):
            return (acr_quic__b1(16) + acr_quic__vlq(n))
        case AcrQuic__FMaxStreamData(sid, n):
            return (acr_quic__b1(17) + acr_quic__vlq(sid) + acr_quic__vlq(n))
        case AcrQuic__FMaxStreams(bidi, n):
            return (acr_quic__b1((18 if al_truthy(bidi) else 19)) + acr_quic__vlq(n))
        case AcrQuic__FBlocked(kind, sid, n):
            if al_num_eq(kind, 21):
                return (acr_quic__b1(21) + acr_quic__vlq(sid) + acr_quic__vlq(n))
            else:
                return (acr_quic__b1(kind) + acr_quic__vlq(n))
        case AcrQuic__FPathChallenge(d):
            return (acr_quic__b1(26) + d)
        case AcrQuic__FPathResponse(d):
            return (acr_quic__b1(27) + d)
        case AcrQuic__FConnClose(app, code, ft, reason):
            if al_truthy(app):
                return (acr_quic__b1(29) + acr_quic__vlq(code) + acr_quic__vlq(al_len(reason)) + reason)
            else:
                return (acr_quic__b1(28) + acr_quic__vlq(code) + acr_quic__vlq(ft) + acr_quic__vlq(al_len(reason)) + reason)
        case AcrQuic__FHandshakeDone():
            return acr_quic__b1(30)

# Encode frames into chunks, preserving order.
# local
def acr_quic__enc_frames_loop(fs: list[AcrQuic__QFrame], acc: list[str]) -> str:
    if (fs is None):
        return bytes_concat(reverse(acc))
    else:
        return acr_quic__enc_frames_loop(tail(fs), cons(acr_quic__quic_encode_frame(head(fs)), acc))

# Concatenated wire encoding of a frame list (a packet payload).
def acr_quic__quic_encode_frames(fs: list[AcrQuic__QFrame]) -> str:
    return acr_quic__enc_frames_loop(fs, None)

# Largest stream count we open or grant (index n has ID 4n+3, so more would pass the fixnum ceiling 2^60-1);
# received counts up to the RFC 9000 maximum 2^60 are legal and are clamped to it.
# local
def acr_quic__max_stream_count() -> int:
    return 288230376151711744

# Count a run of zero bytes (consecutive PADDING frames).
# local
def acr_quic__zero_run(s: str, i: int, end: int) -> int:
    if ((i < end) and al_num_eq(al_at(s, i), 0)):
        return acr_quic__zero_run(s, al_wrap((i + 1)), end)
    else:
        return i

# Stream count at off as (count . next-offset), nil when truncated or above the RFC 9000 maximum 2^60 (Sections
# 4.6, 18.2, 19.11, 19.14); 2^60's only encoding (d0 00 .. 00) exceeds the fixnum ceiling and reads as 2^60-1.
# local
def acr_quic__stream_count_at(s: str, off: int, end: int) -> tuple[int, int] | None:
    if al_truthy(acr_quic__vlq_ok(s, off, end)):
        return cons(acr_quic__vlq_at(s, off), al_wrap((off + acr_quic__vlq_size_at(s, off))))
    elif ((off >= 0) and
        (al_wrap((off + 8)) <= end) and
        al_num_eq(al_at(s, off), 208) and
        al_num_eq(acr_quic__zero_run(s, al_wrap((off + 1)), al_wrap((off + 8))), al_wrap((off + 8)))):
        return cons(acr_quic__vlq_ceiling(), al_wrap((off + 8)))
    else:
        return None

# Decode additional ACK ranges, rejecting any that would go below packet number zero.
# local
def acr_quic__dec_ack_ranges(s: str, p: int, end: int, n: int, prev_lo: int, acc: list[tuple[int, int]]) -> tuple[list[tuple[int, int]], int] | None:
    if (n <= 0):
        return cons(reverse(acc), p)
    else:
        r = acr_quic__vlqs(s, p, end, 2, None)
        if (r is None):
            return None
        else:
            gap = nth(0, head(r))
            rl = nth(1, head(r))
            if ((gap < 0) or (prev_lo < 2) or (gap > al_wrap((prev_lo - 2)))):
                return None
            else:
                hi = al_wrap((al_wrap((prev_lo - gap)) - 2))
                if ((rl < 0) or (rl > hi)):
                    return None
                else:
                    return acr_quic__dec_ack_ranges(s, tail(r), end, al_wrap((n - 1)), al_wrap((hi - rl)), cons(cons(hi, al_wrap((hi - rl))), acc))

# Decode an ACK frame body (ECN counts are parsed and discarded for type 0x03).
# local
def acr_quic__dec_ack(s: str, p: int, end: int, ecn: bool) -> tuple[AcrQuic__QFrame, int] | None:
    r = acr_quic__vlqs(s, p, end, 4, None)
    if (r is None):
        return None
    else:
        vs = head(r)
        largest = nth(0, vs)
        delay = nth(1, vs)
        cnt = nth(2, vs)
        first = nth(3, vs)
        if ((first > largest) or (cnt > 256)):
            return None
        else:
            rr = acr_quic__dec_ack_ranges(s, tail(r), end, cnt, al_wrap((largest - first)), None)
            if (rr is None):
                return None
            else:
                after = (acr_quic__vlqs(s, tail(rr), end, 3, None) if al_truthy(ecn) else cons(None, tail(rr)))
                if (after is None):
                    return None
                else:
                    return cons(AcrQuic__FAck(delay, cons(cons(largest, al_wrap((largest - first))), head(rr))), tail(after))

# Decode a varint length followed by that many bytes as (bytes . next), or nil.
# local
def acr_quic__dec_lenbytes(s: str, p: int, end: int) -> tuple[str, int] | None:
    if (not al_truthy(acr_quic__vlq_ok(s, p, end))):
        return None
    else:
        n = acr_quic__vlq_at(s, p)
        q = al_wrap((p + acr_quic__vlq_size_at(s, p)))
        if ((n < 0) or (n > al_wrap((end - q)))):
            return None
        else:
            return cons(al_sub(s, q, al_wrap((q + n))), al_wrap((q + n)))

# Decode a STREAM frame body using the OFF/LEN/FIN bits of its type byte.
# local
def acr_quic__dec_stream(s: str, p: int, end: int, ft: int) -> tuple[AcrQuic__QFrame, int] | None:
    if (not al_truthy(acr_quic__vlq_ok(s, p, end))):
        return None
    else:
        sid = acr_quic__vlq_at(s, p)
        p1 = al_wrap((p + acr_quic__vlq_size_at(s, p)))
        has_off = al_bool(al_num_eq((ft & 4), 4))
        has_len = al_bool(al_num_eq((ft & 2), 2))
        if (al_truthy(has_off) and (not al_truthy(acr_quic__vlq_ok(s, p1, end)))):
            return None
        else:
            off = (acr_quic__vlq_at(s, p1) if al_truthy(has_off) else 0)
            p2 = (al_wrap((p1 + acr_quic__vlq_size_at(s, p1))) if al_truthy(has_off) else p1)
            if (al_truthy(has_len) and (not al_truthy(acr_quic__vlq_ok(s, p2, end)))):
                return None
            else:
                n = (acr_quic__vlq_at(s, p2) if al_truthy(has_len) else al_wrap((end - p2)))
                p3 = (al_wrap((p2 + acr_quic__vlq_size_at(s, p2))) if al_truthy(has_len) else p2)
                if ((n < 0) or (n > al_wrap((end - p3))) or (off > al_wrap((acr_quic__vlq_ceiling() - n)))):
                    return None
                else:
                    return cons(
                        AcrQuic__FStream(sid, off, al_sub(s, p3, al_wrap((p3 + n))), al_bool(al_num_eq((ft & 1), 1))),
                        al_wrap((p3 + n))
                    )

# Decode a CONNECTION_CLOSE body (transport 0x1c carries the offending frame type).
# local
def acr_quic__dec_close(s: str, p: int, end: int, app: bool) -> tuple[AcrQuic__QFrame, int] | None:
    r = acr_quic__vlqs(s, p, end, (1 if al_truthy(app) else 2), None)
    if (r is None):
        return None
    else:
        rs = acr_quic__dec_lenbytes(s, tail(r), end)
        if (rs is None):
            return None
        else:
            return cons(
                AcrQuic__FConnClose(app, nth(0, head(r)), (0 if al_truthy(app) else nth(1, head(r))), head(rs)),
                tail(rs)
            )

# Decode a frame whose body is n varints, building it with mk.
# local
def acr_quic__dec_ints(s: str, p: int, end: int, n: int, mk: Callable[[list[int]], AcrQuic__QFrame]) -> tuple[AcrQuic__QFrame, int] | None:
    r = acr_quic__vlqs(s, p, end, n, None)
    if (r is None):
        return None
    else:
        return cons(mk(head(r)), tail(r))

# Decode the body of a non-PADDING frame of wire type ft starting at p.
# local
def acr_quic__dec_frame(s: str, p: int, end: int, ft: int) -> tuple[AcrQuic__QFrame, int] | None:
    if al_num_eq(ft, 1):
        return cons(AcrQuic__FPing(), p)
    elif (al_num_eq(ft, 2) or al_num_eq(ft, 3)):
        return acr_quic__dec_ack(s, p, end, al_bool(al_num_eq(ft, 3)))
    elif al_num_eq(ft, 4):
        return acr_quic__dec_ints(s, p, end, 3, (lambda v: AcrQuic__FResetStream(nth(0, v), nth(1, v), nth(2, v))))
    elif al_num_eq(ft, 5):
        return acr_quic__dec_ints(s, p, end, 2, (lambda v: AcrQuic__FStopSending(nth(0, v), nth(1, v))))
    elif al_num_eq(ft, 6):
        if (not al_truthy(acr_quic__vlq_ok(s, p, end))):
            return None
        else:
            rs = acr_quic__dec_lenbytes(s, al_wrap((p + acr_quic__vlq_size_at(s, p))), end)
            if ((rs is None) or
                (acr_quic__vlq_at(s, p) > al_wrap((acr_quic__vlq_ceiling() - al_len(head(rs)))))):
                return None
            else:
                return cons(AcrQuic__FCrypto(acr_quic__vlq_at(s, p), head(rs)), tail(rs))
    elif al_num_eq(ft, 7):
        rs = acr_quic__dec_lenbytes(s, p, end)
        if ((rs is None) or al_num_eq(al_len(head(rs)), 0)):
            return None
        else:
            return cons(AcrQuic__FNewToken(head(rs)), tail(rs))
    elif ((ft >= 8) and (ft <= 15)):
        return acr_quic__dec_stream(s, p, end, ft)
    elif al_num_eq(ft, 16):
        return acr_quic__dec_ints(s, p, end, 1, (lambda v: AcrQuic__FMaxData(nth(0, v))))
    elif al_num_eq(ft, 17):
        return acr_quic__dec_ints(s, p, end, 2, (lambda v: AcrQuic__FMaxStreamData(nth(0, v), nth(1, v))))
    elif (al_num_eq(ft, 18) or al_num_eq(ft, 19)):
        r = acr_quic__stream_count_at(s, p, end)
        if (r is None):
            return None
        else:
            return cons(AcrQuic__FMaxStreams(al_bool(al_num_eq(ft, 18)), head(r)), tail(r))
    elif al_num_eq(ft, 21):
        return acr_quic__dec_ints(s, p, end, 2, (lambda v: AcrQuic__FBlocked(21, nth(0, v), nth(1, v))))
    elif al_num_eq(ft, 20):
        return acr_quic__dec_ints(s, p, end, 1, (lambda v: AcrQuic__FBlocked(20, 0, nth(0, v))))
    elif (al_num_eq(ft, 22) or al_num_eq(ft, 23)):
        r = acr_quic__stream_count_at(s, p, end)
        if (r is None):
            return None
        else:
            return cons(AcrQuic__FBlocked(ft, 0, head(r)), tail(r))
    elif (al_num_eq(ft, 26) or al_num_eq(ft, 27)):
        if (al_wrap((p + 8)) > end):
            return None
        else:
            return cons(
                (
                    AcrQuic__FPathChallenge(al_sub(s, p, al_wrap((p + 8))))
                    if al_num_eq(ft, 26)
                    else AcrQuic__FPathResponse(al_sub(s, p, al_wrap((p + 8))))
                ),
                al_wrap((p + 8))
            )
    elif (al_num_eq(ft, 28) or al_num_eq(ft, 29)):
        return acr_quic__dec_close(s, p, end, al_bool(al_num_eq(ft, 29)))
    elif al_num_eq(ft, 30):
        return cons(AcrQuic__FHandshakeDone(), p)
    else:
        return None

# Decode frames until end; frame types must be minimally encoded and fully present.
# local
def acr_quic__dec_frames_loop(s: str, off: int, end: int, acc: list[AcrQuic__QFrame]) -> list[AcrQuic__QFrame] | None:
    if (off >= end):
        return reverse(acc)
    elif (not al_truthy(acr_quic__vlq_ok(s, off, end))):
        return None
    else:
        ft = acr_quic__vlq_at(s, off)
        sz = acr_quic__vlq_size_at(s, off)
        if (not al_num_eq(sz, acr_quic__quic_vlq_len(ft))):
            return None
        elif al_num_eq(ft, 0):
            stop = acr_quic__zero_run(s, off, end)
            return acr_quic__dec_frames_loop(s, stop, end, cons(AcrQuic__FPadding(al_wrap((stop - off))), acc))
        else:
            r = acr_quic__dec_frame(s, al_wrap((off + sz)), end, ft)
            if (r is None):
                return None
            else:
                return acr_quic__dec_frames_loop(s, tail(r), end, cons(head(r), acc))

# Decode a packet payload into frames, or nil when empty or malformed (FRAME_ENCODING_ERROR).
def acr_quic__quic_decode_frames(payload: str) -> list[AcrQuic__QFrame] | None:
    if al_num_eq(al_len(payload), 0):
        return None
    else:
        return acr_quic__dec_frames_loop(payload, 0, al_len(payload), None)

# True when a frame obliges the peer to acknowledge its packet.
# local
def acr_quic__frame_eliciting(f: AcrQuic__QFrame) -> bool:
    match f:
        case AcrQuic__FPadding(_):
            return None
        case AcrQuic__FAck(_, _):
            return None
        case AcrQuic__FConnClose(_, _, _, _):
            return None
        case _:
            return True

# True when any frame in fs is ack-eliciting.
# local
def acr_quic__frames_eliciting(fs: list[AcrQuic__QFrame]) -> bool:
    if (fs is None):
        return None
    elif al_truthy(acr_quic__frame_eliciting(head(fs))):
        return True
    else:
        return acr_quic__frames_eliciting(tail(fs))

# Packet protection material for one direction of one packet number space ("" key = absent).
@dataclass(frozen=True)
class AcrQuic__QKeys:
    key: str
    iv: str
    hp: str

# Parsed but still protected packet header; pnoff and end are offsets into the packet bytes.
@dataclass(frozen=True)
class AcrQuic__QHdr:
    long: bool
    ptype: int
    dcid: str
    scid: str
    token: str
    pnoff: int
    end: int

# Successfully authenticated packet: full packet number, plaintext payload, unmasked first byte.
@dataclass(frozen=True)
class AcrQuic__QPacket:
    pn: int
    payload: str
    first: int

# Absent key material for spaces whose keys are not yet derived or already discarded.
# local
def acr_quic__no_keys() -> AcrQuic__QKeys:
    return acr_quic__make_qkeys("", "", "")

# True when the keys can protect packets.
# local
def acr_quic__keys_ok(k: AcrQuic__QKeys) -> bool:
    return al_bool(al_num_eq(al_len(acr_quic__qkeys_key(k)), 32))

# Derive ChaCha20-Poly1305 packet keys from a traffic secret with the RFC 9001 labels.
def acr_quic__quic_derive_keys(secret: str) -> AcrQuic__QKeys:
    return acr_quic__make_qkeys(
        tls.hkdf_expand_label(secret, "quic key", "", 32),
        tls.hkdf_expand_label(secret, "quic iv", "", 12),
        tls.hkdf_expand_label(secret, "quic hp", "", 32)
    )

# RFC 9001 Section 5.2 Initial secrets (client . server) for the client's original DCID.
def acr_quic__quic_initial_secrets(odcid: str) -> tuple[str, str]:
    init = tls.hkdf_extract(acr_quic__hexc("38762cf7f55934b34d179ae6a4c80cadccbb7f0a"), odcid)
    return cons(
        tls.hkdf_expand_label(init, "client in", "", 32),
        tls.hkdf_expand_label(init, "server in", "", 32)
    )

# Per-packet AEAD nonce: the IV XORed with the left-padded packet number.
# local
def acr_quic__pn_nonce(iv: str, pn: int) -> str:
    return acr_quic__xor_bytes(iv, (acr_quic__zeros(4) + acr_quic__be64(pn)))

# ChaCha20 header protection mask (RFC 9001 Section 5.4.4): counter and nonce come from the sample.
# local
def acr_quic__hp_mask(hp: str, sample: str) -> str:
    return al_sub((tls.chacha20_block(hp, bytes_u32_at(sample, 0), al_sub(sample, 4, 16))), 0, 5)

# Append zero bytes (PADDING frames) until payload has at least n bytes.
# local
def acr_quic__pad_min(payload: str, n: int) -> str:
    if (al_len(payload) >= n):
        return payload
    else:
        return (payload + acr_quic__zeros(al_wrap((n - al_len(payload)))))

# Encrypt payload under hdr (ending with the packet number) and apply header protection.
# local
def acr_quic__protect(hdr: str, pnoff: int, pnlen: int, pn: int, payload: str, k: AcrQuic__QKeys, long: bool) -> str:
    ct = tls.aead_encrypt(
        acr_quic__qkeys_key(k),
        acr_quic__pn_nonce(acr_quic__qkeys_iv(k), pn),
        hdr,
        payload
    )
    soff = al_wrap((4 - pnlen))
    mask = acr_quic__hp_mask(acr_quic__qkeys_hp(k), al_sub(ct, soff, al_wrap((soff + 16))))
    b0 = (al_at(hdr, 0) ^ (al_at(mask, 0) & (15 if al_truthy(long) else 31)))
    pnm = acr_quic__xor_bytes(al_sub(hdr, pnoff, al_wrap((pnoff + pnlen))), al_sub(mask, 1, al_wrap((1 + pnlen))))
    return (acr_quic__b1(b0) + al_sub(hdr, 1, pnoff) + pnm + ct)

# Build a protected 1-RTT short header packet (spin and key phase bits zero).
def acr_quic__quic_protect_short(dcid: str, pn: int, largest_acked: int, payload: str, k: AcrQuic__QKeys) -> str:
    pnlen = acr_quic__quic_pn_encode_len(pn, largest_acked)
    hdr = (acr_quic__b1((64 | al_wrap((pnlen - 1)))) + dcid + acr_quic__pn_bytes(pn, pnlen))
    return acr_quic__protect(hdr, al_wrap((1 + al_len(dcid))), pnlen, pn, acr_quic__pad_min(payload, al_wrap((4 - pnlen))), k, None)

# Build a protected long header packet; ptype 0 is Initial (with token) and 2 is Handshake.
def acr_quic__quic_protect_long(ptype: int, dcid: str, scid: str, token: str, pn: int, largest_acked: int, payload: str, k: AcrQuic__QKeys) -> str:
    pnlen = acr_quic__quic_pn_encode_len(pn, largest_acked)
    pl = acr_quic__pad_min(payload, al_wrap((4 - pnlen)))
    h0 = (acr_quic__b1((192 | (al_wrap((ptype << 4)) | al_wrap((pnlen - 1))))) + acr_quic__be32(1) + acr_quic__b1(al_len(dcid)) + dcid + acr_quic__b1(al_len(scid)) + scid + ((acr_quic__vlq(al_len(token)) + token) if al_num_eq(ptype, 0) else ""))
    lenv = acr_quic__vlq(al_wrap((pnlen + al_wrap((al_len(pl) + 16)))))
    hdr = (h0 + lenv + acr_quic__pn_bytes(pn, pnlen))
    return acr_quic__protect(hdr, al_wrap((al_len(h0) + al_len(lenv))), pnlen, pn, pl, k, True)

# Parse the invariant and version 1 header fields of the first packet in s; short headers use
# short-dcid-len. Returns nil for malformed, Retry, 0-RTT-less version mismatches and truncation.
def acr_quic__quic_parse_header(s: str, short_dcid_len: int) -> AcrQuic__QHdr | None:
    n = al_len(s)
    if (n < 1):
        return None
    elif al_num_eq((al_at(s, 0) & 64), 0):
        return None
    elif al_num_eq((al_at(s, 0) & 128), 0):
        if ((short_dcid_len < 0) or (short_dcid_len > 20) or (n < al_wrap((1 + short_dcid_len)))):
            return None
        else:
            return acr_quic__make_qhdr(
                None,
                3,
                al_sub(s, 1, al_wrap((1 + short_dcid_len))),
                "",
                "",
                al_wrap((1 + short_dcid_len)),
                n
            )
    elif ((n < 7) or (not al_num_eq(acr_quic__rd32(s, 1), 1))):
        return None
    else:
        ptype = ((al_at(s, 0) >> 4) & 3)
        dl = al_at(s, 5)
        p1 = al_wrap((6 + dl))
        if ((dl > 20) or (p1 >= n) or al_num_eq(ptype, 3)):
            return None
        else:
            sl = al_at(s, p1)
            p2 = al_wrap((al_wrap((p1 + 1)) + sl))
            if ((sl > 20) or (p2 > n)):
                return None
            else:
                tk = (acr_quic__dec_lenbytes(s, p2, n) if al_num_eq(ptype, 0) else cons("", p2))
                if ((tk is None) or (not al_truthy(acr_quic__vlq_ok(s, tail(tk), n)))):
                    return None
                else:
                    plen = acr_quic__vlq_at(s, tail(tk))
                    pnoff = al_wrap((tail(tk) + acr_quic__vlq_size_at(s, tail(tk))))
                    if ((plen < 0) or (plen > al_wrap((n - pnoff)))):
                        return None
                    else:
                        return acr_quic__make_qhdr(
                            True,
                            ptype,
                            al_sub(s, 6, p1),
                            al_sub(s, al_wrap((p1 + 1)), p2),
                            head(tk),
                            pnoff,
                            al_wrap((pnoff + plen))
                        )

# True when the reserved bits of an unmasked first byte are set (long 0x0c, short 0x18).
# local
def acr_quic__reserved_set(long: bool, b0: int) -> bool:
    return al_bool((not al_num_eq((b0 & (12 if al_truthy(long) else 24)), 0)))

# Remove header protection and authenticate the packet; nil on any failure, including nonzero
# reserved bits after unmasking and a short header Key Phase of 1 (key updates are not implemented).
def acr_quic__quic_unprotect(pkt: str, h: AcrQuic__QHdr, k: AcrQuic__QKeys, largest: int) -> AcrQuic__QPacket | None:
    up = acr_quic__unprotect_any(pkt, h, k, largest)
    if ((up is None) or
        al_truthy(acr_quic__reserved_set(acr_quic__qhdr_long(h), acr_quic__qpacket_first(up)))):
        return None
    else:
        return up

# Header protection removal and AEAD authentication leaving the reserved bits to the caller, which
# must close with PROTOCOL_VIOLATION when they are set (RFC 9000 Section 17.2); a short header with
# Key Phase 1 is dropped before decryption since this endpoint never holds next-phase keys.
# local
def acr_quic__unprotect_any(pkt: str, h: AcrQuic__QHdr, k: AcrQuic__QKeys, largest: int) -> AcrQuic__QPacket | None:
    pnoff = acr_quic__qhdr_pnoff(h)
    end = acr_quic__qhdr_end(h)
    long = acr_quic__qhdr_long(h)
    if ((not al_truthy(acr_quic__keys_ok(k))) or (al_wrap((pnoff + 20)) > end) or (end > al_len(pkt))):
        return None
    else:
        mask = acr_quic__hp_mask(acr_quic__qkeys_hp(k), al_sub(pkt, al_wrap((pnoff + 4)), al_wrap((pnoff + 20))))
        b0 = (al_at(pkt, 0) ^ (al_at(mask, 0) & (15 if al_truthy(long) else 31)))
        pnlen = al_wrap(((b0 & 3) + 1))
        pnraw = acr_quic__xor_bytes(al_sub(pkt, pnoff, al_wrap((pnoff + pnlen))), al_sub(mask, 1, al_wrap((1 + pnlen))))
        pn = acr_quic__quic_pn_decode(largest, acr_quic__be_int(pnraw, 0, al_len(pnraw), 0), al_wrap((8 * pnlen)))
        if ((not al_truthy(long)) and al_num_eq((b0 & 4), 4)):
            return None
        else:
            hdr = (acr_quic__b1(b0) + al_sub(pkt, 1, pnoff) + pnraw)
            pt = tls.aead_decrypt(
                acr_quic__qkeys_key(k),
                acr_quic__pn_nonce(acr_quic__qkeys_iv(k), pn),
                hdr,
                al_sub(pkt, al_wrap((pnoff + pnlen)), end)
            )
            if (pt is None):
                return None
            else:
                return acr_quic__make_qpacket(pn, pt, b0)

# Endpoint configuration: Ed25519 seed (server), server public key (server) or pinned key (client,
# "" accepts any key that proves possession), ALPN, simulated loss (drop every Nth outbound 1-RTT
# ack-eliciting packet, 0 = off), idle timeout, flow control windows and the peer stream limit.
@dataclass(frozen=True)
class AcrQuic__QuicConfig:
    seed: str
    pub: str
    alpn: str
    drop_every: int
    idle_ms: int
    max_data: int
    max_stream_data: int
    max_streams: int

# Server Ed25519 identity: 32-byte private seed and raw public key.
@dataclass(frozen=True)
class AcrQuic__QuicIdentity:
    seed: str
    pub: str

# Snapshot of connection state: state 0 handshake, 1 established, 2 closing, 3 draining/closed;
# close codes are -1 until a CONNECTION_CLOSE is received (peer) or sent (local).
@dataclass(frozen=True)
class AcrQuic__QuicStats:
    state: int
    cwnd: int
    ssthresh: int
    bif: int
    sent: int
    recv: int
    lost: int
    retx: int
    dropped: int
    srtt_us: int
    peer_code: int
    local_code: int
    streams: int

# Mailbox protocol of the QUIC endpoint (listener) and connection actors.
@dataclass(frozen=True)
class AcrQuic__QDgram:
    data: str
    ip: str
    port: int

@dataclass(frozen=True)
class AcrQuic__QOpen:
    reply: Pid[AcrQuic__QReply]
    tag: int
    bidi: bool

@dataclass(frozen=True)
class AcrQuic__QSend:
    reply: Pid[AcrQuic__QReply]
    tag: int
    sid: int
    data: str
    fin: bool

@dataclass(frozen=True)
class AcrQuic__QRecv:
    reply: Pid[AcrQuic__QReply]
    tag: int
    sid: int
    tmo: int

@dataclass(frozen=True)
class AcrQuic__QReset:
    reply: Pid[AcrQuic__QReply]
    tag: int
    sid: int
    code: int

@dataclass(frozen=True)
class AcrQuic__QAcceptStream:
    reply: Pid[AcrQuic__QReply]
    tag: int
    tmo: int

@dataclass(frozen=True)
class AcrQuic__QWaitReady:
    reply: Pid[AcrQuic__QReply]
    tag: int
    tmo: int

@dataclass(frozen=True)
class AcrQuic__QClose:
    reply: Pid[AcrQuic__QReply]
    tag: int
    code: int
    reason: str

@dataclass(frozen=True)
class AcrQuic__QInfo:
    reply: Pid[AcrQuic__QReply]
    tag: int

@dataclass(frozen=True)
class AcrQuic__QConnUp:
    conn: Pid[AcrQuic__QMsg]

@dataclass(frozen=True)
class AcrQuic__QConnDown:
    cids: list[str]

@dataclass(frozen=True)
class AcrQuic__QAccept:
    reply: Pid[AcrQuic__QReply]
    tag: int
    tmo: int

@dataclass(frozen=True)
class AcrQuic__QStop:
    reply: Pid[AcrQuic__QReply]
    tag: int

AcrQuic__QMsg = AcrQuic__QDgram | AcrQuic__QOpen | AcrQuic__QSend | AcrQuic__QRecv | AcrQuic__QReset | AcrQuic__QAcceptStream | AcrQuic__QWaitReady | AcrQuic__QClose | AcrQuic__QInfo | AcrQuic__QConnUp | AcrQuic__QConnDown | AcrQuic__QAccept | AcrQuic__QStop

# Replies to API callers, correlated by the caller's tag. QRData: ok nil means error/reset/closed,
# ok t with empty data and fin nil means the receive timed out.
@dataclass(frozen=True)
class AcrQuic__QRBool:
    tag: int
    ok: bool

@dataclass(frozen=True)
class AcrQuic__QRInt:
    tag: int
    v: int

@dataclass(frozen=True)
class AcrQuic__QRData:
    tag: int
    data: str
    fin: bool
    ok: bool

@dataclass(frozen=True)
class AcrQuic__QRConn:
    tag: int
    conn: Pid[AcrQuic__QMsg] | None

@dataclass(frozen=True)
class AcrQuic__QRInfo:
    tag: int
    info: AcrQuic__QuicStats

AcrQuic__QReply = AcrQuic__QRBool | AcrQuic__QRInt | AcrQuic__QRData | AcrQuic__QRConn | AcrQuic__QRInfo

# Handle to a QUIC connection actor.
@dataclass(frozen=True)
class AcrQuic__QuicConn:
    pid: Pid[AcrQuic__QMsg]
    client: bool

# Handle to a QUIC listener (endpoint actor, bound port and UDP socket handle).
@dataclass(frozen=True)
class AcrQuic__QuicListener:
    pid: Pid[AcrQuic__QMsg]
    port: int
    fd: int

# Create a fresh server identity from the kernel CSPRNG.
# !caps: !fs-ro
def acr_quic__quic_new_identity() -> AcrQuic__QuicIdentity:
    cert = tls.acr_tls_self_signed_cert()
    pub = tls.acr_tls_cert_pubkey(head(cert))
    if (pub is None):
        raise RuntimeError("acr_quic: identity generation failed")
    else:
        return acr_quic__make_quicidentity(tail(cert), pub)

# Server configuration with defaults (30 s idle, 1 MiB connection / 256 KiB stream windows).
def acr_quic__quic_server_config(id: AcrQuic__QuicIdentity, alpn: str) -> AcrQuic__QuicConfig:
    return acr_quic__make_quicconfig(
        acr_quic__quicidentity_seed(id),
        acr_quic__quicidentity_pub(id),
        alpn,
        0,
        30000,
        1048576,
        262144,
        100
    )

# Client configuration pinning the server Ed25519 key (pin "" accepts any authenticated key).
def acr_quic__quic_client_config(pin: str, alpn: str) -> AcrQuic__QuicConfig:
    return acr_quic__make_quicconfig("", pin, alpn, 0, 30000, 1048576, 262144, 100)

# Enable deterministic simulated loss of every nth outbound 1-RTT ack-eliciting packet.
def acr_quic__quic_config_with_drop(c: AcrQuic__QuicConfig, n: int) -> AcrQuic__QuicConfig:
    return acr_quic__quicconfig_with_drop_every(c, n)

# Override the advertised connection and per-stream receive windows.
def acr_quic__quic_config_with_windows(c: AcrQuic__QuicConfig, max_data: int, max_stream_data: int) -> AcrQuic__QuicConfig:
    return acr_quic__quicconfig_with_max_stream_data(
        acr_quic__quicconfig_with_max_data(c, max_data),
        max_stream_data
    )

# One sent ack-eliciting packet awaiting acknowledgement.
@dataclass(frozen=True)
class AcrQuic__QSent:
    pn: int
    time: int
    size: int
    frames: list[AcrQuic__QFrame]

# Out-of-order reassembly chunks of one CRYPTO or STREAM receive side, ordered by start offset: an AVL
# tree whose nodes cache their height and chunk count (CkTip is the empty tree).
@dataclass(frozen=True)
class AcrQuic__CkTip:
    pass

@dataclass(frozen=True)
class AcrQuic__CkNode:
    l: AcrQuic__ChunkTree
    k: int
    v: str
    r: AcrQuic__ChunkTree
    h: int
    n: int

AcrQuic__ChunkTree = AcrQuic__CkTip | AcrQuic__CkNode

# In-flight packets of one packet number space, ordered by packet number: an AVL tree whose nodes cache
# their height, packet count and latest send time (SnTip is the empty tree).
@dataclass(frozen=True)
class AcrQuic__SnTip:
    pass

@dataclass(frozen=True)
class AcrQuic__SnNode:
    l: AcrQuic__SentTree
    p: AcrQuic__QSent
    r: AcrQuic__SentTree
    h: int
    n: int
    tmax: int

AcrQuic__SentTree = AcrQuic__SnTip | AcrQuic__SnNode

# One packet number space: numbering, received ranges and replay floor, sent packets, queued frames, CRYPTO
# stream state (reassembly chunks, contiguous offset, unparsed handshake bytes) and keys.
@dataclass(frozen=True)
class AcrQuic__QSpace:
    next_pn: int
    largest_rx: int
    rx_ranges: list[tuple[int, int]]
    rx_floor: int
    ack_pending: bool
    largest_acked: int
    sent: AcrQuic__SentTree
    pending: list[AcrQuic__QFrame]
    crypto_tx: int
    crypto_rx: AcrQuic__ChunkTree
    crypto_rx_off: int
    crypto_buf: str
    tx: AcrQuic__QKeys
    rx: AcrQuic__QKeys

# One stream: send buffer/offset/FIN/peer limit/reset, and receive reassembly, readable queue
# (reversed), final size, highest offset, advertised limit, bytes read and reset code.
@dataclass(frozen=True)
class AcrQuic__QStream:
    id: int
    tx_buf: str
    tx_off: int
    tx_fin: bool
    tx_fin_sent: bool
    tx_max: int
    tx_reset: bool
    rx_chunks: AcrQuic__ChunkTree
    rx_off: int
    rx_ready: list[str]
    rx_ready_len: int
    rx_fin: int
    rx_high: int
    rx_max: int
    rx_read: int
    rx_reset: int
    fin_delivered: bool

# RFC 9002 congestion and RTT state (nanoseconds).
@dataclass(frozen=True)
class AcrQuic__QCong:
    cwnd: int
    ssthresh: int
    bif: int
    recovery: int
    srtt: int
    rttvar: int
    latest: int
    pto_count: int
    probes: int

# Connection flow control and stream accounting.
@dataclass(frozen=True)
class AcrQuic__QFlow:
    peer_max_data: int
    tx_data: int
    rx_max_data: int
    rx_data: int
    rx_read: int
    peer_sd_bl: int
    peer_sd_br: int
    peer_sd_uni: int
    peer_max_bidi: int
    peer_max_uni: int
    next_bidi: int
    next_uni: int
    peer_bidi_count: int
    peer_uni_count: int
    our_max_bidi: int
    our_max_uni: int
    peer_bidi_closed: int
    peer_uni_closed: int

# Packet counters.
@dataclass(frozen=True)
class AcrQuic__QCnt:
    sent: int
    recv: int
    lost: int
    retx: int
    dropped: int
    app_elic: int

# Handshake secrets and progress (client steps 0..5, server steps 10..12).
@dataclass(frozen=True)
class AcrQuic__QHs:
    priv: str
    pub: str
    random: str
    transcript: str
    hs_secret: str
    c_hs: str
    s_hs: str
    peer_key: str
    step: int

# A blocked API call waiting for data, a peer stream or handshake completion.
@dataclass(frozen=True)
class AcrQuic__QPend:
    reply: Pid[AcrQuic__QReply]
    tag: int
    sid: int
    deadline: int

# Complete connection actor state; born, rx-bytes, tx-bytes and validated drive the server
# handshake timeout and the RFC 9000 Section 8.1 anti-amplification limit, and path-resps counts
# queued PATH_RESPONSE frames so a PATH_CHALLENGE flood cannot grow the send queue.
@dataclass(frozen=True)
class AcrQuic__QConn:
    client: bool
    fd: int
    ip: str
    port: int
    dcid: str
    scid: str
    odcid: str
    cfg: AcrQuic__QuicConfig
    state: int
    sp0: AcrQuic__QSpace
    sp1: AcrQuic__QSpace
    sp2: AcrQuic__QSpace
    streams: dict[int, AcrQuic__QStream]
    sendq: list[int]
    new_streams: list[int]
    flow: AcrQuic__QFlow
    cc: AcrQuic__QCong
    cnt: AcrQuic__QCnt
    hs: AcrQuic__QHs
    reads: list[AcrQuic__QPend]
    accepts: list[AcrQuic__QPend]
    readys: list[AcrQuic__QPend]
    endpoint: Pid[AcrQuic__QMsg] | None
    early: list[str]
    last_rx: int
    err_code: int
    err_reason: str
    peer_code: int
    local_code: int
    close_req: AcrQuic__QPend | None
    close_code: int
    close_reason: str
    close_dgram: str
    close_resends: int
    close_due: bool
    linger: int
    discard: int
    announced: bool
    born: int
    rx_bytes: int
    tx_bytes: int
    validated: bool
    path_resps: int

# Fresh packet number space with the given keys.
# local
def acr_quic__new_space(tx: AcrQuic__QKeys, rx: AcrQuic__QKeys) -> AcrQuic__QSpace:
    return acr_quic__make_qspace(
        0,
        -1,
        None,
        0,
        None,
        -1,
        AcrQuic__SnTip(),
        None,
        0,
        AcrQuic__CkTip(),
        0,
        "",
        tx,
        rx
    )

# Fresh stream with the given send and receive limits.
# local
def acr_quic__new_stream(sid: int, tx_max: int, rx_max: int) -> AcrQuic__QStream:
    return acr_quic__make_qstream(
        sid,
        "",
        0,
        None,
        None,
        tx_max,
        None,
        AcrQuic__CkTip(),
        0,
        None,
        0,
        -1,
        0,
        rx_max,
        0,
        -1,
        None
    )

# Derive 32 independent bytes for purpose label from a connection seed.
# local
def acr_quic__seed_bytes(seed: str, label: str) -> str:
    return hmac_sha256(seed, label)

# 32-byte seed from three kernel CSPRNG UUIDs.
# local
# !caps: !fs-ro
def acr_quic__random_seed() -> str:
    return sha256((read_file("/proc/sys/kernel/random/uuid") + read_file("/proc/sys/kernel/random/uuid") + read_file("/proc/sys/kernel/random/uuid")))

# Build connection state; Initial keys come from the client's original DCID.
# local
def acr_quic__new_conn(client: bool, fd: int, ip: str, port: int, dcid: str, scid: str, odcid: str, cfg: AcrQuic__QuicConfig, seed: str, now: int, endpoint: Pid[AcrQuic__QMsg] | None) -> AcrQuic__QConn:
    secs = acr_quic__quic_initial_secrets(odcid)
    ck = acr_quic__quic_derive_keys(head(secs))
    sk = acr_quic__quic_derive_keys(tail(secs))
    priv = acr_quic__seed_bytes(seed, "x25519")
    ms = acr_quic__quicconfig_max_streams(cfg)
    flow = acr_quic__make_qflow(
        0,
        0,
        acr_quic__quicconfig_max_data(cfg),
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        ms,
        ms,
        0,
        0
    )
    hs = acr_quic__make_qhs(
        priv,
        tls.x25519_base(priv),
        acr_quic__seed_bytes(seed, "random"),
        "",
        "",
        "",
        "",
        "",
        (0 if al_truthy(client) else 10)
    )
    return acr_quic__make_qconn(
        client,
        fd,
        ip,
        port,
        dcid,
        scid,
        odcid,
        cfg,
        0,
        (acr_quic__new_space(ck, sk) if al_truthy(client) else acr_quic__new_space(sk, ck)),
        acr_quic__new_space(acr_quic__no_keys(), acr_quic__no_keys()),
        acr_quic__new_space(acr_quic__no_keys(), acr_quic__no_keys()),
        {},
        None,
        None,
        flow,
        acr_quic__make_qcong(12000, 1000000000000, 0, 0, 333000000, 166000000, 0, 0, 0),
        acr_quic__make_qcnt(0, 0, 0, 0, 0, 0),
        hs,
        None,
        None,
        None,
        endpoint,
        None,
        now,
        -1,
        "",
        -1,
        -1,
        None,
        0,
        "",
        "",
        0,
        None,
        0,
        0,
        None,
        now,
        0,
        0,
        client,
        0
    )

# Space i of the connection (0 Initial, 1 Handshake, 2 application).
# local
def acr_quic__cspace(c: AcrQuic__QConn, i: int) -> AcrQuic__QSpace:
    if al_num_eq(i, 0):
        return acr_quic__qconn_sp0(c)
    elif al_num_eq(i, 1):
        return acr_quic__qconn_sp1(c)
    else:
        return acr_quic__qconn_sp2(c)

# Replace space i.
# local
def acr_quic__cset(c: AcrQuic__QConn, i: int, sp: AcrQuic__QSpace) -> AcrQuic__QConn:
    if al_num_eq(i, 0):
        return acr_quic__qconn_with_sp0(c, sp)
    elif al_num_eq(i, 1):
        return acr_quic__qconn_with_sp1(c, sp)
    else:
        return acr_quic__qconn_with_sp2(c, sp)

# Record the first fatal error; the connection step closes with this transport error code.
# local
def acr_quic__fail(c: AcrQuic__QConn, code: int, reason: str) -> AcrQuic__QConn:
    if (acr_quic__qconn_err_code(c) >= 0):
        return c
    else:
        return acr_quic__qconn_with_err_reason(acr_quic__qconn_with_err_code(c, code), reason)

# True once the connection stopped processing packets.
# local
def acr_quic__conn_done(c: AcrQuic__QConn) -> bool:
    return (al_bool((acr_quic__qconn_err_code(c) >= 0)) or al_bool((acr_quic__qconn_state(c) >= 2)))

# True when n more bytes may be sent: a server whose client address is not yet validated may send
# at most three times the bytes it received (RFC 9000 Section 8.1).
# local
def acr_quic__amp_ok(c: AcrQuic__QConn, n: int) -> bool:
    return al_or(
        acr_quic__qconn_validated(c),
        lambda: al_bool((al_wrap((acr_quic__qconn_tx_bytes(c) + n)) <= al_wrap((3 * acr_quic__qconn_rx_bytes(c)))))
    )

# Account n transmitted bytes against the anti-amplification budget.
# local
def acr_quic__add_tx(c: AcrQuic__QConn, n: int) -> AcrQuic__QConn:
    return acr_quic__qconn_with_tx_bytes(c, al_wrap((acr_quic__qconn_tx_bytes(c) + n)))

# Server handshake deadline: an unestablished server connection is dropped after 5 s (or the idle
# timeout when shorter) so unauthenticated Initials cannot pin connection slots.
# local
def acr_quic__hs_timeout_ns(c: AcrQuic__QConn) -> int:
    return al_wrap((acr_quic__imin(5000, acr_quic__quicconfig_idle_ms(acr_quic__qconn_cfg(c))) * 1000000))

# Append a control frame to space i.
# local
def acr_quic__queue_frame(c: AcrQuic__QConn, i: int, f: AcrQuic__QFrame) -> AcrQuic__QConn:
    sp = acr_quic__cspace(c, i)
    return acr_quic__cset(c, i, acr_quic__qspace_with_pending(sp, append(acr_quic__qspace_pending(sp), [f])))

# Split handshake bytes into CRYPTO frames of at most 900 bytes.
# local
def acr_quic__crypto_frames(data: str, off: int, pos: int, acc: list[AcrQuic__QFrame]) -> list[AcrQuic__QFrame]:
    if (pos >= al_len(data)):
        return reverse(acc)
    else:
        n = acr_quic__imin(900, al_wrap((al_len(data) - pos)))
        return acr_quic__crypto_frames(data, off, al_wrap((pos + n)), cons(AcrQuic__FCrypto(al_wrap((off + pos)), al_sub(data, pos, al_wrap((pos + n)))), acc))

# Queue handshake bytes on the CRYPTO stream of space i.
# local
def acr_quic__queue_crypto(c: AcrQuic__QConn, i: int, data: str) -> AcrQuic__QConn:
    sp = acr_quic__cspace(c, i)
    fs = acr_quic__crypto_frames(data, acr_quic__qspace_crypto_tx(sp), 0, None)
    return acr_quic__cset(c, i, acr_quic__qspace_with_crypto_tx(
        acr_quic__qspace_with_pending(sp, append(acr_quic__qspace_pending(sp), fs)),
        al_wrap((acr_quic__qspace_crypto_tx(sp) + al_len(data)))
    ))

# Install traffic keys for space i.
# local
def acr_quic__install_keys(c: AcrQuic__QConn, i: int, tx: AcrQuic__QKeys, rx: AcrQuic__QKeys) -> AcrQuic__QConn:
    return acr_quic__cset(c, i, acr_quic__qspace_with_rx(acr_quic__qspace_with_tx(acr_quic__cspace(c, i), tx), rx))

# Sum the in-flight bytes of sent packets.
# local
def acr_quic__sent_bytes(ps: list[AcrQuic__QSent], acc: int) -> int:
    if (ps is None):
        return acc
    else:
        return acr_quic__sent_bytes(tail(ps), al_wrap((acc + acr_quic__qsent_size(head(ps)))))

# Discard space i (RFC 9001 Section 4.9): drop keys, queued frames and in-flight accounting.
# local
def acr_quic__discard_space(c: AcrQuic__QConn, i: int) -> AcrQuic__QConn:
    sp = acr_quic__cspace(c, i)
    sent = acr_quic__qspace_sent(sp)
    cc = acr_quic__qconn_cc(c)
    freed = acr_quic__sent_bytes(acr_quic__sn_all(sent, None), 0)
    return acr_quic__qconn_with_cc(
        acr_quic__cset(c, i, acr_quic__qspace_with_ack_pending(
            acr_quic__qspace_with_pending(
                acr_quic__qspace_with_sent(
                    acr_quic__qspace_with_rx(acr_quic__qspace_with_tx(sp, acr_quic__no_keys()), acr_quic__no_keys()),
                    AcrQuic__SnTip()
                ),
                None
            ),
            None
        )),
        acr_quic__qcong_with_bif(cc, acr_quic__imax(0, al_wrap((acr_quic__qcong_bif(cc) - freed))))
    )

# Keep at most n leading ranges.
# local
def acr_quic__take_ranges(rs: list[tuple[int, int]], n: int, acc: list[tuple[int, int]]) -> list[tuple[int, int]]:
    if ((rs is None) or (n <= 0)):
        return reverse(acc)
    else:
        return acr_quic__take_ranges(tail(rs), al_wrap((n - 1)), cons(head(rs), acc))

# Insert pn into descending disjoint ranges, merging neighbours; prefix holds ranges already passed.
# local
def acr_quic__ranges_add_loop(rs: list[tuple[int, int]], pn: int, prefix: list[tuple[int, int]]) -> list[tuple[int, int]]:
    if (rs is None):
        return append(reverse(prefix), [cons(pn, pn)])
    else:
        hi = head(head(rs))
        lo = tail(head(rs))
        if (pn > al_wrap((hi + 1))):
            return append(reverse(prefix), cons(cons(pn, pn), rs))
        elif al_num_eq(pn, al_wrap((hi + 1))):
            return append(reverse(prefix), cons(cons(pn, lo), tail(rs)))
        elif (pn >= lo):
            return append(reverse(prefix), rs)
        elif al_num_eq(pn, al_wrap((lo - 1))):
            rest = tail(rs)
            if ((not (rest is None)) and al_num_eq(head(head(rest)), al_wrap((pn - 1)))):
                return append(reverse(prefix), cons(cons(hi, tail(head(rest))), tail(rest)))
            else:
                return append(reverse(prefix), cons(cons(hi, pn), rest))
        else:
            return acr_quic__ranges_add_loop(tail(rs), pn, cons(head(rs), prefix))

# Ranges after the first n (the ones take-ranges drops).
# local
def acr_quic__drop_ranges(rs: list[tuple[int, int]], n: int) -> list[tuple[int, int]]:
    if ((rs is None) or (n <= 0)):
        return rs
    else:
        return acr_quic__drop_ranges(tail(rs), al_wrap((n - 1)))

# Record pn in the received ranges (keeping the 32 most recent) and raise the replay floor past every
# evicted range so an evicted packet can never be processed again; returns (ranges . floor).
def acr_quic__quic_pn_window_add(rs: list[tuple[int, int]], floor: int, pn: int) -> tuple[list[tuple[int, int]], int]:
    all = acr_quic__ranges_add_loop(rs, pn, None)
    gone = acr_quic__drop_ranges(all, 32)
    return cons(
        acr_quic__take_ranges(all, 32, None),
        (floor if (gone is None) else acr_quic__imax(floor, al_wrap((head(head(gone)) + 1))))
    )

# True when pn must be ignored: already received or below the replay floor (RFC 9000 Section 12.3).
def acr_quic__quic_pn_window_dup(rs: list[tuple[int, int]], floor: int, pn: int) -> bool:
    return (True if (pn < floor) else acr_quic__ranges_has(rs, pn))

# True when pn was already received (duplicate suppression).
# local
def acr_quic__ranges_has(rs: list[tuple[int, int]], pn: int) -> bool:
    if (rs is None):
        return None
    elif ((pn <= head(head(rs))) and (pn >= tail(head(rs)))):
        return True
    else:
        return acr_quic__ranges_has(tail(rs), pn)

# True when pn lies in one of the acknowledged ranges.
# local
def acr_quic__in_ranges(rs: list[tuple[int, int]], pn: int) -> bool:
    return acr_quic__ranges_has(rs, pn)

# Reassembly outcome: remaining out-of-order chunks (disjoint, all above off), new contiguous offset,
# newly contiguous data, and ok nil when the insert would exceed the chunk-count cap.
@dataclass(frozen=True)
class AcrQuic__RxIns:
    chunks: AcrQuic__ChunkTree
    off: int
    data: list[str]
    ok: bool

# Most out-of-order chunks buffered per stream (legitimate 1000-byte framing of a 256 KiB window
# needs about 262).
# local
def acr_quic__stream_chunk_cap() -> int:
    return 1024

# Most out-of-order CRYPTO chunks buffered per packet number space (a 64 KiB window of 900-byte
# frames needs about 73).
# local
def acr_quic__crypto_chunk_cap() -> int:
    return 256

# Height of a chunk tree (0 when empty).
# local
def acr_quic__ck_height(ck: AcrQuic__ChunkTree) -> int:
    match ck:
        case AcrQuic__CkNode(_, _, _, _, h, _):
            return h
        case _:
            return 0

# Number of chunks in a chunk tree, cached in every node so the chunk-cap check is O(1).
# local
def acr_quic__ck_count(ck: AcrQuic__ChunkTree) -> int:
    match ck:
        case AcrQuic__CkNode(_, _, _, _, _, n):
            return n
        case _:
            return 0

# Node over two subtrees with its cached height and chunk count.
# local
def acr_quic__ck_node(l: AcrQuic__ChunkTree, k: int, v: str, r: AcrQuic__ChunkTree) -> AcrQuic__ChunkTree:
    return AcrQuic__CkNode(
        l,
        k,
        v,
        r,
        al_wrap((1 + acr_quic__imax(acr_quic__ck_height(l), acr_quic__ck_height(r)))),
        al_wrap((1 + al_wrap((acr_quic__ck_count(l) + acr_quic__ck_count(r)))))
    )

# Node over subtrees whose heights differ by at most 2, rotated back into AVL balance.
# local
def acr_quic__ck_balance(l: AcrQuic__ChunkTree, k: int, v: str, r: AcrQuic__ChunkTree) -> AcrQuic__ChunkTree:
    hl = acr_quic__ck_height(l)
    hr = acr_quic__ck_height(r)
    if (hl > al_wrap((hr + 1))):
        match l:
            case AcrQuic__CkNode(ll, lk, lv, lr, _, _):
                if (acr_quic__ck_height(ll) >= acr_quic__ck_height(lr)):
                    return acr_quic__ck_node(ll, lk, lv, acr_quic__ck_node(lr, k, v, r))
                else:
                    match lr:
                        case AcrQuic__CkNode(ml, mk, mv, mr, _, _):
                            return acr_quic__ck_node(acr_quic__ck_node(ll, lk, lv, ml), mk, mv, acr_quic__ck_node(mr, k, v, r))
                        case _:
                            return acr_quic__ck_node(l, k, v, r)
            case _:
                return acr_quic__ck_node(l, k, v, r)
    elif (hr > al_wrap((hl + 1))):
        match r:
            case AcrQuic__CkNode(rl, rk, rv, rr, _, _):
                if (acr_quic__ck_height(rr) >= acr_quic__ck_height(rl)):
                    return acr_quic__ck_node(acr_quic__ck_node(l, k, v, rl), rk, rv, rr)
                else:
                    match rl:
                        case AcrQuic__CkNode(ml, mk, mv, mr, _, _):
                            return acr_quic__ck_node(acr_quic__ck_node(l, k, v, ml), mk, mv, acr_quic__ck_node(mr, rk, rv, rr))
                        case _:
                            return acr_quic__ck_node(l, k, v, r)
            case _:
                return acr_quic__ck_node(l, k, v, r)
    else:
        return acr_quic__ck_node(l, k, v, r)

# Insert the chunk v starting at k (replacing a chunk with an equal start).
# local
def acr_quic__ck_put(ck: AcrQuic__ChunkTree, k: int, v: str) -> AcrQuic__ChunkTree:
    match ck:
        case AcrQuic__CkNode(l, k0, v0, r, _, _):
            if (k < k0):
                return acr_quic__ck_balance(acr_quic__ck_put(l, k, v), k0, v0, r)
            elif (k > k0):
                return acr_quic__ck_balance(l, k0, v0, acr_quic__ck_put(r, k, v))
            else:
                return acr_quic__ck_node(l, k, v, r)
        case _:
            return acr_quic__ck_node(AcrQuic__CkTip(), k, v, AcrQuic__CkTip())

# Lowest chunk as (start . data), or nil when the tree is empty.
# local
def acr_quic__ck_min(ck: AcrQuic__ChunkTree) -> tuple[int, str] | None:
    match ck:
        case AcrQuic__CkNode(l, k, v, _, _, _):
            if al_num_eq(acr_quic__ck_count(l), 0):
                return cons(k, v)
            else:
                return acr_quic__ck_min(l)
        case _:
            return None

# Tree without its lowest chunk.
# local
def acr_quic__ck_drop_min(ck: AcrQuic__ChunkTree) -> AcrQuic__ChunkTree:
    match ck:
        case AcrQuic__CkNode(l, k, v, r, _, _):
            if al_num_eq(acr_quic__ck_count(l), 0):
                return r
            else:
                return acr_quic__ck_balance(acr_quic__ck_drop_min(l), k, v, r)
        case _:
            return ck

# Chunk with the greatest start at or below x as (start . data), else best.
# local
def acr_quic__ck_floor(ck: AcrQuic__ChunkTree, x: int, best: tuple[int, str] | None) -> tuple[int, str] | None:
    match ck:
        case AcrQuic__CkNode(l, k, v, r, _, _):
            if al_num_eq(k, x):
                return cons(k, v)
            elif (k < x):
                return acr_quic__ck_floor(r, x, cons(k, v))
            else:
                return acr_quic__ck_floor(l, x, best)
        case _:
            return best

# Chunks starting in [lo, hi) as (start . data) in ascending start order, prepended to acc.
# local
def acr_quic__ck_range(ck: AcrQuic__ChunkTree, lo: int, hi: int, acc: list[tuple[int, str]]) -> list[tuple[int, str]]:
    match ck:
        case AcrQuic__CkNode(l, k, v, r, _, _):
            acc1 = (acr_quic__ck_range(r, lo, hi, acc) if (al_wrap((k + 1)) < hi) else acc)
            acc2 = (cons(cons(k, v), acc1) if ((k >= lo) and (k < hi)) else acc1)
            if (k > lo):
                return acr_quic__ck_range(l, lo, hi, acc2)
            else:
                return acc2
        case _:
            return acc

# Total bytes buffered in a chunk tree.
# local
def acr_quic__ck_bytes(ck: AcrQuic__ChunkTree) -> int:
    match ck:
        case AcrQuic__CkNode(l, _, v, r, _, _):
            return al_wrap((al_len(v) + al_wrap((acr_quic__ck_bytes(l) + acr_quic__ck_bytes(r)))))
        case _:
            return 0

# Maximal sub-ranges of d (placed at off, ending at end) that the ascending buffered chunks cs leave
# uncovered from a onward, prepended to acc.
# local
def acr_quic__gap_pieces(d: str, off: int, end: int, a: int, cs: list[tuple[int, str]], acc: list[tuple[int, str]]) -> list[tuple[int, str]]:
    if (cs is None):
        if (a < end):
            return cons(cons(a, al_sub(d, al_wrap((a - off)), al_wrap((end - off)))), acc)
        else:
            return acc
    else:
        k = head(head(cs))
        acc1 = (cons(cons(a, al_sub(d, al_wrap((a - off)), al_wrap((k - off)))), acc) if (a < k) else acc)
        return acr_quic__gap_pieces(d, off, end, acr_quic__imax(a, al_wrap((k + al_len(tail(head(cs)))))), tail(cs), acc1)

# Pieces of d at off that no buffered chunk covers yet. Only the chunk starting at or below off and the
# chunks starting inside the frame can overlap it, so this costs O(log n) plus the overlapped chunks.
# local
def acr_quic__uncovered_pieces(ck: AcrQuic__ChunkTree, off: int, d: str) -> list[tuple[int, str]]:
    end = al_wrap((off + al_len(d)))
    p = acr_quic__ck_floor(ck, off, None)
    a = (off if (p is None) else acr_quic__imax(off, al_wrap((head(p) + al_len(tail(p))))))
    return acr_quic__gap_pieces(d, off, end, a, acr_quic__ck_range(ck, al_wrap((off + 1)), end, None), None)

# Store disjoint pieces in the chunk tree.
# local
def acr_quic__put_pieces(ck: AcrQuic__ChunkTree, ps: list[tuple[int, str]]) -> AcrQuic__ChunkTree:
    if (ps is None):
        return ck
    else:
        return acr_quic__put_pieces(acr_quic__ck_put(ck, head(head(ps)), tail(head(ps))), tail(ps))

# Drop buffered chunks that start below end (newly covered by contiguous data), lowest first, returning
# (chunks . tail) where tail is the part of the one chunk that may straddle end.
# local
def acr_quic__absorb(ck: AcrQuic__ChunkTree, end: int, tail_2: str) -> tuple[AcrQuic__ChunkTree, str]:
    m = acr_quic__ck_min(ck)
    if (m is None):
        return cons(ck, tail_2)
    else:
        k = head(m)
        x = tail(m)
        if (k >= end):
            return cons(ck, tail_2)
        else:
            return acr_quic__absorb(acr_quic__ck_drop_min(ck), end, (al_sub(x, al_wrap((end - k)), al_len(x)) if (al_wrap((k + al_len(x))) > end) else tail_2))

# Pull buffered chunks that start exactly at the contiguous offset rxo (chunks are disjoint and above rxo).
# local
def acr_quic__reasm_drain(ck: AcrQuic__ChunkTree, rxo: int, acc: list[str]) -> AcrQuic__RxIns:
    m = acr_quic__ck_min(ck)
    if (m is None):
        return acr_quic__make_rxins(ck, rxo, reverse(acc), True)
    elif (not al_num_eq(head(m), rxo)):
        return acr_quic__make_rxins(ck, rxo, reverse(acc), True)
    else:
        return acr_quic__reasm_drain(acr_quic__ck_drop_min(ck), al_wrap((rxo + al_len(tail(m)))), cons(tail(m), acc))

# Insert data at off into a reassembly buffer whose contiguous prefix ends at rxo. Overlaps are
# trimmed on insert so buffered bytes never exceed the receive window, and at most cap chunks are
# held (ok nil when an insert would exceed it); empty data is a no-op so it never replaces a
# buffered chunk or spends the chunk cap. The ordered chunk tree keeps every frame, duplicates
# included, at O(log n) plus the chunks it overlaps, never a pass over every buffered chunk.
# local
def acr_quic__reasm_insert(chunks: AcrQuic__ChunkTree, rxo: int, off: int, d: str, cap: int) -> AcrQuic__RxIns:
    end = al_wrap((off + al_len(d)))
    if (al_num_eq(al_len(d), 0) or (end <= rxo)):
        return acr_quic__make_rxins(chunks, rxo, None, True)
    elif (off <= rxo):
        head_2 = al_sub(d, al_wrap((rxo - off)), al_len(d))
        ab = acr_quic__absorb(chunks, end, "")
        first = ([head_2] if al_num_eq(al_len(tail(ab)), 0) else [tail(ab), head_2])
        return acr_quic__reasm_drain(head(ab), al_wrap((end + al_len(tail(ab)))), first)
    else:
        ps = acr_quic__uncovered_pieces(chunks, off, d)
        if (ps is None):
            return acr_quic__make_rxins(chunks, rxo, None, True)
        elif (al_wrap((acr_quic__ck_count(chunks) + al_len(ps))) > cap):
            return acr_quic__make_rxins(chunks, rxo, None, None)
        else:
            return acr_quic__make_rxins(acr_quic__put_pieces(chunks, ps), rxo, None, True)

# Total length of byte chunks.
# local
def acr_quic__chunks_len(xs: list[str], acc: int) -> int:
    if (xs is None):
        return acc
    else:
        return acr_quic__chunks_len(tail(xs), al_wrap((acc + al_len(head(xs)))))

# Prepend xs onto acc in reverse (pushes in-order chunks onto a reversed queue).
# local
def acr_quic__rev_onto(xs: list[str], acc: list[str]) -> list[str]:
    if (xs is None):
        return acc
    else:
        return acr_quic__rev_onto(tail(xs), cons(head(xs), acc))

# Encode one integer transport parameter.
# local
def acr_quic__tp_int(id: int, v: int) -> str:
    e = acr_quic__vlq(v)
    return (acr_quic__vlq(id) + acr_quic__vlq(al_len(e)) + e)

# Encode one byte-string transport parameter.
# local
def acr_quic__tp_bytes(id: int, b: str) -> str:
    return (acr_quic__vlq(id) + acr_quic__vlq(al_len(b)) + b)

# Our transport parameters (the server also echoes original_destination_connection_id).
# local
def acr_quic__encode_tp(c: AcrQuic__QConn) -> str:
    cfg = acr_quic__qconn_cfg(c)
    msd = acr_quic__quicconfig_max_stream_data(cfg)
    ms = acr_quic__quicconfig_max_streams(cfg)
    return ((
        ""
        if al_truthy(acr_quic__qconn_client(c))
        else acr_quic__tp_bytes(0, acr_quic__qconn_odcid(c))
    ) + acr_quic__tp_int(1, acr_quic__quicconfig_idle_ms(cfg)) + acr_quic__tp_int(3, 1452) + acr_quic__tp_int(4, acr_quic__quicconfig_max_data(cfg)) + acr_quic__tp_int(5, msd) + acr_quic__tp_int(6, msd) + acr_quic__tp_int(7, msd) + acr_quic__tp_int(8, ms) + acr_quic__tp_int(9, ms) + acr_quic__tp_int(11, 5) + acr_quic__tp_bytes(15, acr_quic__qconn_scid(c)))

# Decode transport parameters into id -> raw value, rejecting duplicates and truncation.
# local
def acr_quic__decode_tp(s: str, off: int, acc: dict[int, str]) -> dict[int, str] | None:
    if (off >= al_len(s)):
        return acc
    elif (not al_truthy(acr_quic__vlq_ok(s, off, al_len(s)))):
        return None
    else:
        id = acr_quic__vlq_at(s, off)
        rs = acr_quic__dec_lenbytes(s, al_wrap((off + acr_quic__vlq_size_at(s, off))), al_len(s))
        if ((rs is None) or (id in acc)):
            return None
        else:
            return acr_quic__decode_tp(s, tail(rs), map_put(acc, id, head(rs)))

# Integer transport parameter id, dflt when absent, or -1 when malformed.
# local
def acr_quic__tp_get(m: dict[int, str], id: int, dflt: int) -> int:
    if (not (id in m)):
        return dflt
    else:
        raw = m.get(id)
        r = acr_quic__quic_vlq_decode(raw, 0)
        if ((not (r is None)) and al_num_eq(tail(r), al_len(raw))):
            return head(r)
        else:
            return -1

# Stream-count transport parameter (initial_max_streams_bidi/uni) clamped to max-stream-count, dflt when
# absent, or -1 when malformed or above the RFC 9000 Section 18.2 maximum 2^60.
# local
def acr_quic__tp_stream_count(m: dict[int, str], id: int, dflt: int) -> int:
    if (not (id in m)):
        return dflt
    else:
        raw = m.get(id)
        r = acr_quic__stream_count_at(raw, 0, al_len(raw))
        if ((not (r is None)) and al_num_eq(tail(r), al_len(raw))):
            return acr_quic__imin(head(r), acr_quic__max_stream_count())
        else:
            return -1

# Apply and authenticate the peer's transport parameters (RFC 9000 Sections 7.3, 18.2): a client must
# not send server-only parameters (0x00, 0x02, 0x0d, 0x10) and, without Retry, neither side sends 0x10.
# local
def acr_quic__apply_peer_tp(c: AcrQuic__QConn, m: dict[int, str]) -> AcrQuic__QConn:
    fl = acr_quic__qconn_flow(c)
    idle = acr_quic__tp_get(m, 1, 0)
    udp = acr_quic__tp_get(m, 3, 65527)
    md = acr_quic__tp_get(m, 4, 0)
    bl = acr_quic__tp_get(m, 5, 0)
    br = acr_quic__tp_get(m, 6, 0)
    uni = acr_quic__tp_get(m, 7, 0)
    mb = acr_quic__tp_stream_count(m, 8, 0)
    mu = acr_quic__tp_stream_count(m, 9, 0)
    ade = acr_quic__tp_get(m, 10, 3)
    mad = acr_quic__tp_get(m, 11, 25)
    acl = acr_quic__tp_get(m, 14, 2)
    mig_bad = (al_bool((12 in m)) and al_bool((not al_num_eq(al_len(m.get(12)), 0))))
    cid_ok = (al_bool((15 in m)) and al_equal(m.get(15), acr_quic__qconn_dcid(c)))
    odcid_ok = (
        al_bool((not al_truthy(acr_quic__qconn_client(c)))) or
        (al_bool((0 in m)) and al_equal(m.get(0), acr_quic__qconn_odcid(c)))
    )
    role_ok = (
        al_bool((not (16 in m)))
        if al_truthy(acr_quic__qconn_client(c))
        else al_bool((not ((0 in m) or (2 in m) or (13 in m) or (16 in m))))
    )
    bad = (
        mig_bad
        if al_truthy(mig_bad)
        else (
            al_bool((idle < 0)) or
            (
                al_bool((udp < 1200)) or
                (
                    al_bool((md < 0)) or
                    (
                        al_bool((bl < 0)) or
                        (
                            al_bool((br < 0)) or
                            (
                                al_bool((uni < 0)) or
                                (
                                    al_bool((mb < 0)) or
                                    (
                                        al_bool((mu < 0)) or
                                        (
                                            al_bool((ade < 0)) or
                                            (al_bool((ade > 20)) or (al_bool((mad < 0)) or (al_bool((mad >= 16384)) or al_bool((acl < 2)))))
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
    if (al_truthy(bad) or
        (not al_truthy(cid_ok)) or
        (not al_truthy(odcid_ok)) or
        (not al_truthy(role_ok))):
        return acr_quic__fail(c, 8, "transport parameter error")
    else:
        return acr_quic__qconn_with_flow(
            c,
            acr_quic__qflow_with_peer_max_uni(
                acr_quic__qflow_with_peer_max_bidi(
                    acr_quic__qflow_with_peer_sd_uni(
                        acr_quic__qflow_with_peer_sd_br(
                            acr_quic__qflow_with_peer_sd_bl(acr_quic__qflow_with_peer_max_data(fl, md), bl),
                            br
                        ),
                        uni
                    ),
                    mb
                ),
                mu
            )
        )

# Frame one handshake message as type, 24-bit length and body.
# local
def acr_quic__hs_wrap(mt: int, body: str) -> str:
    return (acr_quic__b1(mt) + acr_quic__be24(al_len(body)) + body)

# TLS 1.3 handshake secrets (hs-secret c-hs s-hs) from the X25519 secret and hello transcript hash.
# local
def acr_quic__hs_secrets(shared: str, th: str) -> list[str]:
    z = acr_quic__zeros(32)
    early = tls.hkdf_extract(z, z)
    hs = tls.hkdf_extract(tls.derive_secret(early, "derived", ""), shared)
    return [
        hs,
        tls.hkdf_expand_label(hs, "c hs traffic", th, 32),
        tls.hkdf_expand_label(hs, "s hs traffic", th, 32)
    ]

# TLS 1.3 application secrets (c-ap . s-ap) from the handshake secret and full transcript hash.
# local
def acr_quic__ap_secrets(hs: str, th: str) -> tuple[str, str]:
    master = tls.hkdf_extract(tls.derive_secret(hs, "derived", ""), acr_quic__zeros(32))
    return cons(
        tls.hkdf_expand_label(master, "c ap traffic", th, 32),
        tls.hkdf_expand_label(master, "s ap traffic", th, 32)
    )

# Finished verify_data: HMAC of the transcript hash under the finished key of base.
# local
def acr_quic__finished_mac(base: str, th: str) -> str:
    return hmac_sha256(tls.hkdf_expand_label(base, "finished", "", 32), th)

# TLS 1.3 CertificateVerify signed content for the server.
# local
def acr_quic__cv_content(th: str) -> str:
    return (acr_quic__rep_loop(64, " ", None) + "TLS 1.3, server CertificateVerify" + acr_quic__b1(0) + th)

# Encode ALPN as a one-byte length prefix and the protocol name.
# local
def acr_quic__alpn_bytes(alpn: str) -> str:
    return (acr_quic__b1(al_len(alpn)) + alpn)

# Start the client handshake by queueing the ClientHello in the Initial space.
# local
def acr_quic__client_start(c: AcrQuic__QConn) -> AcrQuic__QConn:
    hs = acr_quic__qconn_hs(c)
    ch = acr_quic__hs_wrap(1, (acr_quic__qhs_random(hs) + acr_quic__qhs_pub(hs) + acr_quic__alpn_bytes(acr_quic__quicconfig_alpn(acr_quic__qconn_cfg(c))) + acr_quic__encode_tp(c)))
    return acr_quic__queue_crypto(acr_quic__qconn_with_hs(c, acr_quic__qhs_with_transcript(hs, ch)), 0, ch)

# Client: ServerHello -> X25519 secret, handshake keys.
# local
def acr_quic__cli_on_sh(c: AcrQuic__QConn, body: str, raw: str) -> AcrQuic__QConn:
    if (not al_num_eq(al_len(body), 64)):
        return acr_quic__fail(c, 306, "bad ServerHello")
    else:
        hs = acr_quic__qconn_hs(c)
        shared = tls.x25519_scalarmult(acr_quic__qhs_priv(hs), al_sub(body, 32, 64))
        if al_equal(shared, acr_quic__zeros(32)):
            return acr_quic__fail(c, 303, "degenerate X25519 share")
        else:
            tr = (acr_quic__qhs_transcript(hs) + raw)
            sec = acr_quic__hs_secrets(shared, sha256(tr))
            hs2 = acr_quic__qhs_with_step(
                acr_quic__qhs_with_s_hs(
                    acr_quic__qhs_with_c_hs(
                        acr_quic__qhs_with_hs_secret(acr_quic__qhs_with_transcript(hs, tr), nth(0, sec)),
                        nth(1, sec)
                    ),
                    nth(2, sec)
                ),
                1
            )
            return acr_quic__install_keys(acr_quic__qconn_with_hs(c, hs2), 1, acr_quic__quic_derive_keys(nth(1, sec)), acr_quic__quic_derive_keys(nth(2, sec)))

# Client: EncryptedExtensions -> ALPN check and peer transport parameters.
# local
def acr_quic__cli_on_ee(c: AcrQuic__QConn, body: str, raw: str) -> AcrQuic__QConn:
    if ((al_len(body) < 1) or (al_wrap((1 + al_at(body, 0))) > al_len(body))):
        return acr_quic__fail(c, 306, "bad EncryptedExtensions")
    else:
        al = al_at(body, 0)
        alpn = al_sub(body, 1, al_wrap((1 + al)))
        tpm = acr_quic__decode_tp(body, al_wrap((1 + al)), {})
        hs = acr_quic__qconn_hs(c)
        if (not al_equal(alpn, acr_quic__quicconfig_alpn(acr_quic__qconn_cfg(c)))):
            return acr_quic__fail(c, 376, "ALPN mismatch")
        elif (tpm is None):
            return acr_quic__fail(c, 8, "malformed transport parameters")
        else:
            return acr_quic__qconn_with_hs(
                acr_quic__apply_peer_tp(c, tpm),
                acr_quic__qhs_with_step(acr_quic__qhs_with_transcript(hs, (acr_quic__qhs_transcript(hs) + raw)), 2)
            )

# Client: Certificate (raw Ed25519 key) -> pin check.
# local
def acr_quic__cli_on_cert(c: AcrQuic__QConn, body: str, raw: str) -> AcrQuic__QConn:
    pin = acr_quic__quicconfig_pub(acr_quic__qconn_cfg(c))
    hs = acr_quic__qconn_hs(c)
    if (not al_num_eq(al_len(body), 32)):
        return acr_quic__fail(c, 298, "bad certificate")
    elif ((al_len(pin) > 0) and (not al_equal(pin, body))):
        return acr_quic__fail(c, 298, "server key does not match pin")
    else:
        return acr_quic__qconn_with_hs(
            c,
            acr_quic__qhs_with_step(
                acr_quic__qhs_with_peer_key(
                    acr_quic__qhs_with_transcript(hs, (acr_quic__qhs_transcript(hs) + raw)),
                    body
                ),
                3
            )
        )

# Client: CertificateVerify -> Ed25519 proof of possession over the transcript.
# local
def acr_quic__cli_on_cv(c: AcrQuic__QConn, body: str, raw: str) -> AcrQuic__QConn:
    hs = acr_quic__qconn_hs(c)
    th = sha256(acr_quic__qhs_transcript(hs))
    if ((not al_num_eq(al_len(body), 64)) or
        (not al_truthy(tls.ed25519_verify(acr_quic__qhs_peer_key(hs), acr_quic__cv_content(th), body)))):
        return acr_quic__fail(c, 307, "CertificateVerify failed")
    else:
        return acr_quic__qconn_with_hs(
            c,
            acr_quic__qhs_with_step(acr_quic__qhs_with_transcript(hs, (acr_quic__qhs_transcript(hs) + raw)), 4)
        )

# Client: server Finished -> 1-RTT keys, client Finished, Initial keys discarded after the flush.
# local
def acr_quic__cli_on_fin(c: AcrQuic__QConn, body: str, raw: str) -> AcrQuic__QConn:
    hs = acr_quic__qconn_hs(c)
    expect = acr_quic__finished_mac(acr_quic__qhs_s_hs(hs), sha256(acr_quic__qhs_transcript(hs)))
    if (not al_truthy(acr_quic__ct_eq(body, expect))):
        return acr_quic__fail(c, 307, "server Finished mismatch")
    else:
        tr = (acr_quic__qhs_transcript(hs) + raw)
        th = sha256(tr)
        aps = acr_quic__ap_secrets(acr_quic__qhs_hs_secret(hs), th)
        cfin = acr_quic__hs_wrap(20, acr_quic__finished_mac(acr_quic__qhs_c_hs(hs), th))
        c1 = acr_quic__queue_crypto(acr_quic__qconn_with_hs(c, acr_quic__qhs_with_step(acr_quic__qhs_with_transcript(hs, tr), 5)), 1, cfin)
        c2 = acr_quic__install_keys(c1, 2, acr_quic__quic_derive_keys(head(aps)), acr_quic__quic_derive_keys(tail(aps)))
        return acr_quic__qconn_with_discard(acr_quic__qconn_with_state(c2, 1), (acr_quic__qconn_discard(c2) | 1))

# Server: ClientHello -> ServerHello, full server flight, handshake and 1-RTT keys.
# local
def acr_quic__srv_on_ch(c: AcrQuic__QConn, body: str, raw: str) -> AcrQuic__QConn:
    if ((al_len(body) < 65) or (al_wrap((65 + al_at(body, 64))) > al_len(body))):
        return acr_quic__fail(c, 306, "bad ClientHello")
    else:
        al = al_at(body, 64)
        alpn = al_sub(body, 65, al_wrap((65 + al)))
        tpm = acr_quic__decode_tp(body, al_wrap((65 + al)), {})
        cfg = acr_quic__qconn_cfg(c)
        hs = acr_quic__qconn_hs(c)
        shared = tls.x25519_scalarmult(acr_quic__qhs_priv(hs), al_sub(body, 32, 64))
        if (not al_equal(alpn, acr_quic__quicconfig_alpn(cfg))):
            return acr_quic__fail(c, 376, "ALPN mismatch")
        elif (tpm is None):
            return acr_quic__fail(c, 8, "malformed transport parameters")
        elif al_equal(shared, acr_quic__zeros(32)):
            return acr_quic__fail(c, 303, "degenerate X25519 share")
        else:
            return acr_quic__srv_flight(acr_quic__apply_peer_tp(c, tpm), hs, shared, alpn, raw)

# Server flight after a valid ClientHello: ServerHello, EncryptedExtensions, Certificate,
# CertificateVerify and Finished with handshake and 1-RTT keys. A connection that already failed
# (rejected transport parameters) is returned untouched so its close goes out in the Initial space.
# local
def acr_quic__srv_flight(c0: AcrQuic__QConn, hs: AcrQuic__QHs, shared: str, alpn: str, raw: str) -> AcrQuic__QConn:
    if al_truthy(acr_quic__conn_done(c0)):
        return c0
    else:
        cfg = acr_quic__qconn_cfg(c0)
        sh = acr_quic__hs_wrap(2, (acr_quic__qhs_random(hs) + acr_quic__qhs_pub(hs)))
        tr1 = (raw + sh)
        sec = acr_quic__hs_secrets(shared, sha256(tr1))
        ee = acr_quic__hs_wrap(8, (acr_quic__alpn_bytes(alpn) + acr_quic__encode_tp(c0)))
        cert = acr_quic__hs_wrap(11, acr_quic__quicconfig_pub(cfg))
        tr2 = (tr1 + ee + cert)
        cv = acr_quic__hs_wrap(15, tls.ed25519_sign(acr_quic__quicconfig_seed(cfg), acr_quic__cv_content(sha256(tr2))))
        tr3 = (tr2 + cv)
        sfin = acr_quic__hs_wrap(20, acr_quic__finished_mac(nth(2, sec), sha256(tr3)))
        tr4 = (tr3 + sfin)
        aps = acr_quic__ap_secrets(nth(0, sec), sha256(tr4))
        hs2 = acr_quic__qhs_with_step(
            acr_quic__qhs_with_s_hs(
                acr_quic__qhs_with_c_hs(
                    acr_quic__qhs_with_hs_secret(acr_quic__qhs_with_transcript(hs, tr4), nth(0, sec)),
                    nth(1, sec)
                ),
                nth(2, sec)
            ),
            11
        )
        c1 = acr_quic__queue_crypto(acr_quic__qconn_with_hs(c0, hs2), 0, sh)
        c2 = acr_quic__install_keys(c1, 1, acr_quic__quic_derive_keys(nth(2, sec)), acr_quic__quic_derive_keys(nth(1, sec)))
        c3 = acr_quic__queue_crypto(c2, 1, (ee + cert + cv + sfin))
        return acr_quic__install_keys(c3, 2, acr_quic__quic_derive_keys(tail(aps)), acr_quic__quic_derive_keys(head(aps)))

# Server: client Finished -> established; HANDSHAKE_DONE queued, Handshake keys discarded after the flush.
# local
def acr_quic__srv_on_fin(c: AcrQuic__QConn, body: str, raw: str) -> AcrQuic__QConn:
    hs = acr_quic__qconn_hs(c)
    expect = acr_quic__finished_mac(acr_quic__qhs_c_hs(hs), sha256(acr_quic__qhs_transcript(hs)))
    if (not al_truthy(acr_quic__ct_eq(body, expect))):
        return acr_quic__fail(c, 307, "client Finished mismatch")
    else:
        c1 = acr_quic__queue_frame(acr_quic__qconn_with_hs(c, acr_quic__qhs_with_step(hs, 12)), 2, AcrQuic__FHandshakeDone())
        return acr_quic__qconn_with_discard(acr_quic__qconn_with_state(c1, 1), (acr_quic__qconn_discard(c1) | 2))

# Dispatch one complete handshake message by role, space and expected step.
# local
def acr_quic__hs_msg(c: AcrQuic__QConn, i: int, mt: int, body: str, raw: str) -> AcrQuic__QConn:
    step = acr_quic__qhs_step(acr_quic__qconn_hs(c))
    cl = acr_quic__qconn_client(c)
    if (al_truthy(cl) and al_num_eq(i, 0) and al_num_eq(mt, 2) and al_num_eq(step, 0)):
        return acr_quic__cli_on_sh(c, body, raw)
    elif (al_truthy(cl) and al_num_eq(i, 1) and al_num_eq(mt, 8) and al_num_eq(step, 1)):
        return acr_quic__cli_on_ee(c, body, raw)
    elif (al_truthy(cl) and al_num_eq(i, 1) and al_num_eq(mt, 11) and al_num_eq(step, 2)):
        return acr_quic__cli_on_cert(c, body, raw)
    elif (al_truthy(cl) and al_num_eq(i, 1) and al_num_eq(mt, 15) and al_num_eq(step, 3)):
        return acr_quic__cli_on_cv(c, body, raw)
    elif (al_truthy(cl) and al_num_eq(i, 1) and al_num_eq(mt, 20) and al_num_eq(step, 4)):
        return acr_quic__cli_on_fin(c, body, raw)
    elif ((not al_truthy(cl)) and al_num_eq(i, 0) and al_num_eq(mt, 1) and al_num_eq(step, 10)):
        return acr_quic__srv_on_ch(c, body, raw)
    elif ((not al_truthy(cl)) and al_num_eq(i, 1) and al_num_eq(mt, 20) and al_num_eq(step, 11)):
        return acr_quic__srv_on_fin(c, body, raw)
    else:
        return acr_quic__fail(c, 266, "unexpected handshake message")

# Parse and dispatch every complete handshake message buffered in space i.
# local
def acr_quic__hs_drive(c: AcrQuic__QConn, i: int) -> AcrQuic__QConn:
    sp = acr_quic__cspace(c, i)
    buf = acr_quic__qspace_crypto_buf(sp)
    if ((al_len(buf) < 4) or al_truthy(acr_quic__conn_done(c))):
        return c
    else:
        mlen = acr_quic__rd24(buf, 1)
        if (mlen > 16384):
            return acr_quic__fail(c, 306, "handshake message too large")
        elif (al_wrap((4 + mlen)) > al_len(buf)):
            return c
        else:
            raw = al_sub(buf, 0, al_wrap((4 + mlen)))
            c1 = acr_quic__cset(c, i, acr_quic__qspace_with_crypto_buf(sp, al_sub(buf, al_wrap((4 + mlen)), al_len(buf))))
            return acr_quic__hs_drive(acr_quic__hs_msg(c1, i, al_at(raw, 0), al_sub(raw, 4, al_len(raw)), raw), i)

# Reassemble CRYPTO data in space i and run the handshake on any newly contiguous bytes.
# local
def acr_quic__on_crypto(c: AcrQuic__QConn, i: int, off: int, d: str) -> AcrQuic__QConn:
    sp = acr_quic__cspace(c, i)
    rxo = acr_quic__qspace_crypto_rx_off(sp)
    if (off < 0):
        return acr_quic__fail(c, 7, "negative CRYPTO offset")
    elif (off > al_wrap((al_wrap((rxo + 65536)) - al_len(d)))):
        return acr_quic__fail(c, 13, "CRYPTO buffer exceeded")
    elif (off <= al_wrap((rxo - al_len(d)))):
        return c
    else:
        ins = acr_quic__reasm_insert(acr_quic__qspace_crypto_rx(sp), rxo, off, d, acr_quic__crypto_chunk_cap())
        if (not al_truthy(acr_quic__rxins_ok(ins))):
            return acr_quic__fail(c, 13, "too many CRYPTO fragments")
        else:
            sp2 = acr_quic__qspace_with_crypto_buf(
                acr_quic__qspace_with_crypto_rx_off(
                    acr_quic__qspace_with_crypto_rx(sp, acr_quic__rxins_chunks(ins)),
                    acr_quic__rxins_off(ins)
                ),
                bytes_concat(cons(acr_quic__qspace_crypto_buf(sp), acr_quic__rxins_data(ins)))
            )
            return acr_quic__hs_drive(acr_quic__cset(c, i, sp2), i)

# Height of a sent-packet tree (0 when empty).
# local
def acr_quic__sn_height(st: AcrQuic__SentTree) -> int:
    match st:
        case AcrQuic__SnNode(_, _, _, h, _, _):
            return h
        case _:
            return 0

# Number of in-flight packets in a sent-packet tree, cached in every node.
# local
def acr_quic__sn_count(st: AcrQuic__SentTree) -> int:
    match st:
        case AcrQuic__SnNode(_, _, _, _, n, _):
            return n
        case _:
            return 0

# Latest send time in a sent-packet tree, cached in every node; never below -1, the empty tree's value.
# local
def acr_quic__sn_tmax(st: AcrQuic__SentTree) -> int:
    match st:
        case AcrQuic__SnNode(_, _, _, _, _, tm):
            return tm
        case _:
            return -1

# Node over two subtrees with its cached height, packet count and latest send time.
# local
def acr_quic__sn_node(l: AcrQuic__SentTree, p: AcrQuic__QSent, r: AcrQuic__SentTree) -> AcrQuic__SentTree:
    return AcrQuic__SnNode(
        l,
        p,
        r,
        al_wrap((1 + acr_quic__imax(acr_quic__sn_height(l), acr_quic__sn_height(r)))),
        al_wrap((1 + al_wrap((acr_quic__sn_count(l) + acr_quic__sn_count(r))))),
        acr_quic__imax(acr_quic__qsent_time(p), acr_quic__imax(acr_quic__sn_tmax(l), acr_quic__sn_tmax(r)))
    )

# Node over subtrees whose heights differ by at most 2, rotated back into AVL balance.
# local
def acr_quic__sn_balance(l: AcrQuic__SentTree, p: AcrQuic__QSent, r: AcrQuic__SentTree) -> AcrQuic__SentTree:
    hl = acr_quic__sn_height(l)
    hr = acr_quic__sn_height(r)
    if (hl > al_wrap((hr + 1))):
        match l:
            case AcrQuic__SnNode(ll, lp, lr, _, _, _):
                if (acr_quic__sn_height(ll) >= acr_quic__sn_height(lr)):
                    return acr_quic__sn_node(ll, lp, acr_quic__sn_node(lr, p, r))
                else:
                    match lr:
                        case AcrQuic__SnNode(ml, mp, mr, _, _, _):
                            return acr_quic__sn_node(acr_quic__sn_node(ll, lp, ml), mp, acr_quic__sn_node(mr, p, r))
                        case _:
                            return acr_quic__sn_node(l, p, r)
            case _:
                return acr_quic__sn_node(l, p, r)
    elif (hr > al_wrap((hl + 1))):
        match r:
            case AcrQuic__SnNode(rl, rp, rr, _, _, _):
                if (acr_quic__sn_height(rr) >= acr_quic__sn_height(rl)):
                    return acr_quic__sn_node(acr_quic__sn_node(l, p, rl), rp, rr)
                else:
                    match rl:
                        case AcrQuic__SnNode(ml, mp, mr, _, _, _):
                            return acr_quic__sn_node(acr_quic__sn_node(l, p, ml), mp, acr_quic__sn_node(mr, rp, rr))
                        case _:
                            return acr_quic__sn_node(l, p, r)
            case _:
                return acr_quic__sn_node(l, p, r)
    else:
        return acr_quic__sn_node(l, p, r)

# Insert packet p (replacing an entry with the same packet number).
# local
def acr_quic__sn_put(st: AcrQuic__SentTree, p: AcrQuic__QSent) -> AcrQuic__SentTree:
    match st:
        case AcrQuic__SnNode(l, q, r, _, _, _):
            if (acr_quic__qsent_pn(p) < acr_quic__qsent_pn(q)):
                return acr_quic__sn_balance(acr_quic__sn_put(l, p), q, r)
            elif (acr_quic__qsent_pn(p) > acr_quic__qsent_pn(q)):
                return acr_quic__sn_balance(l, q, acr_quic__sn_put(r, p))
            else:
                return acr_quic__sn_node(l, p, r)
        case _:
            return acr_quic__sn_node(AcrQuic__SnTip(), p, AcrQuic__SnTip())

# In-flight packet pn, or nil.
# local
def acr_quic__sn_get(st: AcrQuic__SentTree, pn: int) -> AcrQuic__QSent | None:
    match st:
        case AcrQuic__SnNode(l, q, r, _, _, _):
            if (pn < acr_quic__qsent_pn(q)):
                return acr_quic__sn_get(l, pn)
            elif (pn > acr_quic__qsent_pn(q)):
                return acr_quic__sn_get(r, pn)
            else:
                return q
        case _:
            return None

# Oldest (lowest numbered) in-flight packet, or nil when the tree is empty.
# local
def acr_quic__sn_min(st: AcrQuic__SentTree) -> AcrQuic__QSent | None:
    match st:
        case AcrQuic__SnNode(l, q, _, _, _, _):
            if al_num_eq(acr_quic__sn_count(l), 0):
                return q
            else:
                return acr_quic__sn_min(l)
        case _:
            return None

# Tree without its lowest numbered packet.
# local
def acr_quic__sn_drop_min(st: AcrQuic__SentTree) -> AcrQuic__SentTree:
    match st:
        case AcrQuic__SnNode(l, q, r, _, _, _):
            if al_num_eq(acr_quic__sn_count(l), 0):
                return r
            else:
                return acr_quic__sn_balance(acr_quic__sn_drop_min(l), q, r)
        case _:
            return st

# Tree without packet pn (unchanged when pn is not in flight).
# local
def acr_quic__sn_del(st: AcrQuic__SentTree, pn: int) -> AcrQuic__SentTree:
    match st:
        case AcrQuic__SnNode(l, q, r, _, _, _):
            if (pn < acr_quic__qsent_pn(q)):
                return acr_quic__sn_balance(acr_quic__sn_del(l, pn), q, r)
            elif (pn > acr_quic__qsent_pn(q)):
                return acr_quic__sn_balance(l, q, acr_quic__sn_del(r, pn))
            else:
                m = acr_quic__sn_min(r)
                if (m is None):
                    return l
                else:
                    return acr_quic__sn_balance(l, m, acr_quic__sn_drop_min(r))
        case _:
            return st

# Packets numbered in [lo, hi] in descending packet number order, prepended to acc: O(log n) plus the
# packets returned.
# local
def acr_quic__sn_range_desc(st: AcrQuic__SentTree, lo: int, hi: int, acc: list[AcrQuic__QSent]) -> list[AcrQuic__QSent]:
    match st:
        case AcrQuic__SnNode(l, q, r, _, _, _):
            k = acr_quic__qsent_pn(q)
            acc1 = (acr_quic__sn_range_desc(l, lo, hi, acc) if (k > lo) else acc)
            acc2 = (cons(q, acc1) if ((k >= lo) and (k <= hi)) else acc1)
            if (k < hi):
                return acr_quic__sn_range_desc(r, lo, hi, acc2)
            else:
                return acc2
        case _:
            return acc

# Every in-flight packet in descending packet number order, prepended to acc.
# local
def acr_quic__sn_all(st: AcrQuic__SentTree, acc: list[AcrQuic__QSent]) -> list[AcrQuic__QSent]:
    match st:
        case AcrQuic__SnNode(l, q, r, _, _, _):
            return acr_quic__sn_all(r, cons(q, acr_quic__sn_all(l, acc)))
        case _:
            return acc

# Time-threshold loss delay: 9/8 of the larger RTT estimate, at least 1 ms.
# local
def acr_quic__loss_delay(c: AcrQuic__QConn) -> int:
    cc = acr_quic__qconn_cc(c)
    return acr_quic__imax(1000000, al_wrap((al_wrap((9 * acr_quic__imax(acr_quic__qcong_srtt(cc), acr_quic__qcong_latest(cc)))) // 8)))

# Probe timeout period for space i, before exponential backoff.
# local
def acr_quic__pto_period(c: AcrQuic__QConn, i: int) -> int:
    cc = acr_quic__qconn_cc(c)
    return al_wrap((acr_quic__qcong_srtt(cc) + al_wrap((acr_quic__imax(al_wrap((4 * acr_quic__qcong_rttvar(cc))), 1000000) + (5000000 if al_num_eq(i, 2) else 0)))))

# Fold an RTT sample into the smoothed estimates (RFC 9002 Section 5.3).
# local
def acr_quic__rtt_update(c: AcrQuic__QConn, sample: int) -> AcrQuic__QConn:
    cc = acr_quic__qconn_cc(c)
    s = acr_quic__imax(sample, 1000)
    return acr_quic__qconn_with_cc(
        c,
        (
            acr_quic__qcong_with_latest(
                acr_quic__qcong_with_rttvar(acr_quic__qcong_with_srtt(cc, s), al_wrap((s // 2))),
                s
            )
            if al_num_eq(acr_quic__qcong_latest(cc), 0)
            else (
                lambda var:
                    acr_quic__qcong_with_latest(
                        acr_quic__qcong_with_rttvar(
                            acr_quic__qcong_with_srtt(
                                cc,
                                al_wrap((al_wrap((al_wrap((7 * acr_quic__qcong_srtt(cc))) // 8)) + al_wrap((s // 8))))
                            ),
                            var
                        ),
                        s
                    )
            )(al_wrap((al_wrap((al_wrap((3 * acr_quic__qcong_rttvar(cc))) // 4)) + al_wrap((acr_quic__imax(al_wrap((acr_quic__qcong_srtt(cc) - s)), al_wrap((s - acr_quic__qcong_srtt(cc)))) // 4)))))
        )
    )

# NewReno growth for one acknowledged packet: slow start below ssthresh, else congestion avoidance.
# local
def acr_quic__cc_on_ack(cc: AcrQuic__QCong, p: AcrQuic__QSent) -> AcrQuic__QCong:
    bif = acr_quic__qcong_with_bif(
        cc,
        acr_quic__imax(0, al_wrap((acr_quic__qcong_bif(cc) - acr_quic__qsent_size(p))))
    )
    if (acr_quic__qsent_time(p) <= acr_quic__qcong_recovery(cc)):
        return bif
    elif (acr_quic__qcong_cwnd(cc) < acr_quic__qcong_ssthresh(cc)):
        return acr_quic__qcong_with_cwnd(bif, al_wrap((acr_quic__qcong_cwnd(cc) + acr_quic__qsent_size(p))))
    else:
        return acr_quic__qcong_with_cwnd(
            bif,
            al_wrap((acr_quic__qcong_cwnd(cc) + acr_quic__imax(1, al_wrap((al_wrap((1200 * acr_quic__qsent_size(p))) // acr_quic__qcong_cwnd(cc))))))
        )

# NewReno congestion event: halve the window once per recovery period.
# local
def acr_quic__cc_on_loss(cc: AcrQuic__QCong, sent_time: int, now: int) -> AcrQuic__QCong:
    if (sent_time <= acr_quic__qcong_recovery(cc)):
        return cc
    else:
        half = acr_quic__imax(2400, al_wrap((acr_quic__qcong_cwnd(cc) // 2)))
        return acr_quic__qcong_with_cwnd(
            acr_quic__qcong_with_ssthresh(acr_quic__qcong_with_recovery(cc, now), half),
            half
        )

# Keep only frames worth retransmitting (ACK, PADDING, CLOSE and PATH_RESPONSE are regenerated).
# local
def acr_quic__retx_frames(fs: list[AcrQuic__QFrame], acc: list[AcrQuic__QFrame]) -> list[AcrQuic__QFrame]:
    if (fs is None):
        return reverse(acc)
    else:
        f = head(fs)
        match f:
            case AcrQuic__FAck(_, _):
                return acr_quic__retx_frames(tail(fs), acc)
            case AcrQuic__FPadding(_):
                return acr_quic__retx_frames(tail(fs), acc)
            case AcrQuic__FConnClose(_, _, _, _):
                return acr_quic__retx_frames(tail(fs), acc)
            case AcrQuic__FPathResponse(_):
                return acr_quic__retx_frames(tail(fs), acc)
            case _:
                return acr_quic__retx_frames(tail(fs), cons(f, acc))

# Drop retransmissions of STREAM data for streams that were reset or garbage collected after FIN.
# local
def acr_quic__live_frames(c: AcrQuic__QConn, fs: list[AcrQuic__QFrame], acc: list[AcrQuic__QFrame]) -> list[AcrQuic__QFrame]:
    if (fs is None):
        return reverse(acc)
    else:
        f = head(fs)
        match f:
            case AcrQuic__FStream(sid, _, _, _):
                if ((sid in acr_quic__qconn_streams(c)) and
                    al_truthy(acr_quic__qstream_tx_reset(acr_quic__qconn_streams(c).get(sid)))):
                    return acr_quic__live_frames(c, tail(fs), acc)
                else:
                    return acr_quic__live_frames(c, tail(fs), cons(f, acc))
            case _:
                return acr_quic__live_frames(c, tail(fs), cons(f, acc))

# Requeue the retransmittable frames of a lost packet ahead of other queued frames in space i.
# local
def acr_quic__requeue(c: AcrQuic__QConn, i: int, p: AcrQuic__QSent) -> AcrQuic__QConn:
    fs = acr_quic__live_frames(c, acr_quic__retx_frames(acr_quic__qsent_frames(p), None), None)
    sp = acr_quic__cspace(c, i)
    cnt = acr_quic__qconn_cnt(c)
    return acr_quic__qconn_with_cnt(
        acr_quic__cset(c, i, acr_quic__qspace_with_pending(sp, append(fs, acr_quic__qspace_pending(sp)))),
        acr_quic__qcnt_with_retx(cnt, al_wrap((acr_quic__qcnt_retx(cnt) + al_len(fs))))
    )

# Process each newly acknowledged packet of space i, in descending packet number order.
# local
def acr_quic__ack_each(c: AcrQuic__QConn, i: int, ps: list[AcrQuic__QSent]) -> AcrQuic__QConn:
    if (ps is None):
        return c
    else:
        sp = acr_quic__cspace(c, i)
        p = head(ps)
        c1 = acr_quic__cset(c, i, acr_quic__qspace_with_sent(sp, acr_quic__sn_del(acr_quic__qspace_sent(sp), acr_quic__qsent_pn(p))))
        return acr_quic__ack_each(acr_quic__qconn_with_cc(c1, acr_quic__cc_on_ack(acr_quic__qconn_cc(c1), p)), i, tail(ps))

# True when every range of rs is non-empty and lies strictly below the range before it, as in every
# decoded ACK frame, so no packet number falls in two ranges.
# local
def acr_quic__ranges_descending(rs: list[tuple[int, int]]) -> bool:
    if (rs is None):
        return True
    else:
        return acr_quic__ranges_desc_loop(tail(rs), head(rs))

# ranges-descending step: prev is the range before rs.
# local
def acr_quic__ranges_desc_loop(rs: list[tuple[int, int]], prev: tuple[int, int]) -> bool:
    if (tail(prev) > head(prev)):
        return None
    elif (rs is None):
        return True
    elif (head(head(rs)) >= tail(prev)):
        return None
    else:
        return acr_quic__ranges_desc_loop(tail(rs), head(rs))

# In-flight packets of ps (ascending) inside any range of rs, prepended to acc (so in descending order).
# local
def acr_quic__acked_scan(ps: list[AcrQuic__QSent], rs: list[tuple[int, int]], acc: list[AcrQuic__QSent]) -> list[AcrQuic__QSent]:
    if (ps is None):
        return acc
    else:
        return acr_quic__acked_scan(tail(ps), rs, (
            cons(head(ps), acc)
            if al_truthy(acr_quic__in_ranges(rs, acr_quic__qsent_pn(head(ps))))
            else acc
        ))

# In-flight packets of the ascending disjoint ranges rs, each range prepended to acc in descending order.
# local
def acr_quic__acked_ranges_loop(sent: AcrQuic__SentTree, rs: list[tuple[int, int]], acc: list[AcrQuic__QSent]) -> list[AcrQuic__QSent]:
    if (rs is None):
        return acc
    else:
        return acr_quic__acked_ranges_loop(sent, tail(rs), acr_quic__sn_range_desc(sent, tail(head(rs)), head(head(rs)), acc))

# In-flight packets the ACK ranges cover, in descending packet number order. Decoded ranges are disjoint
# and descending, so each costs one O(log n) range query plus the packets it acknowledges, never a pass
# over every packet in flight; any other range list (built only by local callers) is scanned in full.
# local
def acr_quic__acked_packets(sent: AcrQuic__SentTree, rs: list[tuple[int, int]]) -> list[AcrQuic__QSent]:
    if al_truthy(acr_quic__ranges_descending(rs)):
        return acr_quic__acked_ranges_loop(sent, reverse(rs), None)
    else:
        return acr_quic__acked_scan(reverse(acr_quic__sn_all(sent, None)), rs, None)

# Packets of ps (in flight, numbered below la, descending) that cross the packet or time threshold, in
# the same order.
# local
def acr_quic__lost_packets(ps: list[AcrQuic__QSent], la: int, cutoff: int, acc: list[AcrQuic__QSent]) -> list[AcrQuic__QSent]:
    if (ps is None):
        return reverse(acc)
    else:
        p = head(ps)
        return acr_quic__lost_packets(tail(ps), la, cutoff, (
            cons(p, acc)
            if ((al_wrap((la - acr_quic__qsent_pn(p))) >= 3) or (acr_quic__qsent_time(p) <= cutoff))
            else acc
        ))

# Declare packets lost: release in-flight bytes, requeue their frames and react once to congestion.
# local
def acr_quic__declare_lost(c: AcrQuic__QConn, i: int, ps: list[AcrQuic__QSent], latest: int, now: int) -> AcrQuic__QConn:
    if (ps is None):
        return acr_quic__qconn_with_cc(c, acr_quic__cc_on_loss(acr_quic__qconn_cc(c), latest, now))
    else:
        sp = acr_quic__cspace(c, i)
        p = head(ps)
        c1 = acr_quic__cset(c, i, acr_quic__qspace_with_sent(sp, acr_quic__sn_del(acr_quic__qspace_sent(sp), acr_quic__qsent_pn(p))))
        cc = acr_quic__qconn_cc(c1)
        cnt = acr_quic__qconn_cnt(c1)
        c2 = acr_quic__qconn_with_cnt(
            acr_quic__qconn_with_cc(
                c1,
                acr_quic__qcong_with_bif(
                    cc,
                    acr_quic__imax(0, al_wrap((acr_quic__qcong_bif(cc) - acr_quic__qsent_size(p))))
                )
            ),
            acr_quic__qcnt_with_lost(cnt, al_wrap((acr_quic__qcnt_lost(cnt) + 1)))
        )
        return acr_quic__declare_lost(acr_quic__requeue(c2, i, p), i, tail(ps), acr_quic__imax(latest, acr_quic__qsent_time(p)), now)

# In-flight packets of space i numbered below its largest acknowledged packet, descending: the only
# candidates for loss and time-threshold deadlines.
# local
def acr_quic__below_largest_acked(sp: AcrQuic__QSpace) -> list[AcrQuic__QSent]:
    return acr_quic__sn_range_desc(acr_quic__qspace_sent(sp), -1, al_wrap((acr_quic__qspace_largest_acked(sp) - 1)), None)

# Run packet- and time-threshold loss detection on space i.
# local
def acr_quic__detect_loss(c: AcrQuic__QConn, i: int, now: int) -> AcrQuic__QConn:
    sp = acr_quic__cspace(c, i)
    la = acr_quic__qspace_largest_acked(sp)
    if (la < 0):
        return c
    else:
        lost = acr_quic__lost_packets(acr_quic__below_largest_acked(sp), la, al_wrap((now - acr_quic__loss_delay(c))), None)
        if (lost is None):
            return c
        else:
            return acr_quic__declare_lost(c, i, lost, 0, now)

# Handle an ACK frame for space i: release acked packets, sample RTT, then detect losses.
# local
def acr_quic__on_ack(c: AcrQuic__QConn, i: int, rs: list[tuple[int, int]], now: int) -> AcrQuic__QConn:
    if (rs is None):
        return acr_quic__fail(c, 7, "empty ACK ranges")
    else:
        return acr_quic__on_ack_ne(c, i, rs, now)

# on-ack body for a non-empty range list.
# local
def acr_quic__on_ack_ne(c: AcrQuic__QConn, i: int, rs: list[tuple[int, int]], now: int) -> AcrQuic__QConn:
    sp = acr_quic__cspace(c, i)
    largest = head(head(rs))
    if (largest >= acr_quic__qspace_next_pn(sp)):
        return acr_quic__fail(c, 10, "ACK of unsent packet")
    else:
        sent = acr_quic__qspace_sent(sp)
        acked = acr_quic__acked_packets(sent, rs)
        if (acked is None):
            return c
        else:
            c1 = acr_quic__ack_each(c, i, acked)
            lp = acr_quic__sn_get(sent, largest)
            c2 = (c1 if (lp is None) else acr_quic__rtt_update(c1, al_wrap((now - acr_quic__qsent_time(lp)))))
            sp2 = acr_quic__cspace(c2, i)
            c3 = acr_quic__cset(c2, i, acr_quic__qspace_with_largest_acked(
                sp2,
                acr_quic__imax(largest, acr_quic__qspace_largest_acked(sp2))
            ))
            c4 = acr_quic__qconn_with_cc(c3, acr_quic__qcong_with_pto_count(acr_quic__qconn_cc(c3), 0))
            return acr_quic__detect_loss(c4, i, now)

# Earliest non-negative deadline of ps (send time plus delay), else best.
# local
def acr_quic__loss_deadline_loop(ps: list[AcrQuic__QSent], delay: int, best: int) -> int:
    if (ps is None):
        return best
    else:
        dl = al_wrap((acr_quic__qsent_time(head(ps)) + delay))
        return acr_quic__loss_deadline_loop(tail(ps), delay, (dl if ((dl >= 0) and ((best < 0) or (dl < best))) else best))

# Earliest time-threshold loss deadline for space i, or -1.
# local
def acr_quic__loss_deadline(c: AcrQuic__QConn, i: int) -> int:
    return acr_quic__loss_deadline_loop(acr_quic__below_largest_acked(acr_quic__cspace(c, i)), acr_quic__loss_delay(c), -1)

# PTO deadline for space i (backoff 2^pto-count), or -1 when nothing is in flight.
# local
def acr_quic__pto_deadline(c: AcrQuic__QConn, i: int) -> int:
    sp = acr_quic__cspace(c, i)
    ls = acr_quic__sn_tmax(acr_quic__qspace_sent(sp))
    if ((ls < 0) or (not al_truthy(acr_quic__keys_ok(acr_quic__qspace_tx(sp))))):
        return -1
    else:
        return al_wrap((ls + al_wrap((acr_quic__pto_period(c, i) * al_wrap((1 << (acr_quic__imin(10, acr_quic__qcong_pto_count(acr_quic__qconn_cc(c))) & 63)))))))

# Minimum of two deadlines where -1 means none.
# local
def acr_quic__dl_min(a: int, b: int) -> int:
    if (a < 0):
        return b
    elif (b < 0):
        return a
    elif (a < b):
        return a
    else:
        return b

# Earliest PTO deadline across spaces.
# local
def acr_quic__pto_any(c: AcrQuic__QConn) -> int:
    return acr_quic__dl_min(acr_quic__pto_deadline(c, 0), acr_quic__dl_min(acr_quic__pto_deadline(c, 1), acr_quic__pto_deadline(c, 2)))

# Requeue the oldest in-flight packet of space i as a probe (counted as lost, without a cwnd cut).
# local
def acr_quic__probe_space(c: AcrQuic__QConn, i: int) -> AcrQuic__QConn:
    sp = acr_quic__cspace(c, i)
    p = acr_quic__sn_min(acr_quic__qspace_sent(sp))
    if ((p is None) or (not al_truthy(acr_quic__keys_ok(acr_quic__qspace_tx(sp))))):
        return c
    else:
        c1 = acr_quic__cset(c, i, acr_quic__qspace_with_sent(sp, acr_quic__sn_drop_min(acr_quic__qspace_sent(sp))))
        cc = acr_quic__qconn_cc(c1)
        return acr_quic__requeue(acr_quic__qconn_with_cc(
            c1,
            acr_quic__qcong_with_bif(
                cc,
                acr_quic__imax(0, al_wrap((acr_quic__qcong_bif(cc) - acr_quic__qsent_size(p))))
            )
        ), i, p)

# PTO expiry: back off and send up to two probe packets that bypass the congestion window.
# local
def acr_quic__on_pto(c: AcrQuic__QConn) -> AcrQuic__QConn:
    c1 = acr_quic__probe_space(acr_quic__probe_space(acr_quic__probe_space(c, 0), 1), 2)
    cc = acr_quic__qconn_cc(c1)
    return acr_quic__qconn_with_cc(
        c1,
        acr_quic__qcong_with_probes(
            acr_quic__qcong_with_pto_count(cc, al_wrap((acr_quic__qcong_pto_count(cc) + 1))),
            2
        )
    )

# True when sid was initiated by this endpoint.
# local
def acr_quic__local_sid(c: AcrQuic__QConn, sid: int) -> bool:
    return al_bool(al_num_eq((sid & 1), (0 if al_truthy(acr_quic__qconn_client(c)) else 1)))

# True for unidirectional stream ids.
# local
def acr_quic__uni_sid(sid: int) -> bool:
    return al_bool(al_num_eq((sid & 2), 2))

# Replace stream sid.
# local
def acr_quic__put_stream(c: AcrQuic__QConn, st: AcrQuic__QStream) -> AcrQuic__QConn:
    return acr_quic__qconn_with_streams(c, map_put(acr_quic__qconn_streams(c), acr_quic__qstream_id(st), st))

# Append sid to the round-robin send queue unless already present.
# local
def acr_quic__enqueue_send(c: AcrQuic__QConn, sid: int) -> AcrQuic__QConn:
    if al_truthy(member(sid, acr_quic__qconn_sendq(c))):
        return c
    else:
        return acr_quic__qconn_with_sendq(c, append(acr_quic__qconn_sendq(c), [sid]))

# True when a stream has bytes or a FIN waiting to be sent.
# local
def acr_quic__stream_sendable(st: AcrQuic__QStream) -> bool:
    return (
        (
            True
            if (al_len(acr_quic__qstream_tx_buf(st)) > 0)
            else (
                al_bool((not al_truthy(acr_quic__qstream_tx_fin_sent(st))))
                if al_truthy(acr_quic__qstream_tx_fin(st))
                else None
            )
        )
        if (not al_truthy(acr_quic__qstream_tx_reset(st)))
        else None
    )

# Re-enqueue every stream with pending data (after a MAX_DATA credit increase).
# local
def acr_quic__enqueue_all(c: AcrQuic__QConn, ks: list[int]) -> AcrQuic__QConn:
    if (ks is None):
        return c
    else:
        return acr_quic__enqueue_all((
            acr_quic__enqueue_send(c, head(ks))
            if al_truthy(acr_quic__stream_sendable(acr_quic__qconn_streams(c).get(head(ks))))
            else c
        ), tail(ks))

# Implicitly open peer streams of one type with indices from..to (RFC 9000 Section 3.2).
# local
def acr_quic__open_peer_streams(c: AcrQuic__QConn, uni: bool, from_: int, to: int) -> AcrQuic__QConn:
    if (from_ > to):
        fl = acr_quic__qconn_flow(c)
        return acr_quic__qconn_with_flow(
            c,
            (
                acr_quic__qflow_with_peer_uni_count(fl, al_wrap((to + 1)))
                if al_truthy(uni)
                else acr_quic__qflow_with_peer_bidi_count(fl, al_wrap((to + 1)))
            )
        )
    else:
        fl = acr_quic__qconn_flow(c)
        sid = al_wrap((al_wrap((from_ * 4)) + al_wrap(((1 if al_truthy(acr_quic__qconn_client(c)) else 0) + (2 if al_truthy(uni) else 0)))))
        st = acr_quic__new_stream(sid, (0 if al_truthy(uni) else acr_quic__qflow_peer_sd_bl(fl)), acr_quic__quicconfig_max_stream_data(acr_quic__qconn_cfg(c)))
        return acr_quic__open_peer_streams(acr_quic__qconn_with_new_streams(
            acr_quic__put_stream(c, st),
            append(acr_quic__qconn_new_streams(c), [sid])
        ), uni, al_wrap((from_ + 1)), to)

# Garbage collect a stream once both directions are finished; peer streams return MAX_STREAMS credit.
# local
def acr_quic__maybe_gc(c: AcrQuic__QConn, sid: int) -> AcrQuic__QConn:
    if (not (sid in acr_quic__qconn_streams(c))):
        return c
    else:
        st = acr_quic__qconn_streams(c).get(sid)
        local = acr_quic__local_sid(c, sid)
        uni = acr_quic__uni_sid(sid)
        rx_done = al_or(
            (local if al_truthy(uni) else None),
            lambda: al_or(
                acr_quic__qstream_fin_delivered(st),
                lambda: al_bool((acr_quic__qstream_rx_reset(st) >= 0))
            )
        )
        tx_done = al_or(
            (al_bool((not al_truthy(local))) if al_truthy(uni) else None),
            lambda: al_or(
                acr_quic__qstream_tx_reset(st),
                lambda: (
                    al_bool(al_num_eq(al_len(acr_quic__qstream_tx_buf(st)), 0))
                    if al_truthy(acr_quic__qstream_tx_fin_sent(st))
                    else None
                )
            )
        )
        if (not (al_truthy(rx_done) and al_truthy(tx_done))):
            return c
        else:
            c1 = acr_quic__qconn_with_new_streams(
                acr_quic__qconn_with_streams(c, map_del(acr_quic__qconn_streams(c), sid)),
                acr_quic__drop_sid(acr_quic__qconn_new_streams(c), sid, None)
            )
            if al_truthy(local):
                return c1
            else:
                return acr_quic__credit_streams(c1, uni)

# Remove sid from a pending accept queue, so a collected stream never stays queued and the queue
# stays bounded by the live stream map (itself bounded by MAX_STREAMS).
# local
def acr_quic__drop_sid(xs: list[int], sid: int, acc: list[int]) -> list[int]:
    if (xs is None):
        return reverse(acc)
    elif al_num_eq(head(xs), sid):
        return acr_quic__drop_sid(tail(xs), sid, acc)
    else:
        return acr_quic__drop_sid(tail(xs), sid, cons(head(xs), acc))

# Count a closed peer stream and raise MAX_STREAMS when half the window has been used.
# local
def acr_quic__credit_streams(c: AcrQuic__QConn, uni: bool) -> AcrQuic__QConn:
    fl = acr_quic__qconn_flow(c)
    w = acr_quic__quicconfig_max_streams(acr_quic__qconn_cfg(c))
    closed = al_wrap((1 + (
        acr_quic__qflow_peer_uni_closed(fl)
        if al_truthy(uni)
        else acr_quic__qflow_peer_bidi_closed(fl)
    )))
    lim = (acr_quic__qflow_our_max_uni(fl) if al_truthy(uni) else acr_quic__qflow_our_max_bidi(fl))
    fl1 = (
        acr_quic__qflow_with_peer_uni_closed(fl, closed)
        if al_truthy(uni)
        else acr_quic__qflow_with_peer_bidi_closed(fl, closed)
    )
    if (al_wrap((lim - closed)) >= acr_quic__imax(1, al_wrap((w // 2)))):
        return acr_quic__qconn_with_flow(c, fl1)
    else:
        nl = al_wrap((closed + w))
        return acr_quic__queue_frame(acr_quic__qconn_with_flow(
            c,
            (
                acr_quic__qflow_with_our_max_uni(fl1, nl)
                if al_truthy(uni)
                else acr_quic__qflow_with_our_max_bidi(fl1, nl)
            )
        ), 2, AcrQuic__FMaxStreams(al_bool((not al_truthy(uni))), nl))

# Accept STREAM data for an existing stream with flow control and final size checks.
# local
def acr_quic__stream_rx(c: AcrQuic__QConn, sid: int, off: int, d: str, fin: bool) -> AcrQuic__QConn:
    st = acr_quic__qconn_streams(c).get(sid)
    rxfin = acr_quic__qstream_rx_fin(st)
    high = acr_quic__qstream_rx_high(st)
    fl = acr_quic__qconn_flow(c)
    end = (
        -1
        if ((off < 0) or (off > al_wrap((acr_quic__qstream_rx_max(st) - al_len(d)))))
        else al_wrap((off + al_len(d)))
    )
    if (off < 0):
        return acr_quic__fail(c, 7, "negative STREAM offset")
    elif ((acr_quic__qstream_rx_reset(st) >= 0) and (off > al_wrap((rxfin - al_len(d))))):
        return acr_quic__fail(c, 6, "data beyond reset final size")
    elif ((acr_quic__qstream_rx_reset(st) >= 0) and
        al_truthy(fin) and
        (not al_num_eq(al_wrap((off + al_len(d))), rxfin))):
        return acr_quic__fail(c, 6, "final size changed after reset")
    elif (acr_quic__qstream_rx_reset(st) >= 0):
        return c
    elif (end < 0):
        return acr_quic__fail(c, 3, "stream flow control exceeded")
    elif ((rxfin >= 0) and (end > rxfin)):
        return acr_quic__fail(c, 6, "data beyond final size")
    elif (al_truthy(fin) and (rxfin >= 0) and (not al_num_eq(end, rxfin))):
        return acr_quic__fail(c, 6, "final size changed")
    elif (al_truthy(fin) and (end < high)):
        return acr_quic__fail(c, 6, "final size below received data")
    else:
        delta = acr_quic__imax(0, al_wrap((end - high)))
        if (delta > al_wrap((acr_quic__qflow_rx_max_data(fl) - acr_quic__qflow_rx_data(fl)))):
            return acr_quic__fail(c, 3, "connection flow control exceeded")
        else:
            ins = acr_quic__reasm_insert(acr_quic__qstream_rx_chunks(st), acr_quic__qstream_rx_off(st), off, d, acr_quic__stream_chunk_cap())
            if (not al_truthy(acr_quic__rxins_ok(ins))):
                return acr_quic__fail(c, 10, "too many out-of-order stream fragments")
            else:
                new = acr_quic__rxins_data(ins)
                st2 = acr_quic__make_qstream(
                    sid,
                    acr_quic__qstream_tx_buf(st),
                    acr_quic__qstream_tx_off(st),
                    acr_quic__qstream_tx_fin(st),
                    acr_quic__qstream_tx_fin_sent(st),
                    acr_quic__qstream_tx_max(st),
                    acr_quic__qstream_tx_reset(st),
                    acr_quic__rxins_chunks(ins),
                    acr_quic__rxins_off(ins),
                    acr_quic__rev_onto(new, acr_quic__qstream_rx_ready(st)),
                    al_wrap((acr_quic__qstream_rx_ready_len(st) + acr_quic__chunks_len(new, 0))),
                    (end if al_truthy(fin) else rxfin),
                    acr_quic__imax(high, end),
                    acr_quic__qstream_rx_max(st),
                    acr_quic__qstream_rx_read(st),
                    -1,
                    acr_quic__qstream_fin_delivered(st)
                )
                return acr_quic__qconn_with_flow(
                    acr_quic__put_stream(c, st2),
                    acr_quic__qflow_with_rx_data(fl, al_wrap((acr_quic__qflow_rx_data(fl) + delta)))
                )

# Route a STREAM frame, opening peer streams implicitly and enforcing direction and limits.
# local
def acr_quic__on_stream(c: AcrQuic__QConn, sid: int, off: int, d: str, fin: bool) -> AcrQuic__QConn:
    local = acr_quic__local_sid(c, sid)
    uni = acr_quic__uni_sid(sid)
    fl = acr_quic__qconn_flow(c)
    idx = (sid >> 2)
    if (al_truthy(local) and al_truthy(uni)):
        return acr_quic__fail(c, 5, "STREAM on local unidirectional stream")
    elif (sid in acr_quic__qconn_streams(c)):
        return acr_quic__stream_rx(c, sid, off, d, fin)
    elif al_truthy(local):
        if (idx < (acr_quic__qflow_next_uni(fl) if al_truthy(uni) else acr_quic__qflow_next_bidi(fl))):
            return c
        else:
            return acr_quic__fail(c, 5, "STREAM on unopened stream")
    else:
        cnt = (acr_quic__qflow_peer_uni_count(fl) if al_truthy(uni) else acr_quic__qflow_peer_bidi_count(fl))
        lim = (acr_quic__qflow_our_max_uni(fl) if al_truthy(uni) else acr_quic__qflow_our_max_bidi(fl))
        if (idx < cnt):
            return c
        elif (idx >= lim):
            return acr_quic__fail(c, 4, "stream limit exceeded")
        else:
            return acr_quic__stream_rx(acr_quic__open_peer_streams(c, uni, cnt, idx), sid, off, d, fin)

# RESET_STREAM from the peer: validate the final size against the final-size rules and both flow
# control limits (RFC 9000 Sections 4.5, 19.4), drop buffered data, return the discarded bytes as
# connection credit, record the code and collect the stream once both directions are done.
# local
def acr_quic__on_reset(c: AcrQuic__QConn, sid: int, code: int, final: int) -> AcrQuic__QConn:
    if (al_truthy(acr_quic__local_sid(c, sid)) and al_truthy(acr_quic__uni_sid(sid))):
        return acr_quic__fail(c, 5, "RESET_STREAM on local unidirectional stream")
    elif (not (sid in acr_quic__qconn_streams(c))):
        uni = acr_quic__uni_sid(sid)
        fl = acr_quic__qconn_flow(c)
        idx = (sid >> 2)
        cnt = (acr_quic__qflow_peer_uni_count(fl) if al_truthy(uni) else acr_quic__qflow_peer_bidi_count(fl))
        lim = (acr_quic__qflow_our_max_uni(fl) if al_truthy(uni) else acr_quic__qflow_our_max_bidi(fl))
        if al_truthy(acr_quic__local_sid(c, sid)):
            if (idx < acr_quic__qflow_next_bidi(fl)):
                return c
            else:
                return acr_quic__fail(c, 5, "RESET_STREAM on unopened stream")
        elif (idx < cnt):
            return c
        elif (idx >= lim):
            return acr_quic__fail(c, 4, "stream limit exceeded")
        else:
            return acr_quic__on_reset(acr_quic__open_peer_streams(c, uni, cnt, idx), sid, code, final)
    else:
        st = acr_quic__qconn_streams(c).get(sid)
        fl = acr_quic__qconn_flow(c)
        delta = acr_quic__imax(0, al_wrap((final - acr_quic__qstream_rx_high(st))))
        if (acr_quic__qstream_rx_reset(st) >= 0):
            if al_num_eq(final, acr_quic__qstream_rx_fin(st)):
                return c
            else:
                return acr_quic__fail(c, 6, "reset final size changed")
        elif (final < acr_quic__qstream_rx_high(st)):
            return acr_quic__fail(c, 6, "reset final size below received data")
        elif ((acr_quic__qstream_rx_fin(st) >= 0) and (not al_num_eq(final, acr_quic__qstream_rx_fin(st)))):
            return acr_quic__fail(c, 6, "reset final size changed")
        elif (final > acr_quic__qstream_rx_max(st)):
            return acr_quic__fail(c, 3, "reset final size exceeds stream flow control")
        elif (delta > al_wrap((acr_quic__qflow_rx_max_data(fl) - acr_quic__qflow_rx_data(fl)))):
            return acr_quic__fail(c, 3, "reset final size exceeds connection flow control")
        else:
            st2 = acr_quic__qstream_with_rx_chunks(
                acr_quic__qstream_with_rx_ready_len(
                    acr_quic__qstream_with_rx_ready(
                        acr_quic__qstream_with_rx_fin(acr_quic__qstream_with_rx_reset(st, code), final),
                        None
                    ),
                    0
                ),
                AcrQuic__CkTip()
            )
            c1 = acr_quic__qconn_with_flow(
                acr_quic__put_stream(c, st2),
                acr_quic__qflow_with_rx_data(fl, al_wrap((acr_quic__qflow_rx_data(fl) + delta)))
            )
            c2 = acr_quic__consume_credit(c1, st2, acr_quic__imax(0, al_wrap((final - acr_quic__qstream_rx_read(st)))))
            return acr_quic__maybe_gc(c2, sid)

# Abandon sending on a stream with RESET_STREAM carrying the bytes already sent as final size.
# local
def acr_quic__reset_local(c: AcrQuic__QConn, sid: int, code: int) -> AcrQuic__QConn:
    if (not (sid in acr_quic__qconn_streams(c))):
        return c
    else:
        st = acr_quic__qconn_streams(c).get(sid)
        if (al_truthy(acr_quic__qstream_tx_reset(st)) or
            (al_truthy(acr_quic__uni_sid(sid)) and (not al_truthy(acr_quic__local_sid(c, sid))))):
            return c
        else:
            return acr_quic__maybe_gc(acr_quic__queue_frame(acr_quic__put_stream(c, acr_quic__qstream_with_tx_buf(acr_quic__qstream_with_tx_reset(st, True), "")), 2, AcrQuic__FResetStream(sid, code, acr_quic__qstream_tx_off(st))), sid)

# Apply a MAX_STREAM_DATA credit and wake the stream's sender.
# local
def acr_quic__on_max_stream_data(c: AcrQuic__QConn, sid: int, n: int) -> AcrQuic__QConn:
    if (not (sid in acr_quic__qconn_streams(c))):
        return c
    else:
        st = acr_quic__qconn_streams(c).get(sid)
        if (n <= acr_quic__qstream_tx_max(st)):
            return c
        else:
            c1 = acr_quic__put_stream(c, acr_quic__qstream_with_tx_max(st, n))
            if al_truthy(acr_quic__stream_sendable(st)):
                return acr_quic__enqueue_send(c1, sid)
            else:
                return c1

# Validate a STOP_SENDING or MAX_STREAM_DATA frame, both about our sending part of sid: a receive-only
# (peer unidirectional) stream or an unopened local stream is STREAM_STATE_ERROR (RFC 9000 Sections
# 19.5 and 19.10), and an unopened peer bidirectional stream is opened implicitly (Section 3.2).
# local
def acr_quic__send_part_frame(c: AcrQuic__QConn, sid: int, what: str) -> AcrQuic__QConn:
    local = acr_quic__local_sid(c, sid)
    uni = acr_quic__uni_sid(sid)
    fl = acr_quic__qconn_flow(c)
    idx = (sid >> 2)
    if (al_truthy(uni) and (not al_truthy(local))):
        return acr_quic__fail(c, 5, (what + " on receive-only stream"))
    elif (sid in acr_quic__qconn_streams(c)):
        return c
    elif al_truthy(local):
        if (idx < (acr_quic__qflow_next_uni(fl) if al_truthy(uni) else acr_quic__qflow_next_bidi(fl))):
            return c
        else:
            return acr_quic__fail(c, 5, (what + " on unopened stream"))
    elif (idx < acr_quic__qflow_peer_bidi_count(fl)):
        return c
    elif (idx >= acr_quic__qflow_our_max_bidi(fl)):
        return acr_quic__fail(c, 4, "stream limit exceeded")
    else:
        return acr_quic__open_peer_streams(c, None, acr_quic__qflow_peer_bidi_count(fl), idx)

# Most PATH_RESPONSE frames queued at once; further PATH_CHALLENGEs are dropped until one is sent.
# local
def acr_quic__max_path_resps() -> int:
    return 8

# Answer a PATH_CHALLENGE by prepending its PATH_RESPONSE (O(1), sent first) while fewer than
# max-path-resps responses are queued.
# local
def acr_quic__on_path_challenge(c: AcrQuic__QConn, d: str) -> AcrQuic__QConn:
    if (acr_quic__qconn_path_resps(c) >= acr_quic__max_path_resps()):
        return c
    else:
        sp = acr_quic__cspace(c, 2)
        return acr_quic__qconn_with_path_resps(
            acr_quic__cset(c, 2, acr_quic__qspace_with_pending(sp, cons(AcrQuic__FPathResponse(d), acr_quic__qspace_pending(sp)))),
            al_wrap((acr_quic__qconn_path_resps(c) + 1))
        )

# Number of PATH_RESPONSE frames among fs.
# local
def acr_quic__count_path_resps(fs: list[AcrQuic__QFrame], acc: int) -> int:
    if (fs is None):
        return acc
    else:
        return acr_quic__count_path_resps(tail(fs), (lambda __xar_m: (al_wrap((acc + 1)) if isinstance(__xar_m, AcrQuic__FPathResponse) else acc))(head(fs)))

# Validate DATA_BLOCKED, STREAM_DATA_BLOCKED and STREAMS_BLOCKED (RFC 9000 Sections 19.12..19.14); only the
# stream states of STREAM_DATA_BLOCKED can fail, as STREAMS_BLOCKED counts above 2^60 already fail decoding.
# local
def acr_quic__on_blocked(c: AcrQuic__QConn, kind: int, sid: int) -> AcrQuic__QConn:
    if (al_num_eq(kind, 20) or al_num_eq(kind, 22) or al_num_eq(kind, 23)):
        return c
    elif al_num_eq(kind, 21):
        local = acr_quic__local_sid(c, sid)
        uni = acr_quic__uni_sid(sid)
        fl = acr_quic__qconn_flow(c)
        idx = (sid >> 2)
        if (al_truthy(local) and al_truthy(uni)):
            return acr_quic__fail(c, 5, "STREAM_DATA_BLOCKED on send-only stream")
        elif (sid in acr_quic__qconn_streams(c)):
            return c
        elif al_truthy(local):
            if (idx < acr_quic__qflow_next_bidi(fl)):
                return c
            else:
                return acr_quic__fail(c, 5, "STREAM_DATA_BLOCKED on unopened stream")
        else:
            cnt = (acr_quic__qflow_peer_uni_count(fl) if al_truthy(uni) else acr_quic__qflow_peer_bidi_count(fl))
            mlim = (acr_quic__qflow_our_max_uni(fl) if al_truthy(uni) else acr_quic__qflow_our_max_bidi(fl))
            if (idx < cnt):
                return c
            elif (idx >= mlim):
                return acr_quic__fail(c, 4, "stream limit exceeded")
            else:
                return acr_quic__open_peer_streams(c, uni, cnt, idx)
    else:
        return c

# Process an application-space-only frame.
# local
def acr_quic__on_app_frame(c: AcrQuic__QConn, f: AcrQuic__QFrame) -> AcrQuic__QConn:
    match f:
        case AcrQuic__FStream(sid, off, d, fin):
            return acr_quic__on_stream(c, sid, off, d, fin)
        case AcrQuic__FResetStream(sid, code, final):
            return acr_quic__on_reset(c, sid, code, final)
        case AcrQuic__FStopSending(sid, code):
            c1 = acr_quic__send_part_frame(c, sid, "STOP_SENDING")
            if al_truthy(acr_quic__conn_done(c1)):
                return c1
            else:
                return acr_quic__reset_local(c1, sid, code)
        case AcrQuic__FMaxData(n):
            fl = acr_quic__qconn_flow(c)
            if (n <= acr_quic__qflow_peer_max_data(fl)):
                return c
            else:
                return acr_quic__enqueue_all(acr_quic__qconn_with_flow(c, acr_quic__qflow_with_peer_max_data(fl, n)), map_keys(acr_quic__qconn_streams(c)))
        case AcrQuic__FMaxStreamData(sid, n):
            c1 = acr_quic__send_part_frame(c, sid, "MAX_STREAM_DATA")
            if al_truthy(acr_quic__conn_done(c1)):
                return c1
            else:
                return acr_quic__on_max_stream_data(c1, sid, n)
        case AcrQuic__FMaxStreams(bidi, n):
            fl = acr_quic__qconn_flow(c)
            lim = acr_quic__imin(n, acr_quic__max_stream_count())
            return acr_quic__qconn_with_flow(
                c,
                (
                    acr_quic__qflow_with_peer_max_bidi(fl, acr_quic__imax(lim, acr_quic__qflow_peer_max_bidi(fl)))
                    if al_truthy(bidi)
                    else acr_quic__qflow_with_peer_max_uni(fl, acr_quic__imax(lim, acr_quic__qflow_peer_max_uni(fl)))
                )
            )
        case AcrQuic__FBlocked(kind, sid, _):
            return acr_quic__on_blocked(c, kind, sid)
        case AcrQuic__FPathChallenge(d):
            return acr_quic__on_path_challenge(c, d)
        case AcrQuic__FNewToken(_):
            if al_truthy(acr_quic__qconn_client(c)):
                return c
            else:
                return acr_quic__fail(c, 10, "NEW_TOKEN from client")
        case AcrQuic__FHandshakeDone():
            if al_truthy(acr_quic__qconn_client(c)):
                return acr_quic__qconn_with_discard(c, (acr_quic__qconn_discard(c) | 2))
            else:
                return acr_quic__fail(c, 10, "HANDSHAKE_DONE from client")
        case _:
            return c

# Process one frame from space i.
# local
def acr_quic__on_frame(c: AcrQuic__QConn, i: int, f: AcrQuic__QFrame, now: int) -> AcrQuic__QConn:
    match f:
        case AcrQuic__FPadding(_):
            return c
        case AcrQuic__FPing():
            return c
        case AcrQuic__FAck(_, rs):
            return acr_quic__on_ack(c, i, rs, now)
        case AcrQuic__FCrypto(off, d):
            return acr_quic__on_crypto(c, i, off, d)
        case AcrQuic__FConnClose(app, code, _, _):
            if (al_truthy(app) and (i < 2)):
                return acr_quic__fail(c, 10, "application CONNECTION_CLOSE in handshake space")
            else:
                return acr_quic__qconn_with_peer_code(acr_quic__qconn_with_state(c, 3), code)
        case _:
            if (i < 2):
                return acr_quic__fail(c, 10, "frame not permitted in handshake space")
            else:
                return acr_quic__on_app_frame(c, f)

# Process frames in order until an error or close.
# local
def acr_quic__frames_loop(c: AcrQuic__QConn, i: int, fs: list[AcrQuic__QFrame], now: int) -> AcrQuic__QConn:
    if ((fs is None) or al_truthy(acr_quic__conn_done(c))):
        return c
    else:
        return acr_quic__frames_loop(acr_quic__on_frame(c, i, head(fs), now), i, tail(fs), now)

# Record an authenticated packet and process its frames; a server treats an authenticated Handshake
# packet as client address validation (RFC 9000 Section 8.1). Set reserved bits are PROTOCOL_VIOLATION
# and a duplicate is only re-acknowledged when it is ack-eliciting and not below the replay floor.
# local
def acr_quic__accept_packet(c: AcrQuic__QConn, i: int, h: AcrQuic__QHdr, up: AcrQuic__QPacket, now: int) -> AcrQuic__QConn:
    sp = acr_quic__cspace(c, i)
    pn = acr_quic__qpacket_pn(up)
    fs = acr_quic__quic_decode_frames(acr_quic__qpacket_payload(up))
    if al_truthy(acr_quic__reserved_set(acr_quic__qhdr_long(h), acr_quic__qpacket_first(up))):
        return acr_quic__fail(c, 10, "reserved header bits set")
    elif al_truthy(acr_quic__quic_pn_window_dup(acr_quic__qspace_rx_ranges(sp), acr_quic__qspace_rx_floor(sp), pn)):
        if ((pn >= acr_quic__qspace_rx_floor(sp)) and
            (not (fs is None)) and
            al_truthy(acr_quic__frames_eliciting(fs))):
            return acr_quic__cset(c, i, acr_quic__qspace_with_ack_pending(sp, True))
        else:
            return c
    elif (fs is None):
        return acr_quic__fail(c, 7, "frame encoding error")
    else:
        win = acr_quic__quic_pn_window_add(acr_quic__qspace_rx_ranges(sp), acr_quic__qspace_rx_floor(sp), pn)
        sp2 = acr_quic__qspace_with_ack_pending(
            acr_quic__qspace_with_largest_rx(
                acr_quic__qspace_with_rx_floor(acr_quic__qspace_with_rx_ranges(sp, head(win)), tail(win)),
                acr_quic__imax(pn, acr_quic__qspace_largest_rx(sp))
            ),
            al_or(acr_quic__qspace_ack_pending(sp), lambda: acr_quic__frames_eliciting(fs))
        )
        c1 = acr_quic__cset(c, i, sp2)
        c2 = (
            acr_quic__qconn_with_dcid(c1, acr_quic__qhdr_scid(h))
            if (al_truthy(acr_quic__qconn_client(c1)) and
                (i < 2) and
                al_equal(acr_quic__qconn_dcid(c1), acr_quic__qconn_odcid(c1)))
            else c1
        )
        cnt = acr_quic__qconn_cnt(c2)
        c3 = acr_quic__qconn_with_last_rx(
            acr_quic__qconn_with_cnt(c2, acr_quic__qcnt_with_recv(cnt, al_wrap((acr_quic__qcnt_recv(cnt) + 1)))),
            now
        )
        c3v = (acr_quic__qconn_with_validated(c3, True) if al_num_eq(i, 1) else c3)
        c4 = acr_quic__frames_loop(c3v, i, fs, now)
        if ((not al_truthy(acr_quic__qconn_client(c4))) and
            al_num_eq(i, 1) and
            al_truthy(acr_quic__keys_ok(acr_quic__qspace_tx(acr_quic__qconn_sp0(c4))))):
            return acr_quic__discard_space(c4, 0)
        else:
            return c4

# Decrypt and process one packet (pkt starts at the packet; h parsed from it); a client drops server
# Initials with a non-empty token (RFC 9000 Section 17.2.2).
# local
def acr_quic__on_packet(c: AcrQuic__QConn, pkt: str, h: AcrQuic__QHdr, now: int) -> AcrQuic__QConn:
    i = (2 if (not al_truthy(acr_quic__qhdr_long(h))) else (0 if al_num_eq(acr_quic__qhdr_ptype(h), 0) else (1 if al_num_eq(acr_quic__qhdr_ptype(h), 2) else -1)))
    dcid = acr_quic__qhdr_dcid(h)
    dcid_ok = (
        al_equal(dcid, acr_quic__qconn_scid(c)) or
        (
            al_bool((not al_truthy(acr_quic__qconn_client(c)))) and
            (al_bool((i < 2)) and al_equal(dcid, acr_quic__qconn_odcid(c)))
        )
    )
    if ((i < 0) or
        (not al_truthy(dcid_ok)) or
        (al_truthy(acr_quic__qconn_client(c)) and
            al_num_eq(i, 0) and
            (al_len(acr_quic__qhdr_token(h)) > 0))):
        return c
    else:
        sp = acr_quic__cspace(c, i)
        if (al_num_eq(i, 2) and
            (not al_truthy(acr_quic__qconn_client(c))) and
            al_num_eq(acr_quic__qconn_state(c), 0)):
            if (al_len(acr_quic__qconn_early(c)) < 16):
                return acr_quic__qconn_with_early(c, append(acr_quic__qconn_early(c), [pkt]))
            else:
                return c
        elif al_truthy(acr_quic__keys_ok(acr_quic__qspace_rx(sp))):
            up = acr_quic__unprotect_any(pkt, h, acr_quic__qspace_rx(sp), acr_quic__qspace_largest_rx(sp))
            if (up is None):
                return c
            else:
                return acr_quic__accept_packet(c, i, h, up, now)
        else:
            return c

# Server: 1-RTT packets that arrived before the handshake completed.
# local
def acr_quic__replay_early(c: AcrQuic__QConn, xs: list[str], now: int) -> AcrQuic__QConn:
    if ((xs is None) or al_truthy(acr_quic__conn_done(c))):
        return c
    else:
        h = acr_quic__quic_parse_header(head(xs), 8)
        return acr_quic__replay_early((c if (h is None) else acr_quic__on_packet(c, head(xs), h, now)), tail(xs), now)

# Process every coalesced packet in a datagram; a packet that would not advance strictly past its
# packet number offset (or past the datagram) ends processing, so the loop always terminates.
# local
def acr_quic__pkt_loop(c: AcrQuic__QConn, d: str, now: int) -> AcrQuic__QConn:
    if (al_num_eq(al_len(d), 0) or al_truthy(acr_quic__conn_done(c))):
        return c
    else:
        h = acr_quic__quic_parse_header(d, 8)
        if (h is None):
            return c
        else:
            end = acr_quic__qhdr_end(h)
            if ((end <= acr_quic__qhdr_pnoff(h)) or (end <= 0) or (end > al_len(d))):
                return c
            else:
                return acr_quic__pkt_loop(acr_quic__on_packet(c, al_sub(d, 0, end), h, now), al_sub(d, end, al_len(d)), now)

# Entry point for a datagram from the network; closing connections answer with CONNECTION_CLOSE.
# local
def acr_quic__on_dgram(c: AcrQuic__QConn, d: str, ip: str, port: int, now: int) -> AcrQuic__QConn:
    if (not (al_equal(ip, acr_quic__qconn_ip(c)) and al_num_eq(port, acr_quic__qconn_port(c)))):
        return c
    elif al_num_eq(acr_quic__qconn_state(c), 2):
        c1 = acr_quic__qconn_with_rx_bytes(c, al_wrap((acr_quic__qconn_rx_bytes(c) + al_len(d))))
        if (acr_quic__qconn_close_resends(c1) < 3):
            return acr_quic__qconn_with_close_due(c1, True)
        else:
            return c1
    elif al_num_eq(acr_quic__qconn_state(c), 3):
        return c
    else:
        c1 = acr_quic__pkt_loop(acr_quic__qconn_with_rx_bytes(c, al_wrap((acr_quic__qconn_rx_bytes(c) + al_len(d)))), d, now)
        if (al_num_eq(acr_quic__qconn_state(c1), 1) and
            (not al_truthy(acr_quic__qconn_client(c1))) and
            (not (acr_quic__qconn_early(c1) is None))):
            return acr_quic__replay_early(acr_quic__qconn_with_early(c1, None), acr_quic__qconn_early(c1), now)
        else:
            return c1

# Sum (buffered-bytes chunk-count contiguous-offset) over the streams in ks.
# local
def acr_quic__stream_totals(c: AcrQuic__QConn, ks: list[int], b: int, n: int, off: int) -> list[int]:
    if (ks is None):
        return [b, n, off]
    else:
        st = acr_quic__qconn_streams(c).get(head(ks))
        ch = acr_quic__qstream_rx_chunks(st)
        return acr_quic__stream_totals(c, tail(ks), al_wrap((b + acr_quic__ck_bytes(ch))), al_wrap((n + acr_quic__ck_count(ch))), al_wrap((off + acr_quic__qstream_rx_off(st))))

# Test hook: process frames as the payload of one packet in space i of a fresh connection (space 2
# starts established) and report (err-code close-space streams rx-data buffered-bytes chunks
# contiguous-offset accept-queue app-pending rx-max-data), the buffered/chunk/offset fields totalled over every
# stream plus the CRYPTO buffer of space i; accept-queue is the number of peer streams awaiting accept,
# app-pending the number of frames queued in the application space and rx-max-data the connection receive limit.
def acr_quic__quic_debug_frames(cfg: AcrQuic__QuicConfig, client: bool, i: int, fs: list[AcrQuic__QFrame]) -> list[int]:
    c0 = acr_quic__new_conn(client, -1, "", 0, "peerscid", "ourscid1", "origdcid", cfg, sha256("acr_quic debug"), 0, None)
    c = acr_quic__frames_loop((acr_quic__qconn_with_state(c0, 1) if al_num_eq(i, 2) else c0), i, fs, 0)
    sp = acr_quic__cspace(c, i)
    cr = acr_quic__qspace_crypto_rx(sp)
    tot = acr_quic__stream_totals(c, map_keys(acr_quic__qconn_streams(c)), 0, 0, 0)
    return [
        acr_quic__qconn_err_code(c),
        acr_quic__close_space(c),
        al_len(acr_quic__qconn_streams(c)),
        acr_quic__qflow_rx_data(acr_quic__qconn_flow(c)),
        al_wrap((nth(0, tot) + acr_quic__ck_bytes(cr))),
        al_wrap((nth(1, tot) + acr_quic__ck_count(cr))),
        al_wrap((nth(2, tot) + acr_quic__qspace_crypto_rx_off(sp))),
        al_len(acr_quic__qconn_new_streams(c)),
        al_len(acr_quic__qspace_pending(acr_quic__qconn_sp2(c))),
        acr_quic__qflow_rx_max_data(acr_quic__qconn_flow(c))
    ]

# Feed datagrams into conn (from its peer address) one at a time, recording (err-code ack-pending recv)
# after each and clearing ack-pending as a flush would.
# local
def acr_quic__debug_dgrams_loop(c: AcrQuic__QConn, i: int, ds: list[str], acc: list[list[int]]) -> list[list[int]]:
    if (ds is None):
        return reverse(acc)
    else:
        c1 = acr_quic__on_dgram(c, head(ds), acr_quic__qconn_ip(c), acr_quic__qconn_port(c), 0)
        sp = acr_quic__cspace(c1, i)
        return acr_quic__debug_dgrams_loop(acr_quic__cset(c1, i, acr_quic__qspace_with_ack_pending(sp, None)), i, tail(ds), cons(
            [
                acr_quic__qconn_err_code(c1),
                (1 if al_truthy(acr_quic__qspace_ack_pending(sp)) else 0),
                acr_quic__qcnt_recv(acr_quic__qconn_cnt(c1))
            ],
            acc
        ))

# Test hook: run raw datagrams through the receive path of a fresh connection (scid "ourscid1",
# original DCID "origdcid", Initial keys only) and report (err-code ack-pending recv-count) of space i
# after each datagram.
def acr_quic__quic_debug_dgrams(cfg: AcrQuic__QuicConfig, client: bool, i: int, ds: list[str]) -> list[list[int]]:
    return acr_quic__debug_dgrams_loop(acr_quic__new_conn(client, -1, "", 0, "peerscid", "ourscid1", "origdcid", cfg, sha256("acr_quic debug"), 0, None), i, ds, None)

# Packets pn, pn+step, ... below hi added to st: packet pn has 1000 + 50 * (pn mod 5) bytes, was sent at
# time 10 + pn and carries MAX_DATA pn.
# local
def acr_quic__debug_sent(pn: int, hi: int, step: int, st: AcrQuic__SentTree) -> AcrQuic__SentTree:
    if (pn >= hi):
        return st
    else:
        return acr_quic__debug_sent(al_wrap((pn + step)), hi, step, acr_quic__sn_put(st, acr_quic__make_qsent(
            pn,
            al_wrap((10 + pn)),
            al_wrap((1000 + al_wrap((50 * (pn % 5))))),
            [AcrQuic__FMaxData(pn)]
        )))

# Sum of the packet numbers of ps.
# local
def acr_quic__pn_sum(ps: list[AcrQuic__QSent], acc: int) -> int:
    if (ps is None):
        return acc
    else:
        return acr_quic__pn_sum(tail(ps), al_wrap((acc + acr_quic__qsent_pn(head(ps)))))

# Order-sensitive digest of queued MAX_DATA frames: the sum of (position + 1) * limit.
# local
def acr_quic__pending_digest(fs: list[AcrQuic__QFrame], i: int, acc: int) -> int:
    if (fs is None):
        return acc
    else:
        return acr_quic__pending_digest(tail(fs), al_wrap((i + 1)), (lambda __xar_m: (
            (lambda v: al_wrap((acc + al_wrap((al_wrap((i + 1)) * v)))))(__xar_m.limit)
            if isinstance(__xar_m, AcrQuic__FMaxData)
            else acc
        ))(head(fs)))

# Run k PTO expiries.
# local
def acr_quic__debug_ptos(c: AcrQuic__QConn, k: int) -> AcrQuic__QConn:
    if (k <= 0):
        return c
    else:
        return acr_quic__debug_ptos(acr_quic__on_pto(c), al_wrap((k - 1)))

# Test hook: an established connection with application keys whose application space has packets 0,
# step, 2*step, ... below n in flight (see debug-sent; the next packet number is n) processes frames as
# the payload of one packet at time now, then runs ptos PTO expiries. Reports (err-code in-flight
# bytes-in-flight largest-acked cwnd lost queued-frames pn-sum loss-deadline pto-deadline queued-digest)
# of that space, pn-sum being the sum of the packet numbers still in flight.
def acr_quic__quic_debug_acks(cfg: AcrQuic__QuicConfig, n: int, step: int, fs: list[AcrQuic__QFrame], now: int, ptos: int) -> list[int]:
    k = acr_quic__quic_derive_keys(sha256("acr_quic debug acks"))
    c0 = acr_quic__install_keys(acr_quic__qconn_with_state(
        acr_quic__new_conn(None, -1, "", 0, "peerscid", "ourscid1", "origdcid", cfg, sha256("acr_quic debug"), 0, None),
        1
    ), 2, k, k)
    sp = acr_quic__cspace(c0, 2)
    sent = acr_quic__debug_sent(0, n, acr_quic__imax(step, 1), AcrQuic__SnTip())
    c1 = acr_quic__qconn_with_cc(
        acr_quic__cset(c0, 2, acr_quic__qspace_with_next_pn(acr_quic__qspace_with_sent(sp, sent), n)),
        acr_quic__qcong_with_bif(
            acr_quic__qconn_cc(c0),
            acr_quic__sent_bytes(acr_quic__sn_all(sent, None), 0)
        )
    )
    c = acr_quic__debug_ptos(acr_quic__frames_loop(c1, 2, fs, now), ptos)
    sp2 = acr_quic__cspace(c, 2)
    left = acr_quic__sn_all(acr_quic__qspace_sent(sp2), None)
    return [
        acr_quic__qconn_err_code(c),
        al_len(left),
        acr_quic__qcong_bif(acr_quic__qconn_cc(c)),
        acr_quic__qspace_largest_acked(sp2),
        acr_quic__qcong_cwnd(acr_quic__qconn_cc(c)),
        acr_quic__qcnt_lost(acr_quic__qconn_cnt(c)),
        al_len(acr_quic__qspace_pending(sp2)),
        acr_quic__pn_sum(left, 0),
        acr_quic__loss_deadline(c, 2),
        acr_quic__pto_deadline(c, 2),
        acr_quic__pending_digest(acr_quic__qspace_pending(sp2), 0, 0)
    ]

# ACK frame for the received ranges of a space.
# local
def acr_quic__make_ack(sp: AcrQuic__QSpace) -> AcrQuic__QFrame:
    return AcrQuic__FAck(0, acr_quic__take_ranges(acr_quic__qspace_rx_ranges(sp), 16, None))

# Take queued frames in order while they fit in room bytes; returns (taken-reversed . rest).
# local
def acr_quic__take_pending(fs: list[AcrQuic__QFrame], room: int, acc: list[AcrQuic__QFrame]) -> tuple[list[AcrQuic__QFrame], list[AcrQuic__QFrame]]:
    if (fs is None):
        return cons(acc, None)
    else:
        n = al_len(acr_quic__quic_encode_frame(head(fs)))
        if (n > room):
            return cons(acc, fs)
        else:
            return acr_quic__take_pending(tail(fs), al_wrap((room - n)), cons(head(fs), acc))

# Fill room bytes with STREAM frames round-robin across streams, honouring stream and connection
# credit; flow-blocked streams leave the queue until a MAX_DATA or MAX_STREAM_DATA arrives.
# local
def acr_quic__fill_streams(c: AcrQuic__QConn, room: int, acc: list[AcrQuic__QFrame], tries: int) -> tuple[AcrQuic__QConn, list[AcrQuic__QFrame]]:
    q = acr_quic__qconn_sendq(c)
    if ((q is None) or (room < 48) or (tries > 64)):
        return cons(c, acc)
    else:
        sid = head(q)
        rest = tail(q)
        if (not (sid in acr_quic__qconn_streams(c))):
            return acr_quic__fill_streams(acr_quic__qconn_with_sendq(c, rest), room, acc, tries)
        else:
            st = acr_quic__qconn_streams(c).get(sid)
            fl = acr_quic__qconn_flow(c)
            buf = acr_quic__qstream_tx_buf(st)
            blen = al_len(buf)
            off = acr_quic__qstream_tx_off(st)
            hdr = al_wrap((3 + al_wrap((acr_quic__quic_vlq_len(sid) + acr_quic__quic_vlq_len(off)))))
            credit = acr_quic__imin(al_wrap((acr_quic__qstream_tx_max(st) - off)), al_wrap((acr_quic__qflow_peer_max_data(fl) - acr_quic__qflow_tx_data(fl))))
            n = acr_quic__imax(0, acr_quic__imin(acr_quic__imin(blen, credit), acr_quic__imin(1000, al_wrap((room - hdr)))))
            fin_now = (
                (al_bool((not al_truthy(acr_quic__qstream_tx_fin_sent(st)))) and al_bool(al_num_eq(n, blen)))
                if al_truthy(acr_quic__qstream_tx_fin(st))
                else None
            )
            if (al_truthy(acr_quic__qstream_tx_reset(st)) or (al_num_eq(n, 0) and (not al_truthy(fin_now)))):
                return acr_quic__fill_streams(acr_quic__qconn_with_sendq(c, rest), room, acc, al_wrap((tries + 1)))
            else:
                st2 = acr_quic__qstream_with_tx_fin_sent(
                    acr_quic__qstream_with_tx_off(
                        acr_quic__qstream_with_tx_buf(st, al_sub(buf, n, blen)),
                        al_wrap((off + n))
                    ),
                    al_or(acr_quic__qstream_tx_fin_sent(st), lambda: fin_now)
                )
                more = acr_quic__stream_sendable(st2)
                c1 = acr_quic__qconn_with_flow(
                    acr_quic__qconn_with_sendq(
                        acr_quic__put_stream(c, st2),
                        (append(rest, [sid]) if al_truthy(more) else rest)
                    ),
                    acr_quic__qflow_with_tx_data(fl, al_wrap((acr_quic__qflow_tx_data(fl) + n)))
                )
                c2 = (acr_quic__maybe_gc(c1, sid) if al_truthy(fin_now) else c1)
                return acr_quic__fill_streams(c2, al_wrap((room - al_wrap((hdr + n)))), cons(AcrQuic__FStream(sid, off, al_sub(buf, 0, n), fin_now), acc), tries)

# Choose the frames of the next packet in space i: ACK first, then queued frames, then stream data,
# with ack-eliciting content limited by the congestion window unless PTO probes are owed.
# local
def acr_quic__next_packet(c: AcrQuic__QConn, i: int) -> tuple[AcrQuic__QConn, list[AcrQuic__QFrame]]:
    sp = acr_quic__cspace(c, i)
    cc = acr_quic__qconn_cc(c)
    ack = ([acr_quic__make_ack(sp)] if al_truthy(acr_quic__qspace_ack_pending(sp)) else None)
    room = al_wrap(((1140 if al_num_eq(i, 2) else 1080) - (0 if (ack is None) else al_len(acr_quic__quic_encode_frame(head(ack))))))
    can = (
        al_bool((acr_quic__qcong_probes(cc) > 0)) or
        al_bool((al_wrap((acr_quic__qcong_bif(cc) + 1200)) <= acr_quic__qcong_cwnd(cc)))
    )
    sp1 = acr_quic__qspace_with_ack_pending(sp, None)
    if (not al_truthy(can)):
        return cons(acr_quic__cset(c, i, sp1), ack)
    else:
        tp = acr_quic__take_pending(acr_quic__qspace_pending(sp1), room, None)
        taken = head(tp)
        used = al_len(acr_quic__quic_encode_frames(taken))
        c0 = acr_quic__cset(c, i, acr_quic__qspace_with_pending(sp1, tail(tp)))
        c1 = acr_quic__qconn_with_path_resps(
            c0,
            acr_quic__imax(0, al_wrap((acr_quic__qconn_path_resps(c0) - acr_quic__count_path_resps(taken, 0))))
        )
        if (al_num_eq(i, 2) and al_num_eq(acr_quic__qconn_state(c), 1)):
            fr = acr_quic__fill_streams(c1, al_wrap((room - used)), None, 0)
            return cons(head(fr), append(ack, reverse(taken), reverse(tail(fr))))
        else:
            return cons(c1, append(ack, reverse(taken)))

# Protect frames as the next packet of space i and transmit it (unless simulated loss drops it).
# local
# !caps: !io
def acr_quic__send_packet(c: AcrQuic__QConn, i: int, fs: list[AcrQuic__QFrame], now: int) -> AcrQuic__QConn:
    sp = acr_quic__cspace(c, i)
    pn = acr_quic__qspace_next_pn(sp)
    la = acr_quic__qspace_largest_acked(sp)
    elic = acr_quic__frames_eliciting(fs)
    raw = acr_quic__quic_encode_frames(fs)
    payload = (acr_quic__pad_min(raw, 1162) if al_num_eq(i, 0) else raw)
    pkt = (
        acr_quic__quic_protect_short(acr_quic__qconn_dcid(c), pn, la, payload, acr_quic__qspace_tx(sp))
        if al_num_eq(i, 2)
        else acr_quic__quic_protect_long((0 if al_num_eq(i, 0) else 2), acr_quic__qconn_dcid(c), acr_quic__qconn_scid(c), "", pn, la, payload, acr_quic__qspace_tx(sp))
    )
    cnt = acr_quic__qconn_cnt(c)
    app = (elic if al_num_eq(i, 2) else None)
    every = acr_quic__quicconfig_drop_every(acr_quic__qconn_cfg(c))
    drop = (
        (
            al_bool((every > 0)) and
            al_bool(al_num_eq((acr_quic__qcnt_app_elic(cnt) % every), al_wrap((every - 1))))
        )
        if al_truthy(app)
        else None
    )
    _s = (
        None
        if al_truthy(drop)
        else acr_net.acr_udp_send_to_opt(
            acr_quic__qconn_fd(c),
            acr_quic__qconn_ip(c),
            acr_quic__qconn_port(c),
            pkt,
            0
        )
    )
    cc = acr_quic__qconn_cc(c)
    sp2 = acr_quic__qspace_with_next_pn(
        (
            acr_quic__qspace_with_sent(
                sp,
                acr_quic__sn_put(acr_quic__qspace_sent(sp), acr_quic__make_qsent(pn, now, al_len(pkt), fs))
            )
            if al_truthy(elic)
            else sp
        ),
        al_wrap((pn + 1))
    )
    cc2 = (
        acr_quic__qcong_with_probes(
            acr_quic__qcong_with_bif(cc, al_wrap((acr_quic__qcong_bif(cc) + al_len(pkt)))),
            acr_quic__imax(0, al_wrap((acr_quic__qcong_probes(cc) - 1)))
        )
        if al_truthy(elic)
        else cc
    )
    cnt2 = acr_quic__qcnt_with_dropped(
        acr_quic__qcnt_with_app_elic(
            acr_quic__qcnt_with_sent(cnt, al_wrap((acr_quic__qcnt_sent(cnt) + 1))),
            al_wrap((acr_quic__qcnt_app_elic(cnt) + (1 if al_truthy(app) else 0)))
        ),
        al_wrap((acr_quic__qcnt_dropped(cnt) + (1 if al_truthy(drop) else 0)))
    )
    return acr_quic__add_tx(acr_quic__qconn_with_cnt(acr_quic__qconn_with_cc(acr_quic__cset(c, i, sp2), cc2), cnt2), al_len(pkt))

# Largest protected packet the send path builds (padded Initial with a 20-byte DCID), used to keep
# the anti-amplification check conservative.
# local
def acr_quic__max_pkt() -> int:
    return 1300

# Send packets in space i until nothing remains, the congestion window is full or the
# anti-amplification budget could be exceeded by one more packet.
# local
# !caps: !io
def acr_quic__flush_space(c: AcrQuic__QConn, i: int, now: int, n: int) -> AcrQuic__QConn:
    if ((n >= 256) or
        (not al_truthy(acr_quic__keys_ok(acr_quic__qspace_tx(acr_quic__cspace(c, i))))) or
        (not al_truthy(acr_quic__amp_ok(c, acr_quic__max_pkt())))):
        return c
    else:
        r = acr_quic__next_packet(c, i)
        fs = tail(r)
        if (fs is None):
            return head(r)
        else:
            return acr_quic__flush_space(acr_quic__send_packet(head(r), i, fs, now), i, now, al_wrap((n + 1)))

# Discard the spaces flagged by the handshake once their final ACKs went out.
# local
def acr_quic__apply_discards(c: AcrQuic__QConn) -> AcrQuic__QConn:
    d = acr_quic__qconn_discard(c)
    c1 = (acr_quic__discard_space(c, 0) if al_num_eq((d & 1), 1) else c)
    c2 = (acr_quic__discard_space(c1, 1) if al_num_eq((d & 2), 2) else c1)
    return acr_quic__qconn_with_discard(c2, 0)

# Transmit everything that is ready in all spaces; closing connections only repeat their close.
# local
# !caps: !io
def acr_quic__flush(c: AcrQuic__QConn, now: int) -> AcrQuic__QConn:
    if al_num_eq(acr_quic__qconn_state(c), 3):
        return c
    elif al_num_eq(acr_quic__qconn_state(c), 2):
        if (not al_truthy(acr_quic__qconn_close_due(c))):
            return c
        elif (not al_truthy(acr_quic__amp_ok(c, al_len(acr_quic__qconn_close_dgram(c))))):
            return acr_quic__qconn_with_close_due(c, None)
        else:
            acr_net.acr_udp_send_to_opt(
                acr_quic__qconn_fd(c),
                acr_quic__qconn_ip(c),
                acr_quic__qconn_port(c),
                acr_quic__qconn_close_dgram(c),
                0
            )
            return acr_quic__add_tx(acr_quic__qconn_with_close_resends(
                acr_quic__qconn_with_close_due(c, None),
                al_wrap((acr_quic__qconn_close_resends(c) + 1))
            ), al_len(acr_quic__qconn_close_dgram(c)))
    else:
        return acr_quic__apply_discards(acr_quic__flush_space(acr_quic__flush_space(acr_quic__flush_space(c, 0, now, 0), 1, now, 0), 2, now, 0))

# Highest space with send keys, preferring 1-RTT for application closes.
# local
def acr_quic__close_space(c: AcrQuic__QConn) -> int:
    if al_truthy(acr_quic__keys_ok(acr_quic__qspace_tx(acr_quic__qconn_sp2(c)))):
        if al_num_eq(acr_quic__qconn_state(c), 1):
            return 2
        elif al_truthy(acr_quic__keys_ok(acr_quic__qspace_tx(acr_quic__qconn_sp1(c)))):
            return 1
        else:
            return 2
    elif al_truthy(acr_quic__keys_ok(acr_quic__qspace_tx(acr_quic__qconn_sp1(c)))):
        return 1
    elif al_truthy(acr_quic__keys_ok(acr_quic__qspace_tx(acr_quic__qconn_sp0(c)))):
        return 0
    else:
        return -1

# Send CONNECTION_CLOSE immediately and enter the closing state; application errors are sent as
# APPLICATION_ERROR (0x0c) outside 1-RTT (RFC 9000 Section 10.2.3).
# local
# !caps: !io
def acr_quic__local_close(c: AcrQuic__QConn, app: bool, code: int, reason: str, now: int) -> AcrQuic__QConn:
    i = acr_quic__close_space(c)
    f = (
        AcrQuic__FConnClose(True, code, 0, reason)
        if (al_truthy(app) and al_num_eq(i, 2))
        else AcrQuic__FConnClose(None, (12 if al_truthy(app) else code), 0, reason)
    )
    sp = (acr_quic__cspace(c, 0) if (i < 0) else acr_quic__cspace(c, i))
    pn = acr_quic__qspace_next_pn(sp)
    la = acr_quic__qspace_largest_acked(sp)
    payload = (
        acr_quic__pad_min(acr_quic__quic_encode_frame(f), 1162)
        if al_num_eq(i, 0)
        else acr_quic__quic_encode_frame(f)
    )
    pkt = ("" if (i < 0) else (acr_quic__quic_protect_short(acr_quic__qconn_dcid(c), pn, la, payload, acr_quic__qspace_tx(sp)) if al_num_eq(i, 2) else acr_quic__quic_protect_long((0 if al_num_eq(i, 0) else 2), acr_quic__qconn_dcid(c), acr_quic__qconn_scid(c), "", pn, la, payload, acr_quic__qspace_tx(sp))))
    sendable = (acr_quic__amp_ok(c, al_len(pkt)) if (al_len(pkt) > 0) else None)
    _s = (
        acr_net.acr_udp_send_to_opt(
            acr_quic__qconn_fd(c),
            acr_quic__qconn_ip(c),
            acr_quic__qconn_port(c),
            pkt,
            0
        )
        if al_truthy(sendable)
        else None
    )
    return acr_quic__add_tx(acr_quic__qconn_with_local_code(
        acr_quic__qconn_with_close_dgram(acr_quic__qconn_with_state(c, 2), pkt),
        code
    ), (al_len(pkt) if al_truthy(sendable) else 0))

# Result of a read attempt: status 0 nothing yet, 1 data/FIN delivered, 2 error.
@dataclass(frozen=True)
class AcrQuic__RdRes:
    c: AcrQuic__QConn
    status: int
    data: str
    fin: bool

# Receive limit consumed + w, capped at the varint ceiling 2^60-1 instead of wrapping past it.
# local
def acr_quic__window_end(consumed: int, w: int) -> int:
    if (w > al_wrap((acr_quic__vlq_ceiling() - consumed))):
        return acr_quic__vlq_ceiling()
    else:
        return al_wrap((consumed + w))

# Raise the stream and connection receive windows after the application consumed n bytes; a window already at the
# varint ceiling stays there without queueing another MAX_STREAM_DATA or MAX_DATA frame.
# local
def acr_quic__consume_credit(c: AcrQuic__QConn, st: AcrQuic__QStream, n: int) -> AcrQuic__QConn:
    w = acr_quic__quicconfig_max_stream_data(acr_quic__qconn_cfg(c))
    cw = acr_quic__quicconfig_max_data(acr_quic__qconn_cfg(c))
    read = al_wrap((acr_quic__qstream_rx_read(st) + n))
    smax = acr_quic__window_end(read, w)
    bump = (
        al_bool((acr_quic__qstream_rx_fin(st) < 0)) and
        (
            al_bool((al_wrap((acr_quic__qstream_rx_max(st) - read)) < acr_quic__imax(1, al_wrap((w // 2))))) and
            al_bool((smax > acr_quic__qstream_rx_max(st)))
        )
    )
    st2 = acr_quic__qstream_with_rx_max(
        acr_quic__qstream_with_rx_read(st, read),
        (smax if al_truthy(bump) else acr_quic__qstream_rx_max(st))
    )
    c1 = (
        acr_quic__queue_frame(acr_quic__put_stream(c, st2), 2, AcrQuic__FMaxStreamData(acr_quic__qstream_id(st), smax))
        if al_truthy(bump)
        else acr_quic__put_stream(c, st2)
    )
    fl = acr_quic__qconn_flow(c1)
    tot = al_wrap((acr_quic__qflow_rx_read(fl) + n))
    cmax = acr_quic__window_end(tot, cw)
    cbump = (
        al_bool((al_wrap((acr_quic__qflow_rx_max_data(fl) - tot)) < acr_quic__imax(1, al_wrap((cw // 2))))) and
        al_bool((cmax > acr_quic__qflow_rx_max_data(fl)))
    )
    fl2 = acr_quic__qflow_with_rx_max_data(
        acr_quic__qflow_with_rx_read(fl, tot),
        (cmax if al_truthy(cbump) else acr_quic__qflow_rx_max_data(fl))
    )
    if al_truthy(cbump):
        return acr_quic__queue_frame(acr_quic__qconn_with_flow(c1, fl2), 2, AcrQuic__FMaxData(cmax))
    else:
        return acr_quic__qconn_with_flow(c1, fl2)

# Deliver everything readable on stream sid.
# local
def acr_quic__read_ready(c: AcrQuic__QConn, sid: int) -> AcrQuic__RdRes:
    if (not (sid in acr_quic__qconn_streams(c))):
        return acr_quic__make_rdres(c, 2, "", None)
    else:
        st = acr_quic__qconn_streams(c).get(sid)
        fin = (
            al_bool((acr_quic__qstream_rx_fin(st) >= 0)) and
            al_bool(al_num_eq(acr_quic__qstream_rx_off(st), acr_quic__qstream_rx_fin(st)))
        )
        if (acr_quic__qstream_rx_reset(st) >= 0):
            return acr_quic__make_rdres(c, 2, "", None)
        elif (acr_quic__qstream_rx_ready_len(st) > 0):
            n = acr_quic__qstream_rx_ready_len(st)
            data = bytes_concat(reverse(acr_quic__qstream_rx_ready(st)))
            st2 = acr_quic__qstream_with_fin_delivered(
                acr_quic__qstream_with_rx_ready_len(acr_quic__qstream_with_rx_ready(st, None), 0),
                fin
            )
            c1 = acr_quic__consume_credit(c, st2, n)
            return acr_quic__make_rdres((acr_quic__maybe_gc(c1, sid) if al_truthy(fin) else c1), 1, data, fin)
        elif al_truthy(fin):
            return acr_quic__make_rdres(
                acr_quic__maybe_gc(acr_quic__put_stream(c, acr_quic__qstream_with_fin_delivered(st, True)), sid),
                1,
                "",
                True
            )
        elif (acr_quic__qconn_state(c) >= 2):
            return acr_quic__make_rdres(c, 2, "", None)
        elif (al_truthy(acr_quic__local_sid(c, sid)) and al_truthy(acr_quic__uni_sid(sid))):
            return acr_quic__make_rdres(c, 2, "", None)
        else:
            return acr_quic__make_rdres(c, 0, "", None)

# Answer or keep pending stream reads.
# local
# !caps: !actors
def acr_quic__service_reads(c: AcrQuic__QConn, ps: list[AcrQuic__QPend], keep: list[AcrQuic__QPend], now: int) -> AcrQuic__QConn:
    if (ps is None):
        return acr_quic__qconn_with_reads(c, reverse(keep))
    else:
        p = head(ps)
        r = acr_quic__read_ready(c, acr_quic__qpend_sid(p))
        st = acr_quic__rdres_status(r)
        if al_num_eq(st, 1):
            send(
                acr_quic__qpend_reply(p),
                AcrQuic__QRData(acr_quic__qpend_tag(p), acr_quic__rdres_data(r), acr_quic__rdres_fin(r), True)
            )
            return acr_quic__service_reads(acr_quic__rdres_c(r), tail(ps), keep, now)
        elif al_num_eq(st, 2):
            send(acr_quic__qpend_reply(p), AcrQuic__QRData(acr_quic__qpend_tag(p), "", None, None))
            return acr_quic__service_reads(acr_quic__rdres_c(r), tail(ps), keep, now)
        elif (acr_quic__qpend_deadline(p) <= now):
            send(acr_quic__qpend_reply(p), AcrQuic__QRData(acr_quic__qpend_tag(p), "", None, True))
            return acr_quic__service_reads(acr_quic__rdres_c(r), tail(ps), keep, now)
        else:
            return acr_quic__service_reads(acr_quic__rdres_c(r), tail(ps), cons(p, keep), now)

# Hand newly opened peer streams to waiting accept-stream calls.
# local
# !caps: !actors
def acr_quic__service_accepts(c: AcrQuic__QConn, ps: list[AcrQuic__QPend], keep: list[AcrQuic__QPend], now: int) -> AcrQuic__QConn:
    if (ps is None):
        return acr_quic__qconn_with_accepts(c, reverse(keep))
    else:
        p = head(ps)
        ns = acr_quic__qconn_new_streams(c)
        if (not (ns is None)):
            send(acr_quic__qpend_reply(p), AcrQuic__QRInt(acr_quic__qpend_tag(p), head(ns)))
            return acr_quic__service_accepts(acr_quic__qconn_with_new_streams(c, tail(ns)), tail(ps), keep, now)
        elif ((acr_quic__qconn_state(c) >= 2) or (acr_quic__qpend_deadline(p) <= now)):
            send(acr_quic__qpend_reply(p), AcrQuic__QRInt(acr_quic__qpend_tag(p), -1))
            return acr_quic__service_accepts(c, tail(ps), keep, now)
        else:
            return acr_quic__service_accepts(c, tail(ps), cons(p, keep), now)

# Answer handshake completion waiters.
# local
# !caps: !actors
def acr_quic__service_readys(c: AcrQuic__QConn, ps: list[AcrQuic__QPend], keep: list[AcrQuic__QPend], now: int) -> AcrQuic__QConn:
    if (ps is None):
        return acr_quic__qconn_with_readys(c, reverse(keep))
    else:
        p = head(ps)
        if al_num_eq(acr_quic__qconn_state(c), 1):
            send(acr_quic__qpend_reply(p), AcrQuic__QRBool(acr_quic__qpend_tag(p), True))
            return acr_quic__service_readys(c, tail(ps), keep, now)
        elif ((acr_quic__qconn_state(c) >= 2) or (acr_quic__qpend_deadline(p) <= now)):
            send(acr_quic__qpend_reply(p), AcrQuic__QRBool(acr_quic__qpend_tag(p), None))
            return acr_quic__service_readys(c, tail(ps), keep, now)
        else:
            return acr_quic__service_readys(c, tail(ps), cons(p, keep), now)

# Answer every kind of pending call.
# local
# !caps: !actors
def acr_quic__service(c: AcrQuic__QConn, now: int) -> AcrQuic__QConn:
    c1 = acr_quic__service_reads(c, acr_quic__qconn_reads(c), None, now)
    c2 = acr_quic__service_accepts(c1, acr_quic__qconn_accepts(c1), None, now)
    return acr_quic__service_readys(c2, acr_quic__qconn_readys(c2), None, now)

# True when every byte queued on every stream was sent and acknowledged.
# local
def acr_quic__all_acked(c: AcrQuic__QConn) -> bool:
    return (
        al_bool((acr_quic__qconn_sendq(c) is None)) and
        (
            al_bool((acr_quic__qspace_pending(acr_quic__qconn_sp2(c)) is None)) and
            al_bool(al_num_eq(acr_quic__sn_count(acr_quic__qspace_sent(acr_quic__qconn_sp2(c))), 0))
        )
    )

# Number of open streams.
# local
def acr_quic__stream_count(c: AcrQuic__QConn) -> int:
    return al_len(map_keys(acr_quic__qconn_streams(c)))

# Snapshot connection statistics.
# local
def acr_quic__stats_of(c: AcrQuic__QConn) -> AcrQuic__QuicStats:
    cc = acr_quic__qconn_cc(c)
    cnt = acr_quic__qconn_cnt(c)
    return acr_quic__make_quicstats(
        acr_quic__qconn_state(c),
        acr_quic__qcong_cwnd(cc),
        acr_quic__imin(acr_quic__qcong_ssthresh(cc), 1000000000),
        acr_quic__qcong_bif(cc),
        acr_quic__qcnt_sent(cnt),
        acr_quic__qcnt_recv(cnt),
        acr_quic__qcnt_lost(cnt),
        acr_quic__qcnt_retx(cnt),
        acr_quic__qcnt_dropped(cnt),
        al_wrap((acr_quic__qcong_srtt(cc) // 1000)),
        acr_quic__qconn_peer_code(c),
        acr_quic__qconn_local_code(c),
        acr_quic__stream_count(c)
    )

# Open a local stream if the peer's stream limit allows; returns (conn . sid or -1).
# local
def acr_quic__api_open(c: AcrQuic__QConn, bidi: bool) -> tuple[AcrQuic__QConn, int]:
    fl = acr_quic__qconn_flow(c)
    n = (acr_quic__qflow_next_bidi(fl) if al_truthy(bidi) else acr_quic__qflow_next_uni(fl))
    lim = (acr_quic__qflow_peer_max_bidi(fl) if al_truthy(bidi) else acr_quic__qflow_peer_max_uni(fl))
    sid = al_wrap((al_wrap((n * 4)) + al_wrap(((0 if al_truthy(acr_quic__qconn_client(c)) else 1) + (0 if al_truthy(bidi) else 2)))))
    if ((not al_num_eq(acr_quic__qconn_state(c), 1)) or (n >= lim)):
        return cons(c, -1)
    else:
        st = acr_quic__new_stream(sid, (acr_quic__qflow_peer_sd_br(fl) if al_truthy(bidi) else acr_quic__qflow_peer_sd_uni(fl)), (acr_quic__quicconfig_max_stream_data(acr_quic__qconn_cfg(c)) if al_truthy(bidi) else 0))
        return cons(
            acr_quic__qconn_with_flow(
                acr_quic__put_stream(c, st),
                (
                    acr_quic__qflow_with_next_bidi(fl, al_wrap((n + 1)))
                    if al_truthy(bidi)
                    else acr_quic__qflow_with_next_uni(fl, al_wrap((n + 1)))
                )
            ),
            sid
        )

# Buffer application data (and FIN) on a stream we may send on.
# local
def acr_quic__api_send(c: AcrQuic__QConn, sid: int, data: str, fin: bool) -> tuple[AcrQuic__QConn, bool]:
    if ((not (sid in acr_quic__qconn_streams(c))) or (not al_num_eq(acr_quic__qconn_state(c), 1))):
        return cons(c, None)
    else:
        st = acr_quic__qconn_streams(c).get(sid)
        if (al_truthy(acr_quic__qstream_tx_fin(st)) or
            al_truthy(acr_quic__qstream_tx_reset(st)) or
            (al_truthy(acr_quic__uni_sid(sid)) and (not al_truthy(acr_quic__local_sid(c, sid))))):
            return cons(c, None)
        else:
            return cons(
                acr_quic__enqueue_send(acr_quic__put_stream(c, acr_quic__qstream_with_tx_fin(
                    acr_quic__qstream_with_tx_buf(st, (acr_quic__qstream_tx_buf(st) + data)),
                    fin
                )), sid),
                True
            )

# Absolute deadline tmo milliseconds after now.
# local
def acr_quic__deadline_after(now: int, tmo: int) -> int:
    return al_wrap((now + al_wrap((acr_quic__imax(0, tmo) * 1000000))))

# Earliest pending-call deadline.
# local
def acr_quic__pend_deadline(ps: list[AcrQuic__QPend], best: int) -> int:
    if (ps is None):
        return best
    else:
        return acr_quic__pend_deadline(tail(ps), acr_quic__dl_min(best, acr_quic__qpend_deadline(head(ps))))

# Next timer deadline: loss, PTO, call deadlines, idle and handshake timeouts, close drain and linger.
# local
def acr_quic__next_deadline(c: AcrQuic__QConn) -> int:
    calls = acr_quic__pend_deadline(acr_quic__qconn_reads(c), acr_quic__pend_deadline(acr_quic__qconn_accepts(c), acr_quic__pend_deadline(acr_quic__qconn_readys(c), -1)))
    cr = acr_quic__qconn_close_req(c)
    crd = (-1 if (cr is None) else acr_quic__qpend_deadline(cr))
    if (acr_quic__qconn_state(c) >= 2):
        return acr_quic__dl_min(calls, acr_quic__qconn_linger(c))
    else:
        return acr_quic__dl_min(acr_quic__dl_min(calls, crd), acr_quic__dl_min((
            -1
            if (al_truthy(acr_quic__qconn_client(c)) or (not al_num_eq(acr_quic__qconn_state(c), 0)))
            else al_wrap((acr_quic__qconn_born(c) + acr_quic__hs_timeout_ns(c)))
        ), acr_quic__dl_min(al_wrap((acr_quic__qconn_last_rx(c) + al_wrap((acr_quic__quicconfig_idle_ms(acr_quic__qconn_cfg(c)) * 1000000)))), acr_quic__dl_min(acr_quic__pto_any(c), acr_quic__dl_min(acr_quic__loss_deadline(c, 0), acr_quic__dl_min(acr_quic__loss_deadline(c, 1), acr_quic__loss_deadline(c, 2)))))))

# Timer expiry: time-threshold losses, PTO probes, idle timeout and the server handshake timeout.
# local
def acr_quic__on_timer(c: AcrQuic__QConn, now: int) -> AcrQuic__QConn:
    if (acr_quic__qconn_state(c) >= 2):
        return c
    else:
        c1 = acr_quic__detect_loss(acr_quic__detect_loss(acr_quic__detect_loss(c, 0, now), 1, now), 2, now)
        pto = acr_quic__pto_any(c1)
        c2 = (acr_quic__on_pto(c1) if ((pto >= 0) and (pto <= now)) else c1)
        if ((al_wrap((now - acr_quic__qconn_last_rx(c2))) >= al_wrap((acr_quic__quicconfig_idle_ms(acr_quic__qconn_cfg(c2)) * 1000000))) or
            ((not al_truthy(acr_quic__qconn_client(c2))) and
                al_num_eq(acr_quic__qconn_state(c2), 0) and
                (al_wrap((now - acr_quic__qconn_born(c2))) >= acr_quic__hs_timeout_ns(c2)))):
            return acr_quic__qconn_with_state(c2, 3)
        else:
            return c2

# Fail pending reads that can no longer complete and close requests once the connection closed.
# local
# !caps: !actors
def acr_quic__finish_close_req(c: AcrQuic__QConn) -> AcrQuic__QConn:
    cr = acr_quic__qconn_close_req(c)
    if (cr is None):
        return c
    else:
        send(acr_quic__qpend_reply(cr), AcrQuic__QRBool(acr_quic__qpend_tag(cr), True))
        return acr_quic__qconn_with_close_req(c, None)

# Apply fatal errors and graceful close requests, notify the endpoint and set the linger deadline
# (1 s for server connections sharing the listener socket, 3 s for clients owning their socket).
# local
# !caps: (!io !actors)
def acr_quic__check_close(c: AcrQuic__QConn, now: int) -> AcrQuic__QConn:
    cr = acr_quic__qconn_close_req(c)
    c1 = (acr_quic__local_close(c, None, acr_quic__qconn_err_code(c), acr_quic__qconn_err_reason(c), now) if ((acr_quic__qconn_err_code(c) >= 0) and (acr_quic__qconn_state(c) < 2)) else (acr_quic__local_close(c, True, acr_quic__qconn_close_code(c), acr_quic__qconn_close_reason(c), now) if ((not (cr is None)) and
        (acr_quic__qconn_state(c) < 2) and
        (al_num_eq(acr_quic__qconn_state(c), 0) or
            al_truthy(acr_quic__all_acked(c)) or
            (acr_quic__qpend_deadline(cr) <= now))) else c))
    done = al_bool((acr_quic__qconn_state(c1) >= 2))
    c2 = (acr_quic__finish_close_req(c1) if al_truthy(done) else c1)
    ep = acr_quic__qconn_endpoint(c2)
    if (al_truthy(done) and al_num_eq(acr_quic__qconn_linger(c2), 0)):
        if (ep is None):
            None
        else:
            send(
                ep,
                AcrQuic__QConnDown(
                    (
                        [acr_quic__qconn_odcid(c2)]
                        if al_num_eq(acr_quic__qconn_state(c2), 2)
                        else [acr_quic__qconn_scid(c2), acr_quic__qconn_odcid(c2)]
                    )
                )
            )
        return acr_quic__qconn_with_linger(
            c2,
            al_wrap((now + (3000000000 if al_truthy(acr_quic__qconn_client(c2)) else 1000000000)))
        )
    else:
        return c2

# Tell the endpoint a server connection is ready to be accepted (once).
# local
# !caps: !actors
def acr_quic__announce(c: AcrQuic__QConn) -> AcrQuic__QConn:
    ep = acr_quic__qconn_endpoint(c)
    if (al_truthy(acr_quic__qconn_announced(c)) or
        (not al_num_eq(acr_quic__qconn_state(c), 1)) or
        (ep is None)):
        return c
    else:
        send(ep, AcrQuic__QConnUp(self()))
        return acr_quic__qconn_with_announced(c, True)

# Absorb further queued datagrams before flushing so one flush acknowledges a burst.
# local
# !caps: (!io !actors)
def acr_quic__drain_dgrams(c: AcrQuic__QConn, n: int) -> AcrQuic__QConn:
    if (n >= 32):
        return c
    else:
        __xar_msg = recv_timeout(0)  # recv-match
        if __xar_msg is None:
            return c
        else:
            __xar_m = __xar_msg[1]
            match __xar_m:
                case AcrQuic__QDgram(d, ip, port):
                    return acr_quic__drain_dgrams(acr_quic__on_dgram(c, d, ip, port, sys_time_ns()), al_wrap((n + 1)))

# Answer every pending call before the connection actor exits (client sockets are closed by
# client-actor once its reader has stopped).
# local
# !caps: (!io !actors)
def acr_quic__conn_exit(c: AcrQuic__QConn) -> str:
    acr_quic__service(c, al_wrap((sys_time_ns() + 1000000000000000)))
    return sym("closed")

# After any event: close handling, transmission, call servicing, then wait for the next event.
# local
# !caps: (!io !actors)
def acr_quic__conn_step(c: AcrQuic__QConn) -> str:
    now = sys_time_ns()
    c1 = acr_quic__check_close(c, now)
    c2 = acr_quic__announce(acr_quic__flush(c1, now))
    c3 = acr_quic__service(c2, now)
    if ((acr_quic__qconn_state(c3) >= 2) and
        (acr_quic__qconn_linger(c3) > 0) and
        (now >= acr_quic__qconn_linger(c3))):
        return acr_quic__conn_exit(c3)
    else:
        return acr_quic__conn_loop(c3)

# Connection actor event loop (tail-recursive recv-match); now only sizes the wait, and every arm
# reads the clock again after waking so receive times, RTT samples and call deadlines stay live.
# local
# !caps: (!io !actors)
def acr_quic__conn_loop(c: AcrQuic__QConn) -> str:
    now = sys_time_ns()
    dl = acr_quic__next_deadline(c)
    ms = (
        60000
        if (dl < 0)
        else acr_quic__imax(0, acr_quic__imin(60000, al_wrap((al_wrap((al_wrap((dl - now)) + 999999)) // 1000000))))
    )
    __xar_msg = recv_timeout(ms)  # recv-match
    if __xar_msg is None:
        return acr_quic__conn_step(acr_quic__on_timer(c, sys_time_ns()))
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrQuic__QDgram(d, ip, port):
                return acr_quic__conn_step(acr_quic__drain_dgrams(acr_quic__on_dgram(c, d, ip, port, sys_time_ns()), 0))
            case AcrQuic__QOpen(reply, tag, bidi):
                r = acr_quic__api_open(c, bidi)
                send(reply, AcrQuic__QRInt(tag, tail(r)))
                return acr_quic__conn_step(head(r))
            case AcrQuic__QSend(reply, tag, sid, data, fin):
                r = acr_quic__api_send(c, sid, data, fin)
                send(reply, AcrQuic__QRBool(tag, tail(r)))
                return acr_quic__conn_step(head(r))
            case AcrQuic__QRecv(reply, tag, sid, tmo):
                return acr_quic__conn_step(acr_quic__qconn_with_reads(
                    c,
                    append(
                        acr_quic__qconn_reads(c),
                        [acr_quic__make_qpend(reply, tag, sid, acr_quic__deadline_after(sys_time_ns(), tmo))]
                    )
                ))
            case AcrQuic__QReset(reply, tag, sid, code):
                ok = (
                    al_bool(al_num_eq(acr_quic__qconn_state(c), 1)) and
                    (
                        al_bool((sid in acr_quic__qconn_streams(c))) and
                        al_bool((not (al_truthy(acr_quic__uni_sid(sid)) and (not al_truthy(acr_quic__local_sid(c, sid))))))
                    )
                )
                send(reply, AcrQuic__QRBool(tag, ok))
                return acr_quic__conn_step((acr_quic__reset_local(c, sid, code) if al_truthy(ok) else c))
            case AcrQuic__QAcceptStream(reply, tag, tmo):
                return acr_quic__conn_step(acr_quic__qconn_with_accepts(
                    c,
                    append(
                        acr_quic__qconn_accepts(c),
                        [acr_quic__make_qpend(reply, tag, -1, acr_quic__deadline_after(sys_time_ns(), tmo))]
                    )
                ))
            case AcrQuic__QWaitReady(reply, tag, tmo):
                return acr_quic__conn_step(acr_quic__qconn_with_readys(
                    c,
                    append(
                        acr_quic__qconn_readys(c),
                        [acr_quic__make_qpend(reply, tag, -1, acr_quic__deadline_after(sys_time_ns(), tmo))]
                    )
                ))
            case AcrQuic__QClose(reply, tag, code, reason):
                if ((acr_quic__qconn_state(c) >= 2) or (not (acr_quic__qconn_close_req(c) is None))):
                    send(reply, AcrQuic__QRBool(tag, True))
                    return acr_quic__conn_step(c)
                else:
                    return acr_quic__conn_step(acr_quic__qconn_with_close_reason(
                        acr_quic__qconn_with_close_code(
                            acr_quic__qconn_with_close_req(
                                c,
                                acr_quic__make_qpend(reply, tag, -1, acr_quic__deadline_after(sys_time_ns(), 2000))
                            ),
                            code
                        ),
                        reason
                    ))
            case AcrQuic__QInfo(reply, tag):
                send(reply, AcrQuic__QRInfo(tag, acr_quic__stats_of(c)))
                return acr_quic__conn_loop(c)
            case _:
                return acr_quic__conn_loop(c)

# Forward datagrams from the UDP socket to target until the owner exits or kills the reader.
# local
# !caps: (!io !actors)
def acr_quic__reader_loop(fd: int, target: Pid[AcrQuic__QMsg]) -> str:
    r = acr_net.acr_udp_recv_from_opt(fd, 4096, 100)
    if (r is None):
        None
    else:
        send(target, AcrQuic__QDgram(head(r), head(tail(r)), head(tail(tail(r)))))
    __xar_msg = recv_timeout(0)  # recv-match
    if __xar_msg is None:
        return acr_quic__reader_loop(fd, target)
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case [_xa_m0, _, _] if _xa_m0 == sym("down"):
                return sym("owner-down")

# Reader actor entry: monitor the owner so the reader never outlives it.
# local
# !caps: (!io !actors)
def acr_quic__reader_start(fd: int, target: Pid[AcrQuic__QMsg]) -> str:
    monitor(target)
    return acr_quic__reader_loop(fd, target)

# Kill a monitored socket reader and wait for its :DOWN notice, re-sending the kill up to tries
# times (2 s each); true only once the exit is confirmed, so callers close the socket only then.
# local
# !caps: (!io !actors)
def acr_quic__stop_reader(rd: Pid[AcrQuic__QMsg], tries: int) -> bool:
    if (tries <= 0):
        return None
    else:
        sup.exit_actor(rd, sym("kill"))
        __xar_msg = recv_timeout(2000)  # recv-match
        if __xar_msg is None:
            return acr_quic__stop_reader(rd, al_wrap((tries - 1)))
        else:
            __xar_m = __xar_msg[1]
            match __xar_m:
                case [_xa_m0, p, _] if (_xa_m0 == sym("down") and al_equal(p, rd)):
                    return True

# Close fd only after the reader's exit is confirmed; an unconfirmed reader leaks the socket
# rather than risk it reading a reused descriptor.
# local
# !caps: (!io !actors)
def acr_quic__close_after_reader(rd: Pid[AcrQuic__QMsg], fd: int) -> bool:
    if al_truthy(acr_quic__stop_reader(rd, 10)):
        acr_net.acr_udp_close(fd)
        return True
    else:
        return None

# Client connection actor: own the UDP socket and reader, run the connection, then stop the reader
# before closing the socket.
# local
# !caps: (!io !actors)
def acr_quic__client_actor(fd: int, ip: str, port: int, cfg: AcrQuic__QuicConfig, seed: str) -> str:
    me = self()
    rd = spawn((lambda : acr_quic__reader_start(fd, me)), None)
    _m = monitor(rd)
    dcid = al_sub((acr_quic__seed_bytes(seed, "dcid")), 0, 8)
    scid = al_sub((acr_quic__seed_bytes(seed, "scid")), 0, 8)
    c = acr_quic__new_conn(True, fd, ip, port, dcid, scid, dcid, cfg, seed, sys_time_ns(), None)
    r = acr_quic__conn_step(acr_quic__client_start(c))
    acr_quic__close_after_reader(rd, fd)
    return r

# Server connection actor: created by the endpoint for a new client Initial.
# local
# !caps: (!io !actors)
def acr_quic__server_actor(fd: int, ip: str, port: int, peer_scid: str, odcid: str, scid: str, cfg: AcrQuic__QuicConfig, seed: str, ep: Pid[AcrQuic__QMsg]) -> str:
    return acr_quic__conn_loop(acr_quic__new_conn(None, fd, ip, port, peer_scid, scid, odcid, cfg, seed, sys_time_ns(), ep))

# Listener state: socket, routing table DCID -> connection, monitored live server connection actors,
# accept queue and waiters.
@dataclass(frozen=True)
class AcrQuic__QEp:
    fd: int
    port: int
    cfg: AcrQuic__QuicConfig
    conns: dict[str, Pid[AcrQuic__QMsg]]
    live: dict[Pid[AcrQuic__QMsg], int]
    ready: list[Pid[AcrQuic__QMsg]]
    waiters: list[AcrQuic__QPend]
    stopping: AcrQuic__QPend | None
    kills: int

# Most concurrently live server connections per listener.
# local
def acr_quic__max_server_conns() -> int:
    return 512

# True when any frame is a CRYPTO frame.
# local
def acr_quic__has_crypto(fs: list[AcrQuic__QFrame]) -> bool:
    if (fs is None):
        return None
    else:
        match head(fs):
            case AcrQuic__FCrypto(_, _):
                return True
            case _:
                return acr_quic__has_crypto(tail(fs))

# True when a new connection's first packet authenticates under the Initial keys of its DCID and
# carries CRYPTO data; checked before any actor or routing entry exists for the connection.
# local
def acr_quic__initial_ok(d: str, h: AcrQuic__QHdr) -> bool:
    k = acr_quic__quic_derive_keys(head(acr_quic__quic_initial_secrets(acr_quic__qhdr_dcid(h))))
    up = acr_quic__quic_unprotect(d, h, k, -1)
    fs = (None if (up is None) else acr_quic__quic_decode_frames(acr_quic__qpacket_payload(up)))
    return (acr_quic__has_crypto(fs) if (not (fs is None)) else None)

# Destination connection ID of a datagram's first packet, or "".
# local
def acr_quic__dgram_dcid(d: str) -> str:
    if (al_len(d) < 9):
        return ""
    elif al_num_eq((al_at(d, 0) & 128), 0):
        return al_sub(d, 1, 9)
    elif (al_wrap((6 + al_at(d, 5))) > al_len(d)):
        return ""
    else:
        return al_sub(d, 6, al_wrap((6 + al_at(d, 5))))

# Route a datagram to its connection, or create a server connection for a new Initial only after
# the packet authenticated (junk never allocates an actor or a routing entry).
# local
# !caps: (!io !actors !fs-ro)
def acr_quic__ep_route(ep: AcrQuic__QEp, d: str, ip: str, port: int) -> AcrQuic__QEp:
    dcid = acr_quic__dgram_dcid(d)
    conns = acr_quic__qep_conns(ep)
    if (dcid in conns):
        send(conns.get(dcid), AcrQuic__QDgram(d, ip, port))
        return ep
    elif ((not (acr_quic__qep_stopping(ep) is None)) or
        (al_len(d) < 1200) or
        (al_len(acr_quic__qep_live(ep)) >= acr_quic__max_server_conns())):
        return ep
    else:
        h = acr_quic__quic_parse_header(d, 8)
        if ((h is None) or
            (not al_truthy(acr_quic__qhdr_long(h))) or
            (not al_num_eq(acr_quic__qhdr_ptype(h), 0)) or
            (al_len(acr_quic__qhdr_dcid(h)) < 8) or
            (not al_truthy(acr_quic__initial_ok(d, h)))):
            return ep
        else:
            seed = acr_quic__random_seed()
            scid = al_sub((acr_quic__seed_bytes(seed, "scid")), 0, 8)
            me = self()
            fd = acr_quic__qep_fd(ep)
            cfg = acr_quic__qep_cfg(ep)
            pscid = acr_quic__qhdr_scid(h)
            pid = spawn((lambda : acr_quic__server_actor(fd, ip, port, pscid, dcid, scid, cfg, seed, me)), None)
            monitor(pid)
            send(pid, AcrQuic__QDgram(d, ip, port))
            return acr_quic__qep_with_live(
                acr_quic__qep_with_conns(ep, map_put(map_put(conns, dcid, pid), scid, pid)),
                map_put(acr_quic__qep_live(ep), pid, 1)
            )

# Routing keys of the table that point at pid.
# local
def acr_quic__keys_of(conns: dict[str, Pid[AcrQuic__QMsg]], ks: list[str], p: Pid[AcrQuic__QMsg], acc: list[str]) -> list[str]:
    if (ks is None):
        return acc
    elif al_equal(conns.get(head(ks)), p):
        return acr_quic__keys_of(conns, tail(ks), p, cons(head(ks), acc))
    else:
        return acr_quic__keys_of(conns, tail(ks), p, acc)

# Remove a dead server connection pid from the pending accept queue.
# local
def acr_quic__drop_pid(ps: list[Pid[AcrQuic__QMsg]], p: Pid[AcrQuic__QMsg], acc: list[Pid[AcrQuic__QMsg]]) -> list[Pid[AcrQuic__QMsg]]:
    if (ps is None):
        return reverse(acc)
    elif al_equal(head(ps), p):
        return acr_quic__drop_pid(tail(ps), p, acc)
    else:
        return acr_quic__drop_pid(tail(ps), p, cons(head(ps), acc))

# A server connection actor exited: forget it, remove it from the ready queue and drop its routing keys.
# local
def acr_quic__ep_down(ep: AcrQuic__QEp, p: Pid[AcrQuic__QMsg]) -> AcrQuic__QEp:
    conns = acr_quic__qep_conns(ep)
    live = acr_quic__qep_live(ep)
    return acr_quic__qep_with_ready(
        acr_quic__qep_with_live(
            acr_quic__qep_with_conns(
                ep,
                acr_quic__ep_forget(conns, acr_quic__keys_of(conns, map_keys(conns), p, None))
            ),
            (map_del(live, p) if (p in live) else live)
        ),
        acr_quic__drop_pid(acr_quic__qep_ready(ep), p, None)
    )

# Remove routing entries of a closed connection.
# local
def acr_quic__ep_forget(conns: dict[str, Pid[AcrQuic__QMsg]], cids: list[str]) -> dict[str, Pid[AcrQuic__QMsg]]:
    if (cids is None):
        return conns
    else:
        return acr_quic__ep_forget((map_del(conns, head(cids)) if (head(cids) in conns) else conns), tail(cids))

# Match ready connections with accept waiters and expire waiters.
# local
# !caps: !actors
def acr_quic__ep_service(ep: AcrQuic__QEp, ws: list[AcrQuic__QPend], keep: list[AcrQuic__QPend], now: int) -> AcrQuic__QEp:
    if (ws is None):
        return acr_quic__qep_with_waiters(ep, reverse(keep))
    else:
        w = head(ws)
        rd = acr_quic__qep_ready(ep)
        if (not (rd is None)):
            send(acr_quic__qpend_reply(w), AcrQuic__QRConn(acr_quic__qpend_tag(w), head(rd)))
            return acr_quic__ep_service(acr_quic__qep_with_ready(ep, tail(rd)), tail(ws), keep, now)
        elif (acr_quic__qpend_deadline(w) <= now):
            send(acr_quic__qpend_reply(w), AcrQuic__QRConn(acr_quic__qpend_tag(w), None))
            return acr_quic__ep_service(ep, tail(ws), keep, now)
        else:
            return acr_quic__ep_service(ep, tail(ws), cons(w, keep), now)

# Force-kill every still-live server connection actor (their :DOWN notices drain qep-live).
# local
# !caps: !actors
def acr_quic__ep_kill_all(ps: list[Pid[AcrQuic__QMsg]]) -> bool:
    if (ps is None):
        return True
    else:
        sup.exit_actor(head(ps), sym("kill"))
        return acr_quic__ep_kill_all(tail(ps))

# Close every connection still routed by the endpoint.
# local
# !caps: !actors
def acr_quic__ep_close_all(ps: list[Pid[AcrQuic__QMsg]], seen: list[Pid[AcrQuic__QMsg]]) -> bool:
    if (ps is None):
        return True
    elif al_truthy(member(head(ps), seen)):
        return acr_quic__ep_close_all(tail(ps), seen)
    else:
        send(head(ps), AcrQuic__QClose(self(), 0, 0, "listener closed"))
        return acr_quic__ep_close_all(tail(ps), cons(head(ps), seen))

# Endpoint event loop (message arms re-read the clock after waking); after QStop it waits for every server connection actor to exit, force-killing
# lingering ones at each soft deadline (up to 10 rounds of 2 s), and closes the shared socket only
# once every connection actor and the reader confirmed their exit with :DOWN.
# local
# !caps: (!io !actors !fs-ro)
def acr_quic__ep_loop(ep: AcrQuic__QEp, rd: Pid[AcrQuic__QMsg]) -> str:
    now = sys_time_ns()
    st = acr_quic__qep_stopping(ep)
    dl = acr_quic__dl_min(acr_quic__pend_deadline(acr_quic__qep_waiters(ep), -1), (-1 if (st is None) else acr_quic__qpend_deadline(st)))
    ms = (
        60000
        if (dl < 0)
        else acr_quic__imax(0, acr_quic__imin(60000, al_wrap((al_wrap((al_wrap((dl - now)) + 999999)) // 1000000))))
    )
    if ((not (st is None)) and
        (al_num_eq(al_len(acr_quic__qep_live(ep)), 0) or
            ((acr_quic__qpend_deadline(st) <= now) and (acr_quic__qep_kills(ep) >= 10)))):
        clean = (acr_quic__stop_reader(rd, 10) if al_num_eq(al_len(acr_quic__qep_live(ep)), 0) else None)
        if al_truthy(clean):
            acr_net.acr_udp_close(acr_quic__qep_fd(ep))
        acr_quic__ep_service(acr_quic__qep_with_ready(ep, None), acr_quic__qep_waiters(ep), None, al_wrap((now + 1000000000000000)))
        send(acr_quic__qpend_reply(st), AcrQuic__QRBool(acr_quic__qpend_tag(st), clean))
        return sym("stopped")
    elif ((not (st is None)) and (acr_quic__qpend_deadline(st) <= now)):
        acr_quic__ep_kill_all(map_keys(acr_quic__qep_live(ep)))
        return acr_quic__ep_loop(acr_quic__qep_with_kills(
            acr_quic__qep_with_stopping(
                ep,
                acr_quic__make_qpend(
                    acr_quic__qpend_reply(st),
                    acr_quic__qpend_tag(st),
                    -1,
                    acr_quic__deadline_after(now, 2000)
                )
            ),
            al_wrap((acr_quic__qep_kills(ep) + 1))
        ), rd)
    else:
        __xar_msg = recv_timeout(ms)  # recv-match
        if __xar_msg is None:
            return acr_quic__ep_loop(acr_quic__ep_service(ep, acr_quic__qep_waiters(ep), None, sys_time_ns()), rd)
        else:
            __xar_m = __xar_msg[1]
            match __xar_m:
                case AcrQuic__QDgram(d, ip, port):
                    return acr_quic__ep_loop(acr_quic__ep_route(ep, d, ip, port), rd)
                case AcrQuic__QConnUp(p):
                    return acr_quic__ep_loop(acr_quic__ep_service(acr_quic__qep_with_ready(ep, append(acr_quic__qep_ready(ep), [p])), acr_quic__qep_waiters(ep), None, sys_time_ns()), rd)
                case AcrQuic__QConnDown(cids):
                    return acr_quic__ep_loop(acr_quic__qep_with_conns(ep, acr_quic__ep_forget(acr_quic__qep_conns(ep), cids)), rd)
                case [_xa_m0, p, _] if _xa_m0 == sym("down"):
                    return acr_quic__ep_loop(acr_quic__ep_down(ep, p), rd)
                case AcrQuic__QInfo(reply, tag):
                    send(reply, AcrQuic__QRInt(tag, al_len(acr_quic__qep_live(ep))))
                    return acr_quic__ep_loop(ep, rd)
                case AcrQuic__QAccept(reply, tag, tmo):
                    t1 = sys_time_ns()
                    return acr_quic__ep_loop(acr_quic__ep_service(ep, append(
                        acr_quic__qep_waiters(ep),
                        [acr_quic__make_qpend(reply, tag, -1, acr_quic__deadline_after(t1, tmo))]
                    ), None, t1), rd)
                case AcrQuic__QStop(reply, tag):
                    if (not (acr_quic__qep_stopping(ep) is None)):
                        send(reply, AcrQuic__QRBool(tag, None))
                        return acr_quic__ep_loop(ep, rd)
                    else:
                        acr_quic__ep_close_all(map_keys(acr_quic__qep_live(ep)), None)
                        return acr_quic__ep_loop(acr_quic__qep_with_stopping(
                            ep,
                            acr_quic__make_qpend(reply, tag, -1, acr_quic__deadline_after(sys_time_ns(), 3000))
                        ), rd)
                case _:
                    return acr_quic__ep_loop(ep, rd)

# Endpoint actor entry: spawn the socket reader, then serve.
# local
# !caps: (!io !actors !fs-ro)
def acr_quic__ep_start(fd: int, port: int, cfg: AcrQuic__QuicConfig) -> str:
    me = self()
    rd = spawn((lambda : acr_quic__reader_start(fd, me)), None)
    monitor(rd)
    return acr_quic__ep_loop(acr_quic__make_qep(fd, port, cfg, {}, {}, None, None, None, 0), rd)

# Unique tag for correlating one call with its reply.
# local
# !caps: !io
def acr_quic__call_tag() -> int:
    return sys_time_ns()

# Bind a UDP socket on host:port (port 0 picks an ephemeral port) and start a QUIC listener.
# !caps: (!io !actors !fs-ro)
def acr_quic__quic_listen(host: str, port: int, cfg: AcrQuic__QuicConfig) -> AcrQuic__QuicListener | None:
    b = acr_net.acr_udp_bind_opt(host, port)
    if (b is None):
        return None
    else:
        fd = head(b)
        p = tail(b)
        pid = spawn((lambda : acr_quic__ep_start(fd, p, cfg)), None)
        return acr_quic__make_quiclistener(pid, p, fd)

# Bound UDP port of a listener.
def acr_quic__quic_listener_port(l: AcrQuic__QuicListener) -> int:
    return acr_quic__quiclistener_port(l)

# Ask the listener for the next established connection; the reply is (QRConn tag conn-or-nil).
# !caps: !actors
def acr_quic__quic_accept_async(l: AcrQuic__QuicListener, tag: int, tmo: int) -> bool:
    return send(acr_quic__quiclistener_pid(l), AcrQuic__QAccept(self(), tag, tmo))

# Wait for a reply whose first field matches the request tag, or use the timeout result.
# macro
def acr_quic__quic_await(tag, wait, reply, result, timed_out):
    return [sym("recv-match"), [reply, sym(":when"), [sym("fx="), head(tail(reply)), tag], result], [[sym(":after"), wait], timed_out]]

# Wait up to tmo ms for the next established server connection.
# !caps: (!io !actors)
def acr_quic__quic_accept(l: AcrQuic__QuicListener, tmo: int) -> AcrQuic__QuicConn | None:
    tag = acr_quic__call_tag()
    acr_quic__quic_accept_async(l, tag, tmo)
    return acr_quic__quic_await(tag, al_wrap((tmo + 5000)), AcrQuic__QRConn(tg, p), (acr_quic__make_quicconn(p, None) if al_truthy(pidp(p)) else None), None)

# Number of live server connection actors of a listener (handshaking, established or lingering),
# or -1 when the listener does not answer.
# !caps: (!io !actors)
def acr_quic__quic_listener_conns(l: AcrQuic__QuicListener) -> int:
    tag = acr_quic__call_tag()
    send(acr_quic__quiclistener_pid(l), AcrQuic__QInfo(self(), tag))
    return acr_quic__quic_await(tag, 5000, AcrQuic__QRInt(tg, v), v, -1)

# Close every connection of the listener, stop it and release its socket; true only when every
# connection actor and the reader confirmed their exit before the socket was closed.
# !caps: (!io !actors)
def acr_quic__quic_listener_close(l: AcrQuic__QuicListener) -> bool:
    tag = acr_quic__call_tag()
    send(acr_quic__quiclistener_pid(l), AcrQuic__QStop(self(), tag))
    return acr_quic__quic_await(tag, 60000, AcrQuic__QRBool(tg, ok), ok, None)

# Connect to host:port (IP literal or "localhost") and complete the authenticated handshake.
# !caps: (!io !actors !fs-ro)
def acr_quic__quic_connect(host: str, port: int, cfg: AcrQuic__QuicConfig, tmo: int) -> AcrQuic__QuicConn | None:
    ip = ("127.0.0.1" if al_equal(host, "localhost") else host)
    v6 = al_bool((bytes_find_byte(ip, 0, 58) >= 0))
    b = acr_net.acr_udp_bind_opt(("::" if al_truthy(v6) else "0.0.0.0"), 0)
    if (b is None):
        return None
    else:
        fd = head(b)
        seed = acr_quic__random_seed()
        pid = spawn((lambda : acr_quic__client_actor(fd, ip, port, cfg, seed)), None)
        tag = acr_quic__call_tag()
        send(pid, AcrQuic__QWaitReady(self(), tag, tmo))
        ok = acr_quic__quic_await(tag, al_wrap((tmo + 5000)), AcrQuic__QRBool(tg, ok), ok, None)
        if al_truthy(ok):
            return acr_quic__make_quicconn(pid, True)
        else:
            ctag = acr_quic__call_tag()
            acr_quic__call_bool(acr_quic__make_quicconn(pid, True), AcrQuic__QClose(self(), ctag, 0, "connect failed"), ctag, 3000)
            return None

# Send a request and wait for its QRInt reply.
# local
# !caps: (!io !actors)
def acr_quic__call_int(c: AcrQuic__QuicConn, msg: AcrQuic__QMsg, tag: int, wait: int) -> int:
    send(acr_quic__quicconn_pid(c), msg)
    return acr_quic__quic_await(tag, wait, AcrQuic__QRInt(tg, v), v, -1)

# Send a request and wait for its QRBool reply.
# local
# !caps: (!io !actors)
def acr_quic__call_bool(c: AcrQuic__QuicConn, msg: AcrQuic__QMsg, tag: int, wait: int) -> bool:
    send(acr_quic__quicconn_pid(c), msg)
    return acr_quic__quic_await(tag, wait, AcrQuic__QRBool(tg, v), v, None)

# Open a bidirectional (bidi t) or unidirectional stream; returns its id or -1.
# !caps: (!io !actors)
def acr_quic__quic_open_stream(c: AcrQuic__QuicConn, bidi: bool) -> int:
    tag = acr_quic__call_tag()
    return acr_quic__call_int(c, AcrQuic__QOpen(self(), tag, bidi), tag, 10000)

# Queue data (and optionally FIN) on a stream; returns nil if the stream cannot send.
# !caps: (!io !actors)
def acr_quic__quic_stream_send(c: AcrQuic__QuicConn, sid: int, data: str, fin: bool) -> bool:
    tag = acr_quic__call_tag()
    return acr_quic__call_bool(c, AcrQuic__QSend(self(), tag, sid, data, fin), tag, 10000)

# Receive available stream data: (data . fin), ("" . nil) on timeout, nil on reset/close/error.
# !caps: (!io !actors)
def acr_quic__quic_stream_recv(c: AcrQuic__QuicConn, sid: int, tmo: int) -> tuple[str, bool] | None:
    tag = acr_quic__call_tag()
    send(acr_quic__quicconn_pid(c), AcrQuic__QRecv(self(), tag, sid, tmo))
    return acr_quic__quic_await(tag, al_wrap((tmo + 5000)), AcrQuic__QRData(tg, d, fin, ok), (cons(d, fin) if al_truthy(ok) else None), None)

# Abort sending on a stream with RESET_STREAM and an application error code.
# !caps: (!io !actors)
def acr_quic__quic_stream_reset(c: AcrQuic__QuicConn, sid: int, code: int) -> bool:
    tag = acr_quic__call_tag()
    return acr_quic__call_bool(c, AcrQuic__QReset(self(), tag, sid, code), tag, 10000)

# Ask for the next peer-initiated stream; the reply is (QRInt tag sid-or--1).
# !caps: !actors
def acr_quic__quic_accept_stream_async(c: AcrQuic__QuicConn, tag: int, tmo: int) -> bool:
    return send(acr_quic__quicconn_pid(c), AcrQuic__QAcceptStream(self(), tag, tmo))

# Wait up to tmo ms for the next peer-initiated stream id, or -1.
# !caps: (!io !actors)
def acr_quic__quic_accept_stream(c: AcrQuic__QuicConn, tmo: int) -> int:
    tag = acr_quic__call_tag()
    return acr_quic__call_int(c, AcrQuic__QAcceptStream(self(), tag, tmo), tag, al_wrap((tmo + 5000)))

# Gracefully close: wait (up to 2 s) for queued stream data to be acknowledged, then send an
# application CONNECTION_CLOSE with code and reason.
# !caps: (!io !actors)
def acr_quic__quic_close(c: AcrQuic__QuicConn, code: int, reason: str) -> bool:
    tag = acr_quic__call_tag()
    return acr_quic__call_bool(c, AcrQuic__QClose(self(), tag, code, reason), tag, 10000)

# Snapshot of congestion, loss and close statistics, or nil if the connection actor is gone.
# !caps: (!io !actors)
def acr_quic__quic_stats(c: AcrQuic__QuicConn) -> AcrQuic__QuicStats | None:
    tag = acr_quic__call_tag()
    send(acr_quic__quicconn_pid(c), AcrQuic__QInfo(self(), tag))
    return acr_quic__quic_await(tag, 5000, AcrQuic__QRInfo(tg, info), info, None)

