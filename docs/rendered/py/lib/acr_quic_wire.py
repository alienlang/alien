# [Alien pure view (python) | 119 fns, 9 structs | 2 effectful]
from __future__ import annotations
from dataclasses import dataclass
from typing import Generic, TypeVar
F = TypeVar("F")
# Alien semantics helpers used below
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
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

# module acr_quic_wire

# export: b1, be32, rd24, rd32, be-int, zeros, xor-bytes, ct-eq, imin, imax, hex-loop, unhex, hexc, vlq-ceiling, vlq-encode, vlq, vlq-size-at, vlq-ok, vlq-at, vlq-decode, vlqs, pn-bytes, enc-ack, max-stream-count, zero-run, stream-count-at, dec-ack-ranges, dec-lenbytes, pn-nonce, hp-mask, pad-min, reserved-set, qsent, make-qsent, qsent-pn, qsent-time, qsent-size, qsent-frames, chunktree, cktip, senttree, sntip, qstream, make-qstream, qstream-id, qstream-tx-buf, qstream-tx-off, qstream-tx-fin, qstream-tx-fin-sent, qstream-tx-max, qstream-tx-reset, qstream-rx-chunks, qstream-rx-off, qstream-rx-ready, qstream-rx-ready-len, qstream-rx-fin, qstream-rx-high, qstream-rx-max, qstream-rx-read, qstream-rx-reset, qstream-fin-delivered, qstream-with-tx-buf, qstream-with-tx-off, qstream-with-tx-fin, qstream-with-tx-fin-sent, qstream-with-tx-max, qstream-with-tx-reset, qstream-with-rx-chunks, qstream-with-rx-ready, qstream-with-rx-ready-len, qstream-with-rx-fin, qstream-with-rx-max, qstream-with-rx-read, qstream-with-rx-reset, qstream-with-fin-delivered, qcong, make-qcong, qcong-cwnd, qcong-ssthresh, qcong-bif, qcong-srtt, qcong-pto-count, qcong-probes, qcong-with-bif, qcong-with-pto-count, qcong-with-probes, qflow, make-qflow, qflow-peer-max-data, qflow-tx-data, qflow-rx-max-data, qflow-rx-data, qflow-rx-read, qflow-peer-sd-bl, qflow-peer-sd-br, qflow-peer-sd-uni, qflow-peer-max-bidi, qflow-peer-max-uni, qflow-next-bidi, qflow-next-uni, qflow-peer-bidi-count, qflow-peer-uni-count, qflow-our-max-bidi, qflow-our-max-uni, qflow-peer-bidi-closed, qflow-peer-uni-closed, qflow-with-peer-max-data, qflow-with-tx-data, qflow-with-rx-max-data, qflow-with-rx-data, qflow-with-rx-read, qflow-with-peer-max-bidi, qflow-with-peer-max-uni, qflow-with-next-bidi, qflow-with-next-uni, qflow-with-peer-bidi-count, qflow-with-peer-uni-count, qflow-with-our-max-bidi, qflow-with-our-max-uni, qflow-with-peer-bidi-closed, qflow-with-peer-uni-closed, qcnt, make-qcnt, qcnt-sent, qcnt-recv, qcnt-lost, qcnt-retx, qcnt-dropped, qcnt-app-elic, qcnt-with-sent, qcnt-with-recv, qcnt-with-lost, qcnt-with-retx, qcnt-with-dropped, qcnt-with-app-elic, qhs, make-qhs, qhs-priv, qhs-pub, qhs-random, qhs-transcript, qhs-hs-secret, qhs-c-hs, qhs-s-hs, qhs-peer-key, qhs-step, qhs-with-transcript, qhs-with-hs-secret, qhs-with-c-hs, qhs-with-s-hs, qhs-with-peer-key, qhs-with-step, new-stream, seed-bytes, random-seed, sent-bytes, take-ranges, ranges-add-loop, drop-ranges, ranges-has, rxins, rxins-chunks, rxins-off, rxins-data, rxins-ok, stream-chunk-cap, crypto-chunk-cap, ck-count, ck-bytes, reasm-insert, chunks-len, rev-onto, tp-int, tp-bytes, decode-tp, peer-tp-flow, hs-wrap, hs-secrets, ap-secrets, finished-mac, cv-content, alpn-bytes, sn-count, sn-tmax, sn-put, sn-get, sn-min, sn-drop-min, sn-del, sn-range-desc, sn-all, loss-delay, pto-period, rtt-update, cc-on-ack, cc-on-loss, acked-packets, lost-packets, loss-deadline-loop, dl-min, uni-sid, stream-sendable, drop-sid, max-path-resps, pn-sum, max-pkt, deadline-after, max-server-conns, dgram-dcid, call-tag

import acr_tls as tls

# Encode the low 8 bits of v as one byte.
def acr_quic_wire__b1(v: int) -> str:
    return bytes_byte((v & 255))

# Encode the low 16 bits of v big-endian.
# local
def acr_quic_wire__be16(v: int) -> str:
    return (acr_quic_wire__b1((v >> 8)) + acr_quic_wire__b1(v))

# Encode the low 24 bits of v big-endian (handshake message lengths).
# local
def acr_quic_wire__be24(v: int) -> str:
    return (acr_quic_wire__b1((v >> 16)) + acr_quic_wire__b1((v >> 8)) + acr_quic_wire__b1(v))

# Encode the low 32 bits of v big-endian.
def acr_quic_wire__be32(v: int) -> str:
    return (acr_quic_wire__be16((v >> 16)) + acr_quic_wire__be16(v))

# Encode a non-negative fixnum as 8 big-endian bytes (AEAD nonce packet number).
# local
def acr_quic_wire__be64(v: int) -> str:
    return (acr_quic_wire__be32((v >> 32)) + acr_quic_wire__be32(v))

# Read a big-endian 24-bit integer at offset i.
def acr_quic_wire__rd24(s: str, i: int) -> int:
    return (al_wrap((al_at(s, i) << 16)) | (al_wrap((al_at(s, al_wrap((i + 1))) << 8)) | al_at(s, al_wrap((i + 2)))))

# Read a big-endian 32-bit integer at offset i.
def acr_quic_wire__rd32(s: str, i: int) -> int:
    return (al_wrap((acr_quic_wire__rd24(s, i) << 8)) | al_at(s, al_wrap((i + 3))))

# Fold a bounded big-endian byte span into an integer for packet numbers and varints.
def acr_quic_wire__be_int(s: str, i: int, end: int, acc: int) -> int:
    if (i >= end):
        return acc
    else:
        return acr_quic_wire__be_int(s, al_wrap((i + 1)), end, (al_wrap((acc << 8)) | al_at(s, i)))

# Accumulate n copies of byte b into chunk list acc.
# local
def acr_quic_wire__rep_loop(n: int, b: str, acc: list[str]) -> str:
    if (n <= 0):
        return bytes_concat(acc)
    else:
        return acr_quic_wire__rep_loop(al_wrap((n - 1)), b, cons(b, acc))

# Build n zero bytes for padding, nonces and HKDF inputs.
def acr_quic_wire__zeros(n: int) -> str:
    if (n <= 0):
        return ""
    else:
        return acr_quic_wire__zeros_pos(n)

# n > 0 zero bytes built from 8-byte chunks.
# local
def acr_quic_wire__zeros_pos(n: int) -> str:
    return acr_quic_wire__rep_loop((n >> 3), bytes_u64(0), [al_sub(bytes_u64(0), 0, (n & 7))])

# XOR two byte strings over the length of a, building the result back to front.
# local
def acr_quic_wire__xor_loop(a: str, b: str, i: int, acc: list[str]) -> str:
    if (i < 0):
        return bytes_concat(acc)
    else:
        return acr_quic_wire__xor_loop(a, b, al_wrap((i - 1)), cons(acr_quic_wire__b1((al_at(a, i) ^ al_at(b, i))), acc))

# XOR equal-length byte strings (nonce construction and header protection masks).
def acr_quic_wire__xor_bytes(a: str, b: str) -> str:
    return acr_quic_wire__xor_loop(a, b, al_wrap((al_len(a) - 1)), None)

# Accumulate byte differences so the comparison time depends only on the length.
# local
def acr_quic_wire__ct_eq_loop(a: str, b: str, i: int, d: int) -> bool:
    if (i >= al_len(a)):
        return al_bool(al_num_eq(d, 0))
    else:
        return acr_quic_wire__ct_eq_loop(a, b, al_wrap((i + 1)), (d | (al_at(a, i) ^ al_at(b, i))))

# Constant-time equality for Finished verification.
def acr_quic_wire__ct_eq(a: str, b: str) -> bool:
    return (acr_quic_wire__ct_eq_loop(a, b, 0, 0) if al_num_eq(al_len(a), al_len(b)) else None)

# Smaller of two fixnums.
def acr_quic_wire__imin(a: int, b: int) -> int:
    if (a < b):
        return a
    else:
        return b

# Larger of two fixnums.
def acr_quic_wire__imax(a: int, b: int) -> int:
    if (a > b):
        return a
    else:
        return b

# Lowercase hex digit for a nibble.
# local
def acr_quic_wire__hex_nib(v: int) -> str:
    return bytes_byte((al_wrap((48 + v)) if (v < 10) else al_wrap((87 + v))))

# Hex-encode s from the end so the chunk list comes out in order.
def acr_quic_wire__hex_loop(s: str, i: int, acc: list[str]) -> str:
    if (i < 0):
        return bytes_concat(acc)
    else:
        return acr_quic_wire__hex_loop(s, al_wrap((i - 1)), cons(
            acr_quic_wire__hex_nib((al_at(s, i) >> 4)),
            cons(acr_quic_wire__hex_nib((al_at(s, i) & 15)), acc)
        ))

# Decode one hex digit to 0..15, or -1 when invalid.
# local
def acr_quic_wire__unhex_val(c: int) -> int:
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
def acr_quic_wire__unhex_loop(s: str, i: int, acc: list[str]) -> str | None:
    if (i >= al_len(s)):
        return bytes_concat(reverse(acc))
    else:
        h = acr_quic_wire__unhex_val(al_at(s, i))
        l = acr_quic_wire__unhex_val(al_at(s, al_wrap((i + 1))))
        if ((h < 0) or (l < 0)):
            return None
        else:
            return acr_quic_wire__unhex_loop(s, al_wrap((i + 2)), cons(acr_quic_wire__b1((al_wrap((h << 4)) | l)), acc))

# Decode a hex string to bytes, or nil for odd length or invalid digits.
def acr_quic_wire__unhex(s: str) -> str | None:
    if al_num_eq((al_len(s) & 1), 1):
        return None
    else:
        return acr_quic_wire__unhex_loop(s, 0, None)

# Decode a trusted constant hex string, failing loudly on a typo.
def acr_quic_wire__hexc(s: str) -> str:
    r = acr_quic_wire__unhex(s)
    if (r is None):
        raise RuntimeError("acr_quic: bad hex constant")
    else:
        return r

# Largest varint this implementation represents (fixnum ceiling 2^60-1, below the RFC's 2^62-1).
def acr_quic_wire__vlq_ceiling() -> int:
    return 1152921504606846975

# Minimal varint encoding of v, or nil when v is negative or above the fixnum ceiling.
def acr_quic_wire__vlq_encode(v: int) -> str | None:
    if ((v < 0) or (v > acr_quic_wire__vlq_ceiling())):
        return None
    elif (v < 64):
        return acr_quic_wire__b1(v)
    elif (v < 16384):
        return acr_quic_wire__be16((v | 16384))
    elif (v < 1073741824):
        return acr_quic_wire__be32((v | 2147483648))
    else:
        return (acr_quic_wire__be32(((v >> 32) | 3221225472)) + acr_quic_wire__be32(v))

# Encode a varint the implementation produced itself; an out-of-range value is a bug.
def acr_quic_wire__vlq(v: int) -> str:
    e = acr_quic_wire__vlq_encode(v)
    if (e is None):
        raise RuntimeError("acr_quic: varint out of range")
    else:
        return e

# Encoded size announced by the two high bits of the first byte.
def acr_quic_wire__vlq_size_at(s: str, off: int) -> int:
    return al_wrap((1 << ((al_at(s, off) >> 6) & 63)))

# True when a complete varint fits before end and its value stays within the fixnum ceiling.
def acr_quic_wire__vlq_ok(s: str, off: int, end: int) -> bool:
    return (
        al_bool((off >= 0)) and
        (
            al_bool((off < end)) and
            (
                al_bool((al_wrap((off + acr_quic_wire__vlq_size_at(s, off))) <= end)) and
                (al_bool((al_at(s, off) < 192)) or al_bool(((al_at(s, off) & 63) < 16)))
            )
        )
    )

# Value of the varint at off (caller has checked vlq-ok).
def acr_quic_wire__vlq_at(s: str, off: int) -> int:
    return acr_quic_wire__be_int(s, al_wrap((off + 1)), al_wrap((off + acr_quic_wire__vlq_size_at(s, off))), (al_at(s, off) & 63))

# Decode a varint at off as (value . next-offset), or nil when truncated or overflowing.
def acr_quic_wire__vlq_decode(s: str, off: int) -> tuple[int, int] | None:
    if al_truthy(acr_quic_wire__vlq_ok(s, off, al_len(s))):
        return cons(acr_quic_wire__vlq_at(s, off), al_wrap((off + acr_quic_wire__vlq_size_at(s, off))))
    else:
        return None

# Read n consecutive varints before end as (values . next-offset), or nil when malformed.
def acr_quic_wire__vlqs(s: str, off: int, end: int, n: int, acc: list[int]) -> tuple[list[int], int] | None:
    if (n <= 0):
        return cons(reverse(acc), off)
    elif al_truthy(acr_quic_wire__vlq_ok(s, off, end)):
        return acr_quic_wire__vlqs(s, al_wrap((off + acr_quic_wire__vlq_size_at(s, off))), end, al_wrap((n - 1)), cons(acr_quic_wire__vlq_at(s, off), acc))
    else:
        return None

# Low n bytes of pn, big-endian.
def acr_quic_wire__pn_bytes(pn: int, n: int) -> str:
    return al_sub(acr_quic_wire__be32(pn), al_wrap((4 - n)), 4)

# Encode the additional ACK ranges as gap/length varint pairs after the first range.
# local
def acr_quic_wire__enc_ack_ranges(prev_lo: int, rs: list[tuple[int, int]], acc: list[str]) -> str:
    if (rs is None):
        return bytes_concat(reverse(acc))
    else:
        hi = head(head(rs))
        lo = tail(head(rs))
        return acr_quic_wire__enc_ack_ranges(lo, tail(rs), cons(
            (acr_quic_wire__vlq(al_wrap((al_wrap((prev_lo - hi)) - 2))) + acr_quic_wire__vlq(al_wrap((hi - lo)))),
            acc
        ))

# Encode an ACK frame (type 0x02) from descending ranges.
def acr_quic_wire__enc_ack(delay: int, rs: list[tuple[int, int]]) -> str:
    hi = head(head(rs))
    lo = tail(head(rs))
    return (acr_quic_wire__b1(2) + acr_quic_wire__vlq(hi) + acr_quic_wire__vlq(delay) + acr_quic_wire__vlq(al_wrap((al_len(rs) - 1))) + acr_quic_wire__vlq(al_wrap((hi - lo))) + acr_quic_wire__enc_ack_ranges(lo, tail(rs), None))

# Largest stream count we open or grant (index n has ID 4n+3, so more would pass the fixnum ceiling 2^60-1);
# received counts up to the RFC 9000 maximum 2^60 are legal and are clamped to it.
def acr_quic_wire__max_stream_count() -> int:
    return 288230376151711744

# Count a run of zero bytes (consecutive PADDING frames).
def acr_quic_wire__zero_run(s: str, i: int, end: int) -> int:
    if ((i < end) and al_num_eq(al_at(s, i), 0)):
        return acr_quic_wire__zero_run(s, al_wrap((i + 1)), end)
    else:
        return i

# Stream count at off as (count . next-offset), nil when truncated or above the RFC 9000 maximum 2^60 (Sections
# 4.6, 18.2, 19.11, 19.14); 2^60's only encoding (d0 00 .. 00) exceeds the fixnum ceiling and reads as 2^60-1.
def acr_quic_wire__stream_count_at(s: str, off: int, end: int) -> tuple[int, int] | None:
    if al_truthy(acr_quic_wire__vlq_ok(s, off, end)):
        return cons(acr_quic_wire__vlq_at(s, off), al_wrap((off + acr_quic_wire__vlq_size_at(s, off))))
    elif ((off >= 0) and
        (al_wrap((off + 8)) <= end) and
        al_num_eq(al_at(s, off), 208) and
        al_num_eq(acr_quic_wire__zero_run(s, al_wrap((off + 1)), al_wrap((off + 8))), al_wrap((off + 8)))):
        return cons(acr_quic_wire__vlq_ceiling(), al_wrap((off + 8)))
    else:
        return None

# Decode additional ACK ranges, rejecting any that would go below packet number zero.
def acr_quic_wire__dec_ack_ranges(s: str, p: int, end: int, n: int, prev_lo: int, acc: list[tuple[int, int]]) -> tuple[list[tuple[int, int]], int] | None:
    if (n <= 0):
        return cons(reverse(acc), p)
    else:
        r = acr_quic_wire__vlqs(s, p, end, 2, None)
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
                    return acr_quic_wire__dec_ack_ranges(s, tail(r), end, al_wrap((n - 1)), al_wrap((hi - rl)), cons(cons(hi, al_wrap((hi - rl))), acc))

# Decode a varint length followed by that many bytes as (bytes . next), or nil.
def acr_quic_wire__dec_lenbytes(s: str, p: int, end: int) -> tuple[str, int] | None:
    if (not al_truthy(acr_quic_wire__vlq_ok(s, p, end))):
        return None
    else:
        n = acr_quic_wire__vlq_at(s, p)
        q = al_wrap((p + acr_quic_wire__vlq_size_at(s, p)))
        if ((n < 0) or (n > al_wrap((end - q)))):
            return None
        else:
            return cons(al_sub(s, q, al_wrap((q + n))), al_wrap((q + n)))

# Per-packet AEAD nonce: the IV XORed with the left-padded packet number.
def acr_quic_wire__pn_nonce(iv: str, pn: int) -> str:
    return acr_quic_wire__xor_bytes(iv, (acr_quic_wire__zeros(4) + acr_quic_wire__be64(pn)))

# ChaCha20 header protection mask (RFC 9001 Section 5.4.4): counter and nonce come from the sample.
def acr_quic_wire__hp_mask(hp: str, sample: str) -> str:
    return al_sub((tls.chacha20_block(hp, bytes_u32_at(sample, 0), al_sub(sample, 4, 16))), 0, 5)

# Append zero bytes (PADDING frames) until payload has at least n bytes.
def acr_quic_wire__pad_min(payload: str, n: int) -> str:
    if (al_len(payload) >= n):
        return payload
    else:
        return (payload + acr_quic_wire__zeros(al_wrap((n - al_len(payload)))))

# True when the reserved bits of an unmasked first byte are set (long 0x0c, short 0x18).
def acr_quic_wire__reserved_set(long: bool, b0: int) -> bool:
    return al_bool((not al_num_eq((b0 & (12 if al_truthy(long) else 24)), 0)))

# One sent ack-eliciting packet awaiting acknowledgement.
@dataclass(frozen=True)
class AcrQuicWire__QSent(Generic[F]):
    pn: int
    time: int
    size: int
    frames: list[F]

# Out-of-order reassembly chunks of one CRYPTO or STREAM receive side, ordered by start offset: an AVL
# tree whose nodes cache their height and chunk count (CkTip is the empty tree).
@dataclass(frozen=True)
class AcrQuicWire__CkTip:
    pass

@dataclass(frozen=True)
class AcrQuicWire__CkNode:
    l: AcrQuicWire__ChunkTree
    k: int
    v: str
    r: AcrQuicWire__ChunkTree
    h: int
    n: int

AcrQuicWire__ChunkTree = AcrQuicWire__CkTip | AcrQuicWire__CkNode

# In-flight packets of one packet number space, ordered by packet number: an AVL tree whose nodes cache
# their height, packet count and latest send time (SnTip is the empty tree).
@dataclass(frozen=True)
class AcrQuicWire__SnTip(Generic[F]):
    pass

@dataclass(frozen=True)
class AcrQuicWire__SnNode(Generic[F]):
    l: AcrQuicWire__SentTree[F]
    p: AcrQuicWire__QSent[F]
    r: AcrQuicWire__SentTree[F]
    h: int
    n: int
    tmax: int

AcrQuicWire__SentTree = AcrQuicWire__SnTip[F] | AcrQuicWire__SnNode[F]

# One stream: send buffer/offset/FIN/peer limit/reset, and receive reassembly, readable queue
# (reversed), final size, highest offset, advertised limit, bytes read and reset code.
@dataclass(frozen=True)
class AcrQuicWire__QStream:
    id: int
    tx_buf: str
    tx_off: int
    tx_fin: bool
    tx_fin_sent: bool
    tx_max: int
    tx_reset: bool
    rx_chunks: AcrQuicWire__ChunkTree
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
class AcrQuicWire__QCong:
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
class AcrQuicWire__QFlow:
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
class AcrQuicWire__QCnt:
    sent: int
    recv: int
    lost: int
    retx: int
    dropped: int
    app_elic: int

# Handshake secrets and progress (client steps 0..5, server steps 10..12).
@dataclass(frozen=True)
class AcrQuicWire__QHs:
    priv: str
    pub: str
    random: str
    transcript: str
    hs_secret: str
    c_hs: str
    s_hs: str
    peer_key: str
    step: int

# Fresh stream with the given send and receive limits.
def acr_quic_wire__new_stream(sid: int, tx_max: int, rx_max: int) -> AcrQuicWire__QStream:
    return acr_quic_wire__make_qstream(
        sid,
        "",
        0,
        None,
        None,
        tx_max,
        None,
        AcrQuicWire__CkTip(),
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
def acr_quic_wire__seed_bytes(seed: str, label: str) -> str:
    return hmac_sha256(seed, label)

# 32-byte seed from three kernel CSPRNG UUIDs.
# !caps: !fs-ro
def acr_quic_wire__random_seed() -> str:
    return sha256((read_file("/proc/sys/kernel/random/uuid") + read_file("/proc/sys/kernel/random/uuid") + read_file("/proc/sys/kernel/random/uuid")))

# Sum the in-flight bytes of sent packets.
def acr_quic_wire__sent_bytes[F](ps: list[AcrQuicWire__QSent[F]], acc: int) -> int:
    if (ps is None):
        return acc
    else:
        return acr_quic_wire__sent_bytes(tail(ps), al_wrap((acc + acr_quic_wire__qsent_size(head(ps)))))

# Keep at most n leading ranges.
def acr_quic_wire__take_ranges(rs: list[tuple[int, int]], n: int, acc: list[tuple[int, int]]) -> list[tuple[int, int]]:
    if ((rs is None) or (n <= 0)):
        return reverse(acc)
    else:
        return acr_quic_wire__take_ranges(tail(rs), al_wrap((n - 1)), cons(head(rs), acc))

# Insert pn into descending disjoint ranges, merging neighbours; prefix holds ranges already passed.
def acr_quic_wire__ranges_add_loop(rs: list[tuple[int, int]], pn: int, prefix: list[tuple[int, int]]) -> list[tuple[int, int]]:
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
            return acr_quic_wire__ranges_add_loop(tail(rs), pn, cons(head(rs), prefix))

# Ranges after the first n (the ones take-ranges drops).
def acr_quic_wire__drop_ranges(rs: list[tuple[int, int]], n: int) -> list[tuple[int, int]]:
    if ((rs is None) or (n <= 0)):
        return rs
    else:
        return acr_quic_wire__drop_ranges(tail(rs), al_wrap((n - 1)))

# True when pn was already received (duplicate suppression).
def acr_quic_wire__ranges_has(rs: list[tuple[int, int]], pn: int) -> bool:
    if (rs is None):
        return None
    elif ((pn <= head(head(rs))) and (pn >= tail(head(rs)))):
        return True
    else:
        return acr_quic_wire__ranges_has(tail(rs), pn)

# True when pn lies in one of the acknowledged ranges.
# local
def acr_quic_wire__in_ranges(rs: list[tuple[int, int]], pn: int) -> bool:
    return acr_quic_wire__ranges_has(rs, pn)

# Reassembly outcome: remaining out-of-order chunks (disjoint, all above off), new contiguous offset,
# newly contiguous data, and ok nil when the insert would exceed the chunk-count cap.
@dataclass(frozen=True)
class AcrQuicWire__RxIns:
    chunks: AcrQuicWire__ChunkTree
    off: int
    data: list[str]
    ok: bool

# Most out-of-order chunks buffered per stream (legitimate 1000-byte framing of a 256 KiB window
# needs about 262).
def acr_quic_wire__stream_chunk_cap() -> int:
    return 1024

# Most out-of-order CRYPTO chunks buffered per packet number space (a 64 KiB window of 900-byte
# frames needs about 73).
def acr_quic_wire__crypto_chunk_cap() -> int:
    return 256

# Height of a chunk tree (0 when empty).
# local
def acr_quic_wire__ck_height(ck: AcrQuicWire__ChunkTree) -> int:
    match ck:
        case AcrQuicWire__CkNode(_, _, _, _, h, _):
            return h
        case _:
            return 0

# Number of chunks in a chunk tree, cached in every node so the chunk-cap check is O(1).
def acr_quic_wire__ck_count(ck: AcrQuicWire__ChunkTree) -> int:
    match ck:
        case AcrQuicWire__CkNode(_, _, _, _, _, n):
            return n
        case _:
            return 0

# Node over two subtrees with its cached height and chunk count.
# local
def acr_quic_wire__ck_node(l: AcrQuicWire__ChunkTree, k: int, v: str, r: AcrQuicWire__ChunkTree) -> AcrQuicWire__ChunkTree:
    return AcrQuicWire__CkNode(
        l,
        k,
        v,
        r,
        al_wrap((1 + acr_quic_wire__imax(acr_quic_wire__ck_height(l), acr_quic_wire__ck_height(r)))),
        al_wrap((1 + al_wrap((acr_quic_wire__ck_count(l) + acr_quic_wire__ck_count(r)))))
    )

# Node over subtrees whose heights differ by at most 2, rotated back into AVL balance.
# local
def acr_quic_wire__ck_balance(l: AcrQuicWire__ChunkTree, k: int, v: str, r: AcrQuicWire__ChunkTree) -> AcrQuicWire__ChunkTree:
    hl = acr_quic_wire__ck_height(l)
    hr = acr_quic_wire__ck_height(r)
    if (hl > al_wrap((hr + 1))):
        match l:
            case AcrQuicWire__CkNode(ll, lk, lv, lr, _, _):
                if (acr_quic_wire__ck_height(ll) >= acr_quic_wire__ck_height(lr)):
                    return acr_quic_wire__ck_node(ll, lk, lv, acr_quic_wire__ck_node(lr, k, v, r))
                else:
                    match lr:
                        case AcrQuicWire__CkNode(ml, mk, mv, mr, _, _):
                            return acr_quic_wire__ck_node(acr_quic_wire__ck_node(ll, lk, lv, ml), mk, mv, acr_quic_wire__ck_node(mr, k, v, r))
                        case _:
                            return acr_quic_wire__ck_node(l, k, v, r)
            case _:
                return acr_quic_wire__ck_node(l, k, v, r)
    elif (hr > al_wrap((hl + 1))):
        match r:
            case AcrQuicWire__CkNode(rl, rk, rv, rr, _, _):
                if (acr_quic_wire__ck_height(rr) >= acr_quic_wire__ck_height(rl)):
                    return acr_quic_wire__ck_node(acr_quic_wire__ck_node(l, k, v, rl), rk, rv, rr)
                else:
                    match rl:
                        case AcrQuicWire__CkNode(ml, mk, mv, mr, _, _):
                            return acr_quic_wire__ck_node(acr_quic_wire__ck_node(l, k, v, ml), mk, mv, acr_quic_wire__ck_node(mr, rk, rv, rr))
                        case _:
                            return acr_quic_wire__ck_node(l, k, v, r)
            case _:
                return acr_quic_wire__ck_node(l, k, v, r)
    else:
        return acr_quic_wire__ck_node(l, k, v, r)

# Insert the chunk v starting at k (replacing a chunk with an equal start).
# local
def acr_quic_wire__ck_put(ck: AcrQuicWire__ChunkTree, k: int, v: str) -> AcrQuicWire__ChunkTree:
    match ck:
        case AcrQuicWire__CkNode(l, k0, v0, r, _, _):
            if (k < k0):
                return acr_quic_wire__ck_balance(acr_quic_wire__ck_put(l, k, v), k0, v0, r)
            elif (k > k0):
                return acr_quic_wire__ck_balance(l, k0, v0, acr_quic_wire__ck_put(r, k, v))
            else:
                return acr_quic_wire__ck_node(l, k, v, r)
        case _:
            return acr_quic_wire__ck_node(AcrQuicWire__CkTip(), k, v, AcrQuicWire__CkTip())

# Lowest chunk as (start . data), or nil when the tree is empty.
# local
def acr_quic_wire__ck_min(ck: AcrQuicWire__ChunkTree) -> tuple[int, str] | None:
    match ck:
        case AcrQuicWire__CkNode(l, k, v, _, _, _):
            if al_num_eq(acr_quic_wire__ck_count(l), 0):
                return cons(k, v)
            else:
                return acr_quic_wire__ck_min(l)
        case _:
            return None

# Tree without its lowest chunk.
# local
def acr_quic_wire__ck_drop_min(ck: AcrQuicWire__ChunkTree) -> AcrQuicWire__ChunkTree:
    match ck:
        case AcrQuicWire__CkNode(l, k, v, r, _, _):
            if al_num_eq(acr_quic_wire__ck_count(l), 0):
                return r
            else:
                return acr_quic_wire__ck_balance(acr_quic_wire__ck_drop_min(l), k, v, r)
        case _:
            return ck

# Chunk with the greatest start at or below x as (start . data), else best.
# local
def acr_quic_wire__ck_floor(ck: AcrQuicWire__ChunkTree, x: int, best: tuple[int, str] | None) -> tuple[int, str] | None:
    match ck:
        case AcrQuicWire__CkNode(l, k, v, r, _, _):
            if al_num_eq(k, x):
                return cons(k, v)
            elif (k < x):
                return acr_quic_wire__ck_floor(r, x, cons(k, v))
            else:
                return acr_quic_wire__ck_floor(l, x, best)
        case _:
            return best

# Chunks starting in [lo, hi) as (start . data) in ascending start order, prepended to acc.
# local
def acr_quic_wire__ck_range(ck: AcrQuicWire__ChunkTree, lo: int, hi: int, acc: list[tuple[int, str]]) -> list[tuple[int, str]]:
    match ck:
        case AcrQuicWire__CkNode(l, k, v, r, _, _):
            acc1 = (acr_quic_wire__ck_range(r, lo, hi, acc) if (al_wrap((k + 1)) < hi) else acc)
            acc2 = (cons(cons(k, v), acc1) if ((k >= lo) and (k < hi)) else acc1)
            if (k > lo):
                return acr_quic_wire__ck_range(l, lo, hi, acc2)
            else:
                return acc2
        case _:
            return acc

# Total bytes buffered in a chunk tree.
def acr_quic_wire__ck_bytes(ck: AcrQuicWire__ChunkTree) -> int:
    match ck:
        case AcrQuicWire__CkNode(l, _, v, r, _, _):
            return al_wrap((al_len(v) + al_wrap((acr_quic_wire__ck_bytes(l) + acr_quic_wire__ck_bytes(r)))))
        case _:
            return 0

# Maximal sub-ranges of d (placed at off, ending at end) that the ascending buffered chunks cs leave
# uncovered from a onward, prepended to acc.
# local
def acr_quic_wire__gap_pieces(d: str, off: int, end: int, a: int, cs: list[tuple[int, str]], acc: list[tuple[int, str]]) -> list[tuple[int, str]]:
    if (cs is None):
        if (a < end):
            return cons(cons(a, al_sub(d, al_wrap((a - off)), al_wrap((end - off)))), acc)
        else:
            return acc
    else:
        k = head(head(cs))
        acc1 = (cons(cons(a, al_sub(d, al_wrap((a - off)), al_wrap((k - off)))), acc) if (a < k) else acc)
        return acr_quic_wire__gap_pieces(d, off, end, acr_quic_wire__imax(a, al_wrap((k + al_len(tail(head(cs)))))), tail(cs), acc1)

# Pieces of d at off that no buffered chunk covers yet. Only the chunk starting at or below off and the
# chunks starting inside the frame can overlap it, so this costs O(log n) plus the overlapped chunks.
# local
def acr_quic_wire__uncovered_pieces(ck: AcrQuicWire__ChunkTree, off: int, d: str) -> list[tuple[int, str]]:
    end = al_wrap((off + al_len(d)))
    p = acr_quic_wire__ck_floor(ck, off, None)
    a = (off if (p is None) else acr_quic_wire__imax(off, al_wrap((head(p) + al_len(tail(p))))))
    return acr_quic_wire__gap_pieces(d, off, end, a, acr_quic_wire__ck_range(ck, al_wrap((off + 1)), end, None), None)

# Store disjoint pieces in the chunk tree.
# local
def acr_quic_wire__put_pieces(ck: AcrQuicWire__ChunkTree, ps: list[tuple[int, str]]) -> AcrQuicWire__ChunkTree:
    if (ps is None):
        return ck
    else:
        return acr_quic_wire__put_pieces(acr_quic_wire__ck_put(ck, head(head(ps)), tail(head(ps))), tail(ps))

# Drop buffered chunks that start below end (newly covered by contiguous data), lowest first, returning
# (chunks . tail) where tail is the part of the one chunk that may straddle end.
# local
def acr_quic_wire__absorb(ck: AcrQuicWire__ChunkTree, end: int, tail_2: str) -> tuple[AcrQuicWire__ChunkTree, str]:
    m = acr_quic_wire__ck_min(ck)
    if (m is None):
        return cons(ck, tail_2)
    else:
        k = head(m)
        x = tail(m)
        if (k >= end):
            return cons(ck, tail_2)
        else:
            return acr_quic_wire__absorb(acr_quic_wire__ck_drop_min(ck), end, (al_sub(x, al_wrap((end - k)), al_len(x)) if (al_wrap((k + al_len(x))) > end) else tail_2))

# Pull buffered chunks that start exactly at the contiguous offset rxo (chunks are disjoint and above rxo).
# local
def acr_quic_wire__reasm_drain(ck: AcrQuicWire__ChunkTree, rxo: int, acc: list[str]) -> AcrQuicWire__RxIns:
    m = acr_quic_wire__ck_min(ck)
    if (m is None):
        return acr_quic_wire__make_rxins(ck, rxo, reverse(acc), True)
    elif (not al_num_eq(head(m), rxo)):
        return acr_quic_wire__make_rxins(ck, rxo, reverse(acc), True)
    else:
        return acr_quic_wire__reasm_drain(acr_quic_wire__ck_drop_min(ck), al_wrap((rxo + al_len(tail(m)))), cons(tail(m), acc))

# Insert data at off into a reassembly buffer whose contiguous prefix ends at rxo. Overlaps are
# trimmed on insert so buffered bytes never exceed the receive window, and at most cap chunks are
# held (ok nil when an insert would exceed it); empty data is a no-op so it never replaces a
# buffered chunk or spends the chunk cap. The ordered chunk tree keeps every frame, duplicates
# included, at O(log n) plus the chunks it overlaps, never a pass over every buffered chunk.
def acr_quic_wire__reasm_insert(chunks: AcrQuicWire__ChunkTree, rxo: int, off: int, d: str, cap: int) -> AcrQuicWire__RxIns:
    end = al_wrap((off + al_len(d)))
    if (al_num_eq(al_len(d), 0) or (end <= rxo)):
        return acr_quic_wire__make_rxins(chunks, rxo, None, True)
    elif (off <= rxo):
        head_2 = al_sub(d, al_wrap((rxo - off)), al_len(d))
        ab = acr_quic_wire__absorb(chunks, end, "")
        first = ([head_2] if al_num_eq(al_len(tail(ab)), 0) else [tail(ab), head_2])
        return acr_quic_wire__reasm_drain(head(ab), al_wrap((end + al_len(tail(ab)))), first)
    else:
        ps = acr_quic_wire__uncovered_pieces(chunks, off, d)
        if (ps is None):
            return acr_quic_wire__make_rxins(chunks, rxo, None, True)
        elif (al_wrap((acr_quic_wire__ck_count(chunks) + al_len(ps))) > cap):
            return acr_quic_wire__make_rxins(chunks, rxo, None, None)
        else:
            return acr_quic_wire__make_rxins(acr_quic_wire__put_pieces(chunks, ps), rxo, None, True)

# Total length of byte chunks.
def acr_quic_wire__chunks_len(xs: list[str], acc: int) -> int:
    if (xs is None):
        return acc
    else:
        return acr_quic_wire__chunks_len(tail(xs), al_wrap((acc + al_len(head(xs)))))

# Prepend xs onto acc in reverse (pushes in-order chunks onto a reversed queue).
def acr_quic_wire__rev_onto(xs: list[str], acc: list[str]) -> list[str]:
    if (xs is None):
        return acc
    else:
        return acr_quic_wire__rev_onto(tail(xs), cons(head(xs), acc))

# Encode one integer transport parameter.
def acr_quic_wire__tp_int(id: int, v: int) -> str:
    e = acr_quic_wire__vlq(v)
    return (acr_quic_wire__vlq(id) + acr_quic_wire__vlq(al_len(e)) + e)

# Encode one byte-string transport parameter.
def acr_quic_wire__tp_bytes(id: int, b: str) -> str:
    return (acr_quic_wire__vlq(id) + acr_quic_wire__vlq(al_len(b)) + b)

# Decode transport parameters into id -> raw value, rejecting duplicates and truncation.
def acr_quic_wire__decode_tp(s: str, off: int, acc: dict[int, str]) -> dict[int, str] | None:
    if (off >= al_len(s)):
        return acc
    elif (not al_truthy(acr_quic_wire__vlq_ok(s, off, al_len(s)))):
        return None
    else:
        id = acr_quic_wire__vlq_at(s, off)
        rs = acr_quic_wire__dec_lenbytes(s, al_wrap((off + acr_quic_wire__vlq_size_at(s, off))), al_len(s))
        if ((rs is None) or (id in acc)):
            return None
        else:
            return acr_quic_wire__decode_tp(s, tail(rs), map_put(acc, id, head(rs)))

# Integer transport parameter id, dflt when absent, or -1 when malformed.
# local
def acr_quic_wire__tp_get(m: dict[int, str], id: int, dflt: int) -> int:
    if (not (id in m)):
        return dflt
    else:
        raw = m.get(id)
        r = acr_quic_wire__vlq_decode(raw, 0)
        if ((not (r is None)) and al_num_eq(tail(r), al_len(raw))):
            return head(r)
        else:
            return -1

# Stream-count transport parameter (initial_max_streams_bidi/uni) clamped to max-stream-count, dflt when
# absent, or -1 when malformed or above the RFC 9000 Section 18.2 maximum 2^60.
# local
def acr_quic_wire__tp_stream_count(m: dict[int, str], id: int, dflt: int) -> int:
    if (not (id in m)):
        return dflt
    else:
        raw = m.get(id)
        r = acr_quic_wire__stream_count_at(raw, 0, al_len(raw))
        if ((not (r is None)) and al_num_eq(tail(r), al_len(raw))):
            return acr_quic_wire__imin(head(r), acr_quic_wire__max_stream_count())
        else:
            return -1

# Authenticate the peer's transport parameters (RFC 9000 Sections 7.3, 18.2) and fold its limits into fl,
# or nil on any violation: a client must not send server-only parameters (0x00, 0x02, 0x0d, 0x10) and,
# without Retry, neither side sends 0x10.
def acr_quic_wire__peer_tp_flow(m: dict[int, str], fl: AcrQuicWire__QFlow, client: bool, dcid: str, odcid: str) -> AcrQuicWire__QFlow | None:
    idle = acr_quic_wire__tp_get(m, 1, 0)
    udp = acr_quic_wire__tp_get(m, 3, 65527)
    md = acr_quic_wire__tp_get(m, 4, 0)
    bl = acr_quic_wire__tp_get(m, 5, 0)
    br = acr_quic_wire__tp_get(m, 6, 0)
    uni = acr_quic_wire__tp_get(m, 7, 0)
    mb = acr_quic_wire__tp_stream_count(m, 8, 0)
    mu = acr_quic_wire__tp_stream_count(m, 9, 0)
    ade = acr_quic_wire__tp_get(m, 10, 3)
    mad = acr_quic_wire__tp_get(m, 11, 25)
    acl = acr_quic_wire__tp_get(m, 14, 2)
    mig_bad = (al_bool((12 in m)) and al_bool((not al_num_eq(al_len(m.get(12)), 0))))
    cid_ok = (al_bool((15 in m)) and al_equal(m.get(15), dcid))
    odcid_ok = (al_bool((not al_truthy(client))) or (al_bool((0 in m)) and al_equal(m.get(0), odcid)))
    role_ok = (
        al_bool((not (16 in m)))
        if al_truthy(client)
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
        return None
    else:
        return acr_quic_wire__qflow_with_peer_max_uni(
            acr_quic_wire__qflow_with_peer_max_bidi(
                acr_quic_wire__qflow_with_peer_sd_uni(
                    acr_quic_wire__qflow_with_peer_sd_br(
                        acr_quic_wire__qflow_with_peer_sd_bl(acr_quic_wire__qflow_with_peer_max_data(fl, md), bl),
                        br
                    ),
                    uni
                ),
                mb
            ),
            mu
        )

# Frame one handshake message as type, 24-bit length and body.
def acr_quic_wire__hs_wrap(mt: int, body: str) -> str:
    return (acr_quic_wire__b1(mt) + acr_quic_wire__be24(al_len(body)) + body)

# TLS 1.3 handshake secrets (hs-secret c-hs s-hs) from the X25519 secret and hello transcript hash.
def acr_quic_wire__hs_secrets(shared: str, th: str) -> list[str]:
    z = acr_quic_wire__zeros(32)
    early = tls.hkdf_extract(z, z)
    hs = tls.hkdf_extract(tls.derive_secret(early, "derived", ""), shared)
    return [
        hs,
        tls.hkdf_expand_label(hs, "c hs traffic", th, 32),
        tls.hkdf_expand_label(hs, "s hs traffic", th, 32)
    ]

# TLS 1.3 application secrets (c-ap . s-ap) from the handshake secret and full transcript hash.
def acr_quic_wire__ap_secrets(hs: str, th: str) -> tuple[str, str]:
    master = tls.hkdf_extract(tls.derive_secret(hs, "derived", ""), acr_quic_wire__zeros(32))
    return cons(
        tls.hkdf_expand_label(master, "c ap traffic", th, 32),
        tls.hkdf_expand_label(master, "s ap traffic", th, 32)
    )

# Finished verify_data: HMAC of the transcript hash under the finished key of base.
def acr_quic_wire__finished_mac(base: str, th: str) -> str:
    return hmac_sha256(tls.hkdf_expand_label(base, "finished", "", 32), th)

# TLS 1.3 CertificateVerify signed content for the server.
def acr_quic_wire__cv_content(th: str) -> str:
    return (acr_quic_wire__rep_loop(64, " ", None) + "TLS 1.3, server CertificateVerify" + acr_quic_wire__b1(0) + th)

# Encode ALPN as a one-byte length prefix and the protocol name.
def acr_quic_wire__alpn_bytes(alpn: str) -> str:
    return (acr_quic_wire__b1(al_len(alpn)) + alpn)

# Height of a sent-packet tree (0 when empty).
# local
def acr_quic_wire__sn_height[F](st: AcrQuicWire__SentTree[F]) -> int:
    match st:
        case AcrQuicWire__SnNode(_, _, _, h, _, _):
            return h
        case _:
            return 0

# Number of in-flight packets in a sent-packet tree, cached in every node.
def acr_quic_wire__sn_count[F](st: AcrQuicWire__SentTree[F]) -> int:
    match st:
        case AcrQuicWire__SnNode(_, _, _, _, n, _):
            return n
        case _:
            return 0

# Latest send time in a sent-packet tree, cached in every node; never below -1, the empty tree's value.
def acr_quic_wire__sn_tmax[F](st: AcrQuicWire__SentTree[F]) -> int:
    match st:
        case AcrQuicWire__SnNode(_, _, _, _, _, tm):
            return tm
        case _:
            return -1

# Node over two subtrees with its cached height, packet count and latest send time.
# local
def acr_quic_wire__sn_node[F](l: AcrQuicWire__SentTree[F], p: AcrQuicWire__QSent[F], r: AcrQuicWire__SentTree[F]) -> AcrQuicWire__SentTree[F]:
    return AcrQuicWire__SnNode(
        l,
        p,
        r,
        al_wrap((1 + acr_quic_wire__imax(acr_quic_wire__sn_height(l), acr_quic_wire__sn_height(r)))),
        al_wrap((1 + al_wrap((acr_quic_wire__sn_count(l) + acr_quic_wire__sn_count(r))))),
        acr_quic_wire__imax(acr_quic_wire__qsent_time(p), acr_quic_wire__imax(acr_quic_wire__sn_tmax(l), acr_quic_wire__sn_tmax(r)))
    )

# Node over subtrees whose heights differ by at most 2, rotated back into AVL balance.
# local
def acr_quic_wire__sn_balance[F](l: AcrQuicWire__SentTree[F], p: AcrQuicWire__QSent[F], r: AcrQuicWire__SentTree[F]) -> AcrQuicWire__SentTree[F]:
    hl = acr_quic_wire__sn_height(l)
    hr = acr_quic_wire__sn_height(r)
    if (hl > al_wrap((hr + 1))):
        match l:
            case AcrQuicWire__SnNode(ll, lp, lr, _, _, _):
                if (acr_quic_wire__sn_height(ll) >= acr_quic_wire__sn_height(lr)):
                    return acr_quic_wire__sn_node(ll, lp, acr_quic_wire__sn_node(lr, p, r))
                else:
                    match lr:
                        case AcrQuicWire__SnNode(ml, mp, mr, _, _, _):
                            return acr_quic_wire__sn_node(acr_quic_wire__sn_node(ll, lp, ml), mp, acr_quic_wire__sn_node(mr, p, r))
                        case _:
                            return acr_quic_wire__sn_node(l, p, r)
            case _:
                return acr_quic_wire__sn_node(l, p, r)
    elif (hr > al_wrap((hl + 1))):
        match r:
            case AcrQuicWire__SnNode(rl, rp, rr, _, _, _):
                if (acr_quic_wire__sn_height(rr) >= acr_quic_wire__sn_height(rl)):
                    return acr_quic_wire__sn_node(acr_quic_wire__sn_node(l, p, rl), rp, rr)
                else:
                    match rl:
                        case AcrQuicWire__SnNode(ml, mp, mr, _, _, _):
                            return acr_quic_wire__sn_node(acr_quic_wire__sn_node(l, p, ml), mp, acr_quic_wire__sn_node(mr, rp, rr))
                        case _:
                            return acr_quic_wire__sn_node(l, p, r)
            case _:
                return acr_quic_wire__sn_node(l, p, r)
    else:
        return acr_quic_wire__sn_node(l, p, r)

# Insert packet p (replacing an entry with the same packet number).
def acr_quic_wire__sn_put[F](st: AcrQuicWire__SentTree[F], p: AcrQuicWire__QSent[F]) -> AcrQuicWire__SentTree[F]:
    match st:
        case AcrQuicWire__SnNode(l, q, r, _, _, _):
            if (acr_quic_wire__qsent_pn(p) < acr_quic_wire__qsent_pn(q)):
                return acr_quic_wire__sn_balance(acr_quic_wire__sn_put(l, p), q, r)
            elif (acr_quic_wire__qsent_pn(p) > acr_quic_wire__qsent_pn(q)):
                return acr_quic_wire__sn_balance(l, q, acr_quic_wire__sn_put(r, p))
            else:
                return acr_quic_wire__sn_node(l, p, r)
        case _:
            return acr_quic_wire__sn_node(AcrQuicWire__SnTip(), p, AcrQuicWire__SnTip())

# In-flight packet pn, or nil.
def acr_quic_wire__sn_get[F](st: AcrQuicWire__SentTree[F], pn: int) -> AcrQuicWire__QSent[F] | None:
    match st:
        case AcrQuicWire__SnNode(l, q, r, _, _, _):
            if (pn < acr_quic_wire__qsent_pn(q)):
                return acr_quic_wire__sn_get(l, pn)
            elif (pn > acr_quic_wire__qsent_pn(q)):
                return acr_quic_wire__sn_get(r, pn)
            else:
                return q
        case _:
            return None

# Oldest (lowest numbered) in-flight packet, or nil when the tree is empty.
def acr_quic_wire__sn_min[F](st: AcrQuicWire__SentTree[F]) -> AcrQuicWire__QSent[F] | None:
    match st:
        case AcrQuicWire__SnNode(l, q, _, _, _, _):
            if al_num_eq(acr_quic_wire__sn_count(l), 0):
                return q
            else:
                return acr_quic_wire__sn_min(l)
        case _:
            return None

# Tree without its lowest numbered packet.
def acr_quic_wire__sn_drop_min[F](st: AcrQuicWire__SentTree[F]) -> AcrQuicWire__SentTree[F]:
    match st:
        case AcrQuicWire__SnNode(l, q, r, _, _, _):
            if al_num_eq(acr_quic_wire__sn_count(l), 0):
                return r
            else:
                return acr_quic_wire__sn_balance(acr_quic_wire__sn_drop_min(l), q, r)
        case _:
            return st

# Tree without packet pn (unchanged when pn is not in flight).
def acr_quic_wire__sn_del[F](st: AcrQuicWire__SentTree[F], pn: int) -> AcrQuicWire__SentTree[F]:
    match st:
        case AcrQuicWire__SnNode(l, q, r, _, _, _):
            if (pn < acr_quic_wire__qsent_pn(q)):
                return acr_quic_wire__sn_balance(acr_quic_wire__sn_del(l, pn), q, r)
            elif (pn > acr_quic_wire__qsent_pn(q)):
                return acr_quic_wire__sn_balance(l, q, acr_quic_wire__sn_del(r, pn))
            else:
                m = acr_quic_wire__sn_min(r)
                if (m is None):
                    return l
                else:
                    return acr_quic_wire__sn_balance(l, m, acr_quic_wire__sn_drop_min(r))
        case _:
            return st

# Packets numbered in [lo, hi] in descending packet number order, prepended to acc: O(log n) plus the
# packets returned.
def acr_quic_wire__sn_range_desc[F](st: AcrQuicWire__SentTree[F], lo: int, hi: int, acc: list[AcrQuicWire__QSent[F]]) -> list[AcrQuicWire__QSent[F]]:
    match st:
        case AcrQuicWire__SnNode(l, q, r, _, _, _):
            k = acr_quic_wire__qsent_pn(q)
            acc1 = (acr_quic_wire__sn_range_desc(l, lo, hi, acc) if (k > lo) else acc)
            acc2 = (cons(q, acc1) if ((k >= lo) and (k <= hi)) else acc1)
            if (k < hi):
                return acr_quic_wire__sn_range_desc(r, lo, hi, acc2)
            else:
                return acc2
        case _:
            return acc

# Every in-flight packet in descending packet number order, prepended to acc.
def acr_quic_wire__sn_all[F](st: AcrQuicWire__SentTree[F], acc: list[AcrQuicWire__QSent[F]]) -> list[AcrQuicWire__QSent[F]]:
    match st:
        case AcrQuicWire__SnNode(l, q, r, _, _, _):
            return acr_quic_wire__sn_all(r, cons(q, acr_quic_wire__sn_all(l, acc)))
        case _:
            return acc

# Time-threshold loss delay: 9/8 of the larger RTT estimate, at least 1 ms.
def acr_quic_wire__loss_delay(cc: AcrQuicWire__QCong) -> int:
    return acr_quic_wire__imax(1000000, al_wrap((al_wrap((9 * acr_quic_wire__imax(acr_quic_wire__qcong_srtt(cc), acr_quic_wire__qcong_latest(cc)))) // 8)))

# Probe timeout period for space i, before exponential backoff.
def acr_quic_wire__pto_period(cc: AcrQuicWire__QCong, i: int) -> int:
    return al_wrap((acr_quic_wire__qcong_srtt(cc) + al_wrap((acr_quic_wire__imax(al_wrap((4 * acr_quic_wire__qcong_rttvar(cc))), 1000000) + (5000000 if al_num_eq(i, 2) else 0)))))

# Fold an RTT sample into the smoothed estimates (RFC 9002 Section 5.3).
def acr_quic_wire__rtt_update(cc: AcrQuicWire__QCong, sample: int) -> AcrQuicWire__QCong:
    s = acr_quic_wire__imax(sample, 1000)
    if al_num_eq(acr_quic_wire__qcong_latest(cc), 0):
        return acr_quic_wire__qcong_with_latest(
            acr_quic_wire__qcong_with_rttvar(acr_quic_wire__qcong_with_srtt(cc, s), al_wrap((s // 2))),
            s
        )
    else:
        var = al_wrap((al_wrap((al_wrap((3 * acr_quic_wire__qcong_rttvar(cc))) // 4)) + al_wrap((acr_quic_wire__imax(al_wrap((acr_quic_wire__qcong_srtt(cc) - s)), al_wrap((s - acr_quic_wire__qcong_srtt(cc)))) // 4))))
        return acr_quic_wire__qcong_with_latest(
            acr_quic_wire__qcong_with_rttvar(
                acr_quic_wire__qcong_with_srtt(
                    cc,
                    al_wrap((al_wrap((al_wrap((7 * acr_quic_wire__qcong_srtt(cc))) // 8)) + al_wrap((s // 8))))
                ),
                var
            ),
            s
        )

# NewReno growth for one acknowledged packet: slow start below ssthresh, else congestion avoidance.
def acr_quic_wire__cc_on_ack[F](cc: AcrQuicWire__QCong, p: AcrQuicWire__QSent[F]) -> AcrQuicWire__QCong:
    bif = acr_quic_wire__qcong_with_bif(
        cc,
        acr_quic_wire__imax(0, al_wrap((acr_quic_wire__qcong_bif(cc) - acr_quic_wire__qsent_size(p))))
    )
    if (acr_quic_wire__qsent_time(p) <= acr_quic_wire__qcong_recovery(cc)):
        return bif
    elif (acr_quic_wire__qcong_cwnd(cc) < acr_quic_wire__qcong_ssthresh(cc)):
        return acr_quic_wire__qcong_with_cwnd(
            bif,
            al_wrap((acr_quic_wire__qcong_cwnd(cc) + acr_quic_wire__qsent_size(p)))
        )
    else:
        return acr_quic_wire__qcong_with_cwnd(
            bif,
            al_wrap((acr_quic_wire__qcong_cwnd(cc) + acr_quic_wire__imax(1, al_wrap((al_wrap((1200 * acr_quic_wire__qsent_size(p))) // acr_quic_wire__qcong_cwnd(cc))))))
        )

# NewReno congestion event: halve the window once per recovery period.
def acr_quic_wire__cc_on_loss(cc: AcrQuicWire__QCong, sent_time: int, now: int) -> AcrQuicWire__QCong:
    if (sent_time <= acr_quic_wire__qcong_recovery(cc)):
        return cc
    else:
        half = acr_quic_wire__imax(2400, al_wrap((acr_quic_wire__qcong_cwnd(cc) // 2)))
        return acr_quic_wire__qcong_with_cwnd(
            acr_quic_wire__qcong_with_ssthresh(acr_quic_wire__qcong_with_recovery(cc, now), half),
            half
        )

# True when every range of rs is non-empty and lies strictly below the range before it, as in every
# decoded ACK frame, so no packet number falls in two ranges.
# local
def acr_quic_wire__ranges_descending(rs: list[tuple[int, int]]) -> bool:
    if (rs is None):
        return True
    else:
        return acr_quic_wire__ranges_desc_loop(tail(rs), head(rs))

# ranges-descending step: prev is the range before rs.
# local
def acr_quic_wire__ranges_desc_loop(rs: list[tuple[int, int]], prev: tuple[int, int]) -> bool:
    if (tail(prev) > head(prev)):
        return None
    elif (rs is None):
        return True
    elif (head(head(rs)) >= tail(prev)):
        return None
    else:
        return acr_quic_wire__ranges_desc_loop(tail(rs), head(rs))

# In-flight packets of ps (ascending) inside any range of rs, prepended to acc (so in descending order).
# local
def acr_quic_wire__acked_scan[F](ps: list[AcrQuicWire__QSent[F]], rs: list[tuple[int, int]], acc: list[AcrQuicWire__QSent[F]]) -> list[AcrQuicWire__QSent[F]]:
    if (ps is None):
        return acc
    else:
        return acr_quic_wire__acked_scan(tail(ps), rs, (
            cons(head(ps), acc)
            if al_truthy(acr_quic_wire__in_ranges(rs, acr_quic_wire__qsent_pn(head(ps))))
            else acc
        ))

# In-flight packets of the ascending disjoint ranges rs, each range prepended to acc in descending order.
# local
def acr_quic_wire__acked_ranges_loop[F](sent: AcrQuicWire__SentTree[F], rs: list[tuple[int, int]], acc: list[AcrQuicWire__QSent[F]]) -> list[AcrQuicWire__QSent[F]]:
    if (rs is None):
        return acc
    else:
        return acr_quic_wire__acked_ranges_loop(sent, tail(rs), acr_quic_wire__sn_range_desc(sent, tail(head(rs)), head(head(rs)), acc))

# In-flight packets the ACK ranges cover, in descending packet number order. Decoded ranges are disjoint
# and descending, so each costs one O(log n) range query plus the packets it acknowledges, never a pass
# over every packet in flight; any other range list (built only by local callers) is scanned in full.
def acr_quic_wire__acked_packets[F](sent: AcrQuicWire__SentTree[F], rs: list[tuple[int, int]]) -> list[AcrQuicWire__QSent[F]]:
    if al_truthy(acr_quic_wire__ranges_descending(rs)):
        return acr_quic_wire__acked_ranges_loop(sent, reverse(rs), None)
    else:
        return acr_quic_wire__acked_scan(reverse(acr_quic_wire__sn_all(sent, None)), rs, None)

# Packets of ps (in flight, numbered below la, descending) that cross the packet or time threshold, in
# the same order.
def acr_quic_wire__lost_packets[F](ps: list[AcrQuicWire__QSent[F]], la: int, cutoff: int, acc: list[AcrQuicWire__QSent[F]]) -> list[AcrQuicWire__QSent[F]]:
    if (ps is None):
        return reverse(acc)
    else:
        p = head(ps)
        return acr_quic_wire__lost_packets(tail(ps), la, cutoff, (
            cons(p, acc)
            if ((al_wrap((la - acr_quic_wire__qsent_pn(p))) >= 3) or (acr_quic_wire__qsent_time(p) <= cutoff))
            else acc
        ))

# Earliest non-negative deadline of ps (send time plus delay), else best.
def acr_quic_wire__loss_deadline_loop[F](ps: list[AcrQuicWire__QSent[F]], delay: int, best: int) -> int:
    if (ps is None):
        return best
    else:
        dl = al_wrap((acr_quic_wire__qsent_time(head(ps)) + delay))
        return acr_quic_wire__loss_deadline_loop(tail(ps), delay, (dl if ((dl >= 0) and ((best < 0) or (dl < best))) else best))

# Minimum of two deadlines where -1 means none.
def acr_quic_wire__dl_min(a: int, b: int) -> int:
    if (a < 0):
        return b
    elif (b < 0):
        return a
    elif (a < b):
        return a
    else:
        return b

# True for unidirectional stream ids.
def acr_quic_wire__uni_sid(sid: int) -> bool:
    return al_bool(al_num_eq((sid & 2), 2))

# True when a stream has bytes or a FIN waiting to be sent.
def acr_quic_wire__stream_sendable(st: AcrQuicWire__QStream) -> bool:
    return (
        (
            True
            if (al_len(acr_quic_wire__qstream_tx_buf(st)) > 0)
            else (
                al_bool((not al_truthy(acr_quic_wire__qstream_tx_fin_sent(st))))
                if al_truthy(acr_quic_wire__qstream_tx_fin(st))
                else None
            )
        )
        if (not al_truthy(acr_quic_wire__qstream_tx_reset(st)))
        else None
    )

# Remove sid from a pending accept queue, so a collected stream never stays queued and the queue
# stays bounded by the live stream map (itself bounded by MAX_STREAMS).
def acr_quic_wire__drop_sid(xs: list[int], sid: int, acc: list[int]) -> list[int]:
    if (xs is None):
        return reverse(acc)
    elif al_num_eq(head(xs), sid):
        return acr_quic_wire__drop_sid(tail(xs), sid, acc)
    else:
        return acr_quic_wire__drop_sid(tail(xs), sid, cons(head(xs), acc))

# Most PATH_RESPONSE frames queued at once; further PATH_CHALLENGEs are dropped until one is sent.
def acr_quic_wire__max_path_resps() -> int:
    return 8

# Sum of the packet numbers of ps.
def acr_quic_wire__pn_sum[F](ps: list[AcrQuicWire__QSent[F]], acc: int) -> int:
    if (ps is None):
        return acc
    else:
        return acr_quic_wire__pn_sum(tail(ps), al_wrap((acc + acr_quic_wire__qsent_pn(head(ps)))))

# Largest protected packet the send path builds (padded Initial with a 20-byte DCID), used to keep
# the anti-amplification check conservative.
def acr_quic_wire__max_pkt() -> int:
    return 1300

# Absolute deadline tmo milliseconds after now.
def acr_quic_wire__deadline_after(now: int, tmo: int) -> int:
    return al_wrap((now + al_wrap((acr_quic_wire__imax(0, tmo) * 1000000))))

# Most concurrently live server connections per listener.
def acr_quic_wire__max_server_conns() -> int:
    return 512

# Destination connection ID of a datagram's first packet, or "".
def acr_quic_wire__dgram_dcid(d: str) -> str:
    if (al_len(d) < 9):
        return ""
    elif al_num_eq((al_at(d, 0) & 128), 0):
        return al_sub(d, 1, 9)
    elif (al_wrap((6 + al_at(d, 5))) > al_len(d)):
        return ""
    else:
        return al_sub(d, 6, al_wrap((6 + al_at(d, 5))))

# Unique tag for correlating one call with its reply.
# !caps: !io
def acr_quic_wire__call_tag() -> int:
    return sys_time_ns()

