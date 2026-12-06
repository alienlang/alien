# [Alien pure view (python) | 197 fns, 16 structs | 54 effectful]
# effects: spawn=6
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

# export: quicconfig, quicidentity, quicconn, quiclistener, quicstats, qkeys, qhdr, qpacket, qframe, fpadding, fping, fack, fresetstream, fstopsending, fcrypto, fnewtoken, fstream, fmaxdata, fmaxstreamdata, fmaxstreams, fblocked, fnewconnid, fretireconnid, fpathchallenge, fpathresponse, fconnclose, fhandshakedone, qmsg, qreply, qrbool, qrint, qrdata, qrconn, qrinfo, make-quicconfig, quicconfig-alpn, quicconfig-drop-every, quicconfig-pub, quicidentity-seed, quicidentity-pub, make-qkeys, qkeys-key, qkeys-iv, qkeys-hp, qhdr-long, qhdr-ptype, qhdr-dcid, qhdr-scid, qhdr-token, qhdr-pnoff, qhdr-end, qpacket-pn, qpacket-payload, make-quicconn, quicconn-pid, quicconn-client, quiclistener-port, quicstats-state, quicstats-cwnd, quicstats-ssthresh, quicstats-bif, quicstats-sent, quicstats-recv, quicstats-lost, quicstats-retx, quicstats-dropped, quicstats-srtt-us, quicstats-peer-code, quicstats-local-code, quicstats-streams, quicstats-dcid, quic-hex, quic-unhex, quic-vlq-len, quic-vlq-encode, quic-vlq-decode, quic-vlq-decode-min, quic-pn-encode-len, quic-pn-decode, quic-encode-frame, quic-encode-frames, quic-decode-frames, quic-initial-secrets, quic-derive-keys, quic-derive-aes128-keys, quic-derive-keys-for, quic-protect-long, quic-protect-short, quic-parse-header, quic-unprotect, quic-new-identity, quic-server-config, quic-client-config, quic-config-with-drop, quic-config-with-windows, quic-listen, quic-listen-cipher, quic-listen-no-mig, quic-listener-port, quic-listener-conns, quic-accept, quic-accept-async, quic-listener-close, quic-pn-window-add, quic-pn-window-dup, quic-debug-frames, quic-debug-dgrams, quic-debug-acks, quic-debug-mig, quic-connect, quic-connect-cipher, quic-migrate, quic-open-stream, quic-stream-send, quic-stream-recv, quic-stream-reset, quic-accept-stream, quic-accept-stream-async, quic-close, quic-stats

import acr_net

import acr_tls as tls

import acr_supervisor as sup

import acr_quic_wire

import acr_quic_crypto as qc

import acr_quic_cc as qcc

# Lowercase hex encoding of a byte string, used by tests and diagnostics.
def acr_quic__quic_hex(s: str) -> str:
    return hex_loop(s, al_wrap((al_len(s) - 1)), None)

# Decode a hex string to bytes, or nil for odd length or invalid digits.
def acr_quic__quic_unhex(s: str) -> str | None:
    return unhex(s)

# Minimal encoded size of v in bytes (1, 2, 4 or 8).
def acr_quic__quic_vlq_len(v: int) -> int:
    return vlq_len(v)

# Minimal varint encoding of v, or nil when v is negative or above the fixnum ceiling.
def acr_quic__quic_vlq_encode(v: int) -> str | None:
    return vlq_encode(v)

# Decode a varint at off as (value . next-offset), or nil when truncated or overflowing.
def acr_quic__quic_vlq_decode(s: str, off: int) -> tuple[int, int] | None:
    return vlq_decode(s, off)

# Like quic-vlq-decode but also rejects non-minimal encodings (required for frame types).
def acr_quic__quic_vlq_decode_min(s: str, off: int) -> tuple[int, int] | None:
    return vlq_decode_min(s, off)

# Bytes needed to encode pn so the peer can recover it given our largest acknowledged packet.
def acr_quic__quic_pn_encode_len(pn: int, largest_acked: int) -> int:
    return pn_encode_len(pn, largest_acked)

# Recover a full packet number from its truncated nbits encoding (RFC 9000 Appendix A.3).
def acr_quic__quic_pn_decode(largest: int, truncated: int, nbits: int) -> int:
    return pn_decode(largest, truncated, nbits)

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
class AcrQuic__FNewConnId:
    seq: int
    retire: int
    cid: str
    token: str

@dataclass(frozen=True)
class AcrQuic__FRetireConnId:
    seq: int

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

AcrQuic__QFrame = AcrQuic__FPadding | AcrQuic__FPing | AcrQuic__FAck | AcrQuic__FResetStream | AcrQuic__FStopSending | AcrQuic__FCrypto | AcrQuic__FNewToken | AcrQuic__FStream | AcrQuic__FMaxData | AcrQuic__FMaxStreamData | AcrQuic__FMaxStreams | AcrQuic__FBlocked | AcrQuic__FNewConnId | AcrQuic__FRetireConnId | AcrQuic__FPathChallenge | AcrQuic__FPathResponse | AcrQuic__FConnClose | AcrQuic__FHandshakeDone

# Wire encoding of one frame; STREAM frames always carry an explicit length.
def acr_quic__quic_encode_frame(f: AcrQuic__QFrame) -> str:
    match f:
        case AcrQuic__FPadding(n):
            return zeros(n)
        case AcrQuic__FPing():
            return b1(1)
        case AcrQuic__FAck(delay, rs):
            return enc_ack(delay, rs)
        case AcrQuic__FResetStream(sid, code, fin):
            return (b1(4) + vlq(sid) + vlq(code) + vlq(fin))
        case AcrQuic__FStopSending(sid, code):
            return (b1(5) + vlq(sid) + vlq(code))
        case AcrQuic__FCrypto(off, d):
            return (b1(6) + vlq(off) + vlq(al_len(d)) + d)
        case AcrQuic__FNewToken(tk):
            return (b1(7) + vlq(al_len(tk)) + tk)
        case AcrQuic__FStream(sid, off, d, fin):
            return (b1((10 | ((4 if (off > 0) else 0) | (1 if al_truthy(fin) else 0)))) + vlq(sid) + (vlq(off) if (off > 0) else "") + vlq(al_len(d)) + d)
        case AcrQuic__FMaxData(n):
            return (b1(16) + vlq(n))
        case AcrQuic__FMaxStreamData(sid, n):
            return (b1(17) + vlq(sid) + vlq(n))
        case AcrQuic__FMaxStreams(bidi, n):
            return (b1((18 if al_truthy(bidi) else 19)) + vlq(n))
        case AcrQuic__FBlocked(kind, sid, n):
            if al_num_eq(kind, 21):
                return (b1(21) + vlq(sid) + vlq(n))
            else:
                return (b1(kind) + vlq(n))
        case AcrQuic__FNewConnId(seq, ret, cid, tok):
            return (b1(24) + vlq(seq) + vlq(ret) + b1(al_len(cid)) + cid + tok)
        case AcrQuic__FRetireConnId(seq):
            return (b1(25) + vlq(seq))
        case AcrQuic__FPathChallenge(d):
            return (b1(26) + d)
        case AcrQuic__FPathResponse(d):
            return (b1(27) + d)
        case AcrQuic__FConnClose(app, code, ft, reason):
            if al_truthy(app):
                return (b1(29) + vlq(code) + vlq(al_len(reason)) + reason)
            else:
                return (b1(28) + vlq(code) + vlq(ft) + vlq(al_len(reason)) + reason)
        case AcrQuic__FHandshakeDone():
            return b1(30)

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

# Decode an ACK frame body (ECN counts are parsed and discarded for type 0x03).
# local
def acr_quic__dec_ack(s: str, p: int, end: int, ecn: bool) -> tuple[AcrQuic__QFrame, int] | None:
    r = dec_ack_raw(s, p, end, ecn)
    if (r is None):
        return None
    else:
        return cons(AcrQuic__FAck(head(head(r)), tail(head(r))), tail(r))

# Decode a STREAM frame body using the OFF/LEN/FIN bits of its type byte.
# local
def acr_quic__dec_stream(s: str, p: int, end: int, ft: int) -> tuple[AcrQuic__QFrame, int] | None:
    r = dec_stream_raw(s, p, end, ft)
    if (r is None):
        return None
    else:
        meta = head(head(r))
        body = tail(head(r))
        return cons(AcrQuic__FStream(head(meta), tail(meta), head(body), tail(body)), tail(r))

# Decode a CONNECTION_CLOSE body (transport 0x1c carries the offending frame type).
# local
def acr_quic__dec_close(s: str, p: int, end: int, app: bool) -> tuple[AcrQuic__QFrame, int] | None:
    r = dec_close_raw(s, p, end, app)
    if (r is None):
        return None
    else:
        meta = head(head(r))
        return cons(AcrQuic__FConnClose(app, head(meta), tail(meta), tail(head(r))), tail(r))

# Decode a frame whose body is n varints, building it with mk.
# local
def acr_quic__dec_ints(s: str, p: int, end: int, n: int, mk: Callable[[list[int]], AcrQuic__QFrame]) -> tuple[AcrQuic__QFrame, int] | None:
    r = vlqs(s, p, end, n, None)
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
        if (not al_truthy(vlq_ok(s, p, end))):
            return None
        else:
            rs = dec_lenbytes(s, al_wrap((p + vlq_size_at(s, p))), end)
            if ((rs is None) or (vlq_at(s, p) > al_wrap((vlq_ceiling() - al_len(head(rs)))))):
                return None
            else:
                return cons(AcrQuic__FCrypto(vlq_at(s, p), head(rs)), tail(rs))
    elif al_num_eq(ft, 7):
        rs = dec_lenbytes(s, p, end)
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
        r = stream_count_at(s, p, end)
        if (r is None):
            return None
        else:
            return cons(AcrQuic__FMaxStreams(al_bool(al_num_eq(ft, 18)), head(r)), tail(r))
    elif al_num_eq(ft, 21):
        return acr_quic__dec_ints(s, p, end, 2, (lambda v: AcrQuic__FBlocked(21, nth(0, v), nth(1, v))))
    elif al_num_eq(ft, 20):
        return acr_quic__dec_ints(s, p, end, 1, (lambda v: AcrQuic__FBlocked(20, 0, nth(0, v))))
    elif (al_num_eq(ft, 22) or al_num_eq(ft, 23)):
        r = stream_count_at(s, p, end)
        if (r is None):
            return None
        else:
            return cons(AcrQuic__FBlocked(ft, 0, head(r)), tail(r))
    elif al_num_eq(ft, 24):
        r = dec_new_cid_raw(s, p, end)
        if (r is None):
            return None
        else:
            return cons(
                AcrQuic__FNewConnId(head(head(r)), tail(head(r)), head(head(tail(r))), tail(head(tail(r)))),
                tail(tail(r))
            )
    elif al_num_eq(ft, 25):
        if (not al_truthy(vlq_ok(s, p, end))):
            return None
        else:
            return cons(AcrQuic__FRetireConnId(vlq_at(s, p)), al_wrap((p + vlq_size_at(s, p))))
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
    elif (not al_truthy(vlq_ok(s, off, end))):
        return None
    else:
        ft = vlq_at(s, off)
        sz = vlq_size_at(s, off)
        if (not al_num_eq(sz, acr_quic__quic_vlq_len(ft))):
            return None
        elif al_num_eq(ft, 0):
            stop = zero_run(s, off, end)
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

# True when the keys can protect packets (16 B AES-128-GCM or 32 B ChaCha20-Poly1305).
# local
def acr_quic__keys_ok(k: AcrQuic__QKeys) -> bool:
    return (
        al_bool(al_num_eq(al_len(acr_quic__qkeys_key(k)), 16)) or
        al_bool(al_num_eq(al_len(acr_quic__qkeys_key(k)), 32))
    )

# Derive ChaCha20-Poly1305 packet keys from a traffic secret with the RFC 9001 labels.
def acr_quic__quic_derive_keys(secret: str) -> AcrQuic__QKeys:
    return acr_quic__make_qkeys(
        tls.hkdf_expand_label(secret, "quic key", "", 32),
        tls.hkdf_expand_label(secret, "quic iv", "", 12),
        tls.hkdf_expand_label(secret, "quic hp", "", 32)
    )

# Derive RFC 9001 AES-128-GCM packet keys (16-byte key/hp, 12-byte iv) for Initial and TLS_AES_128_GCM_SHA256.
def acr_quic__quic_derive_aes128_keys(secret: str) -> AcrQuic__QKeys:
    return acr_quic__make_qkeys(
        tls.hkdf_expand_label(secret, "quic key", "", 16),
        tls.hkdf_expand_label(secret, "quic iv", "", 12),
        tls.hkdf_expand_label(secret, "quic hp", "", 16)
    )

# Derive packet keys matching the negotiated TLS 1.3 cipher suite (0x1301 AES-128-GCM or 0x1303 ChaCha20).
def acr_quic__quic_derive_keys_for(cipher: int, secret: str) -> AcrQuic__QKeys:
    if al_num_eq(cipher, qc.cipher_chacha20_poly1305()):
        return acr_quic__quic_derive_keys(secret)
    else:
        return acr_quic__quic_derive_aes128_keys(secret)

# RFC 9001 Section 5.2 Initial secrets (client . server) for the client's original DCID.
def acr_quic__quic_initial_secrets(odcid: str) -> tuple[str, str]:
    init = tls.hkdf_extract(hexc("38762cf7f55934b34d179ae6a4c80cadccbb7f0a"), odcid)
    return cons(
        tls.hkdf_expand_label(init, "client in", "", 32),
        tls.hkdf_expand_label(init, "server in", "", 32)
    )

# Build a protected 1-RTT short header packet (spin and key phase bits zero).
def acr_quic__quic_protect_short(dcid: str, pn: int, largest_acked: int, payload: str, k: AcrQuic__QKeys) -> str:
    return qc.protect_short_raw(
        dcid,
        pn,
        largest_acked,
        payload,
        acr_quic__qkeys_key(k),
        acr_quic__qkeys_iv(k),
        acr_quic__qkeys_hp(k)
    )

# Build a protected long header packet; ptype 0 is Initial (with token) and 2 is Handshake.
def acr_quic__quic_protect_long(ptype: int, dcid: str, scid: str, token: str, pn: int, largest_acked: int, payload: str, k: AcrQuic__QKeys) -> str:
    return qc.protect_long_raw(
        ptype,
        dcid,
        scid,
        token,
        pn,
        largest_acked,
        payload,
        acr_quic__qkeys_key(k),
        acr_quic__qkeys_iv(k),
        acr_quic__qkeys_hp(k)
    )

# Parse the invariant and version 1 header fields of the first packet in s; short headers use
# short-dcid-len. Returns nil for malformed, Retry, 0-RTT-less version mismatches and truncation.
def acr_quic__quic_parse_header(s: str, short_dcid_len: int) -> AcrQuic__QHdr | None:
    r = parse_hdr_raw(s, short_dcid_len)
    if (r is None):
        return None
    else:
        return acr_quic__make_qhdr(
            hdrraw_long(r),
            hdrraw_ptype(r),
            hdrraw_dcid(r),
            hdrraw_scid(r),
            hdrraw_token(r),
            hdrraw_pnoff(r),
            hdrraw_end(r)
        )

# Remove header protection and authenticate the packet; nil on any failure, including nonzero
# reserved bits after unmasking and a short header Key Phase of 1 (key updates are not implemented).
def acr_quic__quic_unprotect(pkt: str, h: AcrQuic__QHdr, k: AcrQuic__QKeys, largest: int) -> AcrQuic__QPacket | None:
    r = qc.unprotect_raw(
        pkt,
        acr_quic__qhdr_pnoff(h),
        acr_quic__qhdr_end(h),
        acr_quic__qhdr_long(h),
        acr_quic__qkeys_key(k),
        acr_quic__qkeys_iv(k),
        acr_quic__qkeys_hp(k),
        largest
    )
    if (r is None):
        return None
    else:
        return acr_quic__make_qpacket(head(r), head(tail(r)), tail(tail(r)))

# Header protection removal and AEAD authentication leaving the reserved bits to the caller.
# local
def acr_quic__unprotect_any(pkt: str, h: AcrQuic__QHdr, k: AcrQuic__QKeys, largest: int) -> AcrQuic__QPacket | None:
    r = qc.unprotect_raw_any(
        pkt,
        acr_quic__qhdr_pnoff(h),
        acr_quic__qhdr_end(h),
        acr_quic__qhdr_long(h),
        acr_quic__qkeys_key(k),
        acr_quic__qkeys_iv(k),
        acr_quic__qkeys_hp(k),
        largest
    )
    if (r is None):
        return None
    else:
        return acr_quic__make_qpacket(head(r), head(tail(r)), tail(tail(r)))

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
    dcid: str

# Mailbox protocol of the QUIC endpoint (listener) and connection actors.
@dataclass(frozen=True)
class AcrQuic__QDgram:
    data: str
    ip: str
    port: int

@dataclass(frozen=True)
class AcrQuic__QDgrams:
    items: list[tuple[str, tuple[str, list[int]]]]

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
class AcrQuic__QMigrate:
    reply: Pid[AcrQuic__QReply]
    tag: int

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
class AcrQuic__QRegCids:
    conn: Pid[AcrQuic__QMsg]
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

AcrQuic__QMsg = AcrQuic__QDgram | AcrQuic__QDgrams | AcrQuic__QOpen | AcrQuic__QSend | AcrQuic__QRecv | AcrQuic__QReset | AcrQuic__QAcceptStream | AcrQuic__QWaitReady | AcrQuic__QClose | AcrQuic__QMigrate | AcrQuic__QInfo | AcrQuic__QConnUp | AcrQuic__QConnDown | AcrQuic__QRegCids | AcrQuic__QAccept | AcrQuic__QStop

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
    sent: Senttree[AcrQuic__QFrame]
    pending: list[AcrQuic__QFrame]
    crypto_tx: int
    crypto_rx: Chunktree
    crypto_rx_off: int
    crypto_buf: str
    tx: AcrQuic__QKeys
    rx: AcrQuic__QKeys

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
    streams: dict[int, Qstream]
    sendq: list[int]
    new_streams: list[int]
    flow: Qflow
    cc: Qcong
    cnt: Qcnt
    hs: Qhs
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
    path: qcc.Qpath
    cids: qcc.Qcids
    rd: Pid[AcrQuic__QMsg] | None

# Fresh packet number space with the given keys.
# local
def acr_quic__new_space(tx: AcrQuic__QKeys, rx: AcrQuic__QKeys) -> AcrQuic__QSpace:
    return acr_quic__make_qspace(0, -1, None, 0, None, -1, sntip(), None, 0, cktip(), 0, "", tx, rx)

# Build connection state; RFC 9001 Initial keys (AES-128-GCM) come from the client's original DCID.
# local
def acr_quic__new_conn(client: bool, fd: int, ip: str, port: int, dcid: str, scid: str, odcid: str, cfg: AcrQuic__QuicConfig, seed: str, now: int, endpoint: Pid[AcrQuic__QMsg] | None, cipher_pref: int, no_mig: bool, rd: Pid[AcrQuic__QMsg] | None) -> AcrQuic__QConn:
    secs = acr_quic__quic_initial_secrets(odcid)
    ck = acr_quic__quic_derive_aes128_keys(head(secs))
    sk = acr_quic__quic_derive_aes128_keys(tail(secs))
    priv = seed_bytes(seed, "x25519")
    ms = acr_quic__quicconfig_max_streams(cfg)
    flow = make_qflow(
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
        0,
        2,
        None,
        no_mig
    )
    hs = make_qhs(
        priv,
        tls.x25519_base(priv),
        seed_bytes(seed, "random"),
        "",
        "",
        "",
        "",
        "",
        (0 if al_truthy(client) else 10),
        qc.cipher_aes_128_gcm(),
        cipher_pref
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
        qcc.cubic_new_cong(),
        make_qcnt(0, 0, 0, 0, 0, 0),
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
        0,
        qcc.empty_path(seed_bytes(seed, "path-secret")),
        qcc.cids_init(scid),
        rd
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
    return al_wrap((imin(5000, acr_quic__quicconfig_idle_ms(acr_quic__qconn_cfg(c))) * 1000000))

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
        n = imin(900, al_wrap((al_len(data) - pos)))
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

# Discard space i (RFC 9001 Section 4.9): drop keys, queued frames and in-flight accounting.
# local
def acr_quic__discard_space(c: AcrQuic__QConn, i: int) -> AcrQuic__QConn:
    sp = acr_quic__cspace(c, i)
    sent = acr_quic__qspace_sent(sp)
    cc = acr_quic__qconn_cc(c)
    freed = sent_bytes(sn_all(sent, None), 0)
    return acr_quic__qconn_with_cc(
        acr_quic__cset(c, i, acr_quic__qspace_with_ack_pending(
            acr_quic__qspace_with_pending(
                acr_quic__qspace_with_sent(
                    acr_quic__qspace_with_rx(acr_quic__qspace_with_tx(sp, acr_quic__no_keys()), acr_quic__no_keys()),
                    sntip()
                ),
                None
            ),
            None
        )),
        qcong_with_bif(cc, imax(0, al_wrap((qcong_bif(cc) - freed))))
    )

# Record pn in the received ranges (keeping the 32 most recent) and raise the replay floor past evicted ranges.
def acr_quic__quic_pn_window_add(rs: list[tuple[int, int]], floor: int, pn: int) -> tuple[list[tuple[int, int]], int]:
    return pn_window_add(rs, floor, pn)

# True when pn must be ignored: already received or below the replay floor (RFC 9000 Section 12.3).
def acr_quic__quic_pn_window_dup(rs: list[tuple[int, int]], floor: int, pn: int) -> bool:
    return pn_window_dup(rs, floor, pn)

# Our RFC 9000 Section 18 transport parameters (the server also echoes original_destination_connection_id).
# local
def acr_quic__encode_tp(c: AcrQuic__QConn) -> str:
    cfg = acr_quic__qconn_cfg(c)
    return encode_tp_raw(
        acr_quic__qconn_client(c),
        acr_quic__qconn_odcid(c),
        acr_quic__qconn_scid(c),
        acr_quic__quicconfig_idle_ms(cfg),
        acr_quic__quicconfig_max_data(cfg),
        acr_quic__quicconfig_max_stream_data(cfg),
        acr_quic__quicconfig_max_streams(cfg),
        qflow_local_no_mig(acr_quic__qconn_flow(c))
    )

# Apply and authenticate the peer's transport parameters, failing the connection on any violation.
# local
def acr_quic__apply_peer_tp(c: AcrQuic__QConn, m: dict[int, str]) -> AcrQuic__QConn:
    fl = peer_tp_flow(
        m,
        acr_quic__qconn_flow(c),
        acr_quic__qconn_client(c),
        acr_quic__qconn_dcid(c),
        acr_quic__qconn_odcid(c)
    )
    if (fl is None):
        return acr_quic__fail(c, 8, "transport parameter error")
    else:
        return acr_quic__qconn_with_flow(c, fl)

# Start the client handshake by queueing a standard RFC 8446 TLS 1.3 ClientHello in the Initial space.
# local
def acr_quic__client_start(c: AcrQuic__QConn) -> AcrQuic__QConn:
    hs = acr_quic__qconn_hs(c)
    ch = qc.tls_build_ch(
        qhs_random(hs),
        qhs_pub(hs),
        acr_quic__quicconfig_alpn(acr_quic__qconn_cfg(c)),
        acr_quic__encode_tp(c),
        qhs_cipher_pref(hs)
    )
    return acr_quic__queue_crypto(acr_quic__qconn_with_hs(c, qhs_with_transcript(hs, ch)), 0, ch)

# Client: ServerHello -> cipher suite, X25519 secret, handshake keys.
# local
def acr_quic__cli_on_sh(c: AcrQuic__QConn, body: str, raw: str) -> AcrQuic__QConn:
    hs = acr_quic__qconn_hs(c)
    sh = qc.tls_parse_sh(body, qhs_cipher_pref(hs))
    if (sh is None):
        return acr_quic__fail(c, 306, "bad ServerHello")
    else:
        cipher = head(sh)
        shared = tls.x25519_scalarmult(qhs_priv(hs), tail(sh))
        if al_truthy(ct_eq(shared, zeros(32))):
            return acr_quic__fail(c, 303, "degenerate X25519 share")
        else:
            tr = (qhs_transcript(hs) + raw)
            sec = hs_secrets(shared, sha256(tr))
            hs2 = qhs_with_cipher(
                qhs_with_step(
                    qhs_with_s_hs(
                        qhs_with_c_hs(qhs_with_hs_secret(qhs_with_transcript(hs, tr), nth(0, sec)), nth(1, sec)),
                        nth(2, sec)
                    ),
                    1
                ),
                cipher
            )
            return acr_quic__install_keys(acr_quic__qconn_with_hs(c, hs2), 1, acr_quic__quic_derive_keys_for(cipher, nth(1, sec)), acr_quic__quic_derive_keys_for(cipher, nth(2, sec)))

# Client: EncryptedExtensions -> ALPN check and peer transport parameters.
# local
def acr_quic__cli_on_ee(c: AcrQuic__QConn, body: str, raw: str) -> AcrQuic__QConn:
    ee = qc.tls_parse_ee(body)
    if (ee is None):
        return acr_quic__fail(c, 306, "bad EncryptedExtensions")
    else:
        alpn = head(ee)
        tpm = decode_tp(tail(ee), 0, {})
        hs = acr_quic__qconn_hs(c)
        if (not al_equal(alpn, acr_quic__quicconfig_alpn(acr_quic__qconn_cfg(c)))):
            return acr_quic__fail(c, 376, "ALPN mismatch")
        elif (tpm is None):
            return acr_quic__fail(c, 8, "malformed transport parameters")
        else:
            return acr_quic__qconn_with_hs(
                acr_quic__apply_peer_tp(c, tpm),
                qhs_with_step(qhs_with_transcript(hs, (qhs_transcript(hs) + raw)), 2)
            )

# Client: Certificate (X.509 DER Ed25519) -> extract public key and verify pin.
# local
def acr_quic__cli_on_cert(c: AcrQuic__QConn, body: str, raw: str) -> AcrQuic__QConn:
    pin = acr_quic__quicconfig_pub(acr_quic__qconn_cfg(c))
    pub = qc.tls_parse_cert(body)
    hs = acr_quic__qconn_hs(c)
    if ((pub is None) or (not al_num_eq(al_len(pub), 32))):
        return acr_quic__fail(c, 298, "bad certificate")
    elif ((al_len(pin) > 0) and (not al_equal(pin, pub))):
        return acr_quic__fail(c, 298, "server key does not match pin")
    else:
        return acr_quic__qconn_with_hs(
            c,
            qhs_with_step(qhs_with_peer_key(qhs_with_transcript(hs, (qhs_transcript(hs) + raw)), pub), 3)
        )

# Client: CertificateVerify -> Ed25519 proof of possession over the transcript.
# local
def acr_quic__cli_on_cv(c: AcrQuic__QConn, body: str, raw: str) -> AcrQuic__QConn:
    hs = acr_quic__qconn_hs(c)
    th = sha256(qhs_transcript(hs))
    cv = qc.tls_parse_cv(body)
    if ((cv is None) or
        (not al_num_eq(head(cv), 2055)) or
        (not al_num_eq(al_len(tail(cv)), 64)) or
        (not al_truthy(tls.ed25519_verify(qhs_peer_key(hs), cv_content(th), tail(cv))))):
        return acr_quic__fail(c, 307, "CertificateVerify failed")
    else:
        return acr_quic__qconn_with_hs(c, qhs_with_step(qhs_with_transcript(hs, (qhs_transcript(hs) + raw)), 4))

# Client: server Finished -> 1-RTT keys, client Finished, Initial keys discarded after the flush.
# local
def acr_quic__cli_on_fin(c: AcrQuic__QConn, body: str, raw: str) -> AcrQuic__QConn:
    hs = acr_quic__qconn_hs(c)
    expect = finished_mac(qhs_s_hs(hs), sha256(qhs_transcript(hs)))
    if (not al_truthy(ct_eq(body, expect))):
        return acr_quic__fail(c, 307, "server Finished mismatch")
    else:
        tr = (qhs_transcript(hs) + raw)
        th = sha256(tr)
        aps = ap_secrets(qhs_hs_secret(hs), th)
        cfin = hs_wrap(20, finished_mac(qhs_c_hs(hs), th))
        cipher = qhs_cipher(hs)
        c1 = acr_quic__queue_crypto(acr_quic__qconn_with_hs(c, qhs_with_step(qhs_with_transcript(hs, tr), 5)), 1, cfin)
        c2 = acr_quic__install_keys(c1, 2, acr_quic__quic_derive_keys_for(cipher, head(aps)), acr_quic__quic_derive_keys_for(cipher, tail(aps)))
        return acr_quic__qconn_with_discard(acr_quic__qconn_with_state(c2, 1), (acr_quic__qconn_discard(c2) | 1))

# Server: ClientHello -> ServerHello, full server flight, handshake and 1-RTT keys.
# local
def acr_quic__srv_on_ch(c: AcrQuic__QConn, body: str, raw: str) -> AcrQuic__QConn:
    cfg = acr_quic__qconn_cfg(c)
    hs = acr_quic__qconn_hs(c)
    ch = qc.tls_parse_ch(body, acr_quic__quicconfig_alpn(cfg), qhs_cipher_pref(hs))
    if (not al_num_eq(qc.tlschparsed_err(ch), 0)):
        return acr_quic__fail(c, qc.tlschparsed_err(ch), "bad ClientHello")
    else:
        tpm = decode_tp(qc.tlschparsed_tp(ch), 0, {})
        shared = tls.x25519_scalarmult(qhs_priv(hs), qc.tlschparsed_peer_pub(ch))
        if (tpm is None):
            return acr_quic__fail(c, 8, "malformed transport parameters")
        elif al_truthy(ct_eq(shared, zeros(32))):
            return acr_quic__fail(c, 303, "degenerate X25519 share")
        else:
            return acr_quic__srv_flight(acr_quic__apply_peer_tp(c, tpm), hs, shared, ch, raw)

# Server flight after a valid ClientHello: ServerHello, EncryptedExtensions, Certificate,
# CertificateVerify and Finished with negotiated handshake and 1-RTT keys.
# local
def acr_quic__srv_flight(c0: AcrQuic__QConn, hs: Qhs, shared: str, ch: qc.Tlschparsed, raw: str) -> AcrQuic__QConn:
    if al_truthy(acr_quic__conn_done(c0)):
        return c0
    else:
        cfg = acr_quic__qconn_cfg(c0)
        cipher = qc.tlschparsed_cipher(ch)
        sh = qc.tls_build_sh(qhs_random(hs), qc.tlschparsed_session_id(ch), cipher, qhs_pub(hs))
        tr1 = (raw + sh)
        sec = hs_secrets(shared, sha256(tr1))
        ee = qc.tls_build_ee(qc.tlschparsed_alpn(ch), acr_quic__encode_tp(c0))
        cert = qc.tls_build_cert(qc.quic_ed25519_cert(acr_quic__quicconfig_seed(cfg), acr_quic__quicconfig_pub(cfg)))
        tr2 = (tr1 + ee + cert)
        cv = qc.tls_build_cv(tls.ed25519_sign(acr_quic__quicconfig_seed(cfg), cv_content(sha256(tr2))))
        tr3 = (tr2 + cv)
        sfin = hs_wrap(20, finished_mac(nth(2, sec), sha256(tr3)))
        tr4 = (tr3 + sfin)
        aps = ap_secrets(nth(0, sec), sha256(tr4))
        hs2 = qhs_with_cipher(
            qhs_with_step(
                qhs_with_s_hs(
                    qhs_with_c_hs(qhs_with_hs_secret(qhs_with_transcript(hs, tr4), nth(0, sec)), nth(1, sec)),
                    nth(2, sec)
                ),
                11
            ),
            cipher
        )
        c1 = acr_quic__queue_crypto(acr_quic__qconn_with_hs(c0, hs2), 0, sh)
        c2 = acr_quic__install_keys(c1, 1, acr_quic__quic_derive_keys_for(cipher, nth(2, sec)), acr_quic__quic_derive_keys_for(cipher, nth(1, sec)))
        c3 = acr_quic__queue_crypto(c2, 1, (ee + cert + cv + sfin))
        return acr_quic__install_keys(c3, 2, acr_quic__quic_derive_keys_for(cipher, tail(aps)), acr_quic__quic_derive_keys_for(cipher, head(aps)))

# Queue NEW_CONNECTION_ID frames for newly minted local spare CIDs.
# local
def acr_quic__queue_new_cids(c: AcrQuic__QConn, xs: list[tuple[int, tuple[str, str]]]) -> AcrQuic__QConn:
    if (xs is None):
        return c
    else:
        e = head(xs)
        return acr_quic__queue_new_cids(acr_quic__queue_frame(c, 2, AcrQuic__FNewConnId(head(e), 0, head(tail(e)), tail(tail(e)))), tail(xs))

# Server: client Finished -> established; HANDSHAKE_DONE + spare NEW_CONNECTION_IDs queued.
# local
def acr_quic__srv_on_fin(c: AcrQuic__QConn, body: str, raw: str) -> AcrQuic__QConn:
    hs = acr_quic__qconn_hs(c)
    expect = finished_mac(qhs_c_hs(hs), sha256(qhs_transcript(hs)))
    if (not al_truthy(ct_eq(body, expect))):
        return acr_quic__fail(c, 307, "client Finished mismatch")
    else:
        c1 = acr_quic__queue_frame(acr_quic__qconn_with_hs(c, qhs_with_step(hs, 12)), 2, AcrQuic__FHandshakeDone())
        n = imin(2, imax(0, al_wrap((qflow_peer_acl(acr_quic__qconn_flow(c1)) - 1))))
        r = qcc.cids_issue_local(acr_quic__qconn_cids(c1), qcc.qpath_secret(acr_quic__qconn_path(c1)), n)
        c2 = acr_quic__queue_new_cids(acr_quic__qconn_with_cids(c1, head(r)), tail(r))
        return acr_quic__qconn_with_discard(acr_quic__qconn_with_state(c2, 1), (acr_quic__qconn_discard(c2) | 2))

# Dispatch one complete handshake message by role, space and expected step.
# local
def acr_quic__hs_msg(c: AcrQuic__QConn, i: int, mt: int, body: str, raw: str) -> AcrQuic__QConn:
    step = qhs_step(acr_quic__qconn_hs(c))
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
        mlen = rd24(buf, 1)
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
        ins = reasm_insert(acr_quic__qspace_crypto_rx(sp), rxo, off, d, crypto_chunk_cap())
        if (not al_truthy(rxins_ok(ins))):
            return acr_quic__fail(c, 13, "too many CRYPTO fragments")
        else:
            sp2 = acr_quic__qspace_with_crypto_buf(
                acr_quic__qspace_with_crypto_rx_off(
                    acr_quic__qspace_with_crypto_rx(sp, rxins_chunks(ins)),
                    rxins_off(ins)
                ),
                bytes_concat(cons(acr_quic__qspace_crypto_buf(sp), rxins_data(ins)))
            )
            return acr_quic__hs_drive(acr_quic__cset(c, i, sp2), i)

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
                    al_truthy(qstream_tx_reset(acr_quic__qconn_streams(c).get(sid)))):
                    return acr_quic__live_frames(c, tail(fs), acc)
                else:
                    return acr_quic__live_frames(c, tail(fs), cons(f, acc))
            case _:
                return acr_quic__live_frames(c, tail(fs), cons(f, acc))

# Requeue the retransmittable frames of a lost packet ahead of other queued frames in space i.
# local
def acr_quic__requeue(c: AcrQuic__QConn, i: int, p: Qsent[AcrQuic__QFrame]) -> AcrQuic__QConn:
    fs = acr_quic__live_frames(c, acr_quic__retx_frames(qsent_frames(p), None), None)
    sp = acr_quic__cspace(c, i)
    cnt = acr_quic__qconn_cnt(c)
    return acr_quic__qconn_with_cnt(
        acr_quic__cset(c, i, acr_quic__qspace_with_pending(sp, append(fs, acr_quic__qspace_pending(sp)))),
        qcnt_with_retx(cnt, al_wrap((qcnt_retx(cnt) + al_len(fs))))
    )

# Process each newly acknowledged packet of space i, in descending packet number order.
# local
def acr_quic__ack_each(c: AcrQuic__QConn, i: int, ps: list[Qsent[AcrQuic__QFrame]], now: int) -> AcrQuic__QConn:
    if (ps is None):
        return c
    else:
        sp = acr_quic__cspace(c, i)
        p = head(ps)
        c1 = acr_quic__cset(c, i, acr_quic__qspace_with_sent(sp, sn_del(acr_quic__qspace_sent(sp), qsent_pn(p))))
        return acr_quic__ack_each(acr_quic__qconn_with_cc(c1, qcc.cubic_on_ack(acr_quic__qconn_cc(c1), p, now)), i, tail(ps), now)

# Declare packets lost: release in-flight bytes, requeue their frames and react once to congestion.
# local
def acr_quic__declare_lost(c: AcrQuic__QConn, i: int, ps: list[Qsent[AcrQuic__QFrame]], latest: int, now: int) -> AcrQuic__QConn:
    if (ps is None):
        return acr_quic__qconn_with_cc(c, qcc.cubic_on_loss(acr_quic__qconn_cc(c), latest, now))
    else:
        sp = acr_quic__cspace(c, i)
        p = head(ps)
        c1 = acr_quic__cset(c, i, acr_quic__qspace_with_sent(sp, sn_del(acr_quic__qspace_sent(sp), qsent_pn(p))))
        cc = acr_quic__qconn_cc(c1)
        cnt = acr_quic__qconn_cnt(c1)
        c2 = acr_quic__qconn_with_cnt(
            acr_quic__qconn_with_cc(c1, qcong_with_bif(cc, imax(0, al_wrap((qcong_bif(cc) - qsent_size(p)))))),
            qcnt_with_lost(cnt, al_wrap((qcnt_lost(cnt) + 1)))
        )
        return acr_quic__declare_lost(acr_quic__requeue(c2, i, p), i, tail(ps), imax(latest, qsent_time(p)), now)

# In-flight packets of space i numbered below its largest acknowledged packet, descending: the only
# candidates for loss and time-threshold deadlines.
# local
def acr_quic__below_largest_acked(sp: AcrQuic__QSpace) -> list[Any]:
    result = sn_range_desc(
        acr_quic__qspace_sent(sp),
        -1,
        al_wrap((acr_quic__qspace_largest_acked(sp) - 1)),
        None
    )
    assert al_truthy(qsent(acr_quic__qframe)), "ensures"
    return result

# Run packet- and time-threshold loss detection on space i.
# local
def acr_quic__detect_loss(c: AcrQuic__QConn, i: int, now: int) -> AcrQuic__QConn:
    sp = acr_quic__cspace(c, i)
    la = acr_quic__qspace_largest_acked(sp)
    if (la < 0):
        return c
    else:
        lost = lost_packets(
            acr_quic__below_largest_acked(sp),
            la,
            al_wrap((now - loss_delay(acr_quic__qconn_cc(c)))),
            None
        )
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
        acked = acked_packets(sent, rs)
        if (acked is None):
            return c
        else:
            c1 = acr_quic__ack_each(c, i, acked, now)
            lp = sn_get(sent, largest)
            c2 = (
                c1
                if (lp is None)
                else acr_quic__qconn_with_cc(
                    c1,
                    qcc.cubic_rtt_update(acr_quic__qconn_cc(c1), al_wrap((now - qsent_time(lp))))
                )
            )
            sp2 = acr_quic__cspace(c2, i)
            c3 = acr_quic__cset(c2, i, acr_quic__qspace_with_largest_acked(sp2, imax(largest, acr_quic__qspace_largest_acked(sp2))))
            c4 = acr_quic__qconn_with_cc(c3, qcong_with_pto_count(acr_quic__qconn_cc(c3), 0))
            return acr_quic__detect_loss(c4, i, now)

# Earliest time-threshold loss deadline for space i, or -1.
# local
def acr_quic__loss_deadline(c: AcrQuic__QConn, i: int) -> int:
    return loss_deadline_loop(
        acr_quic__below_largest_acked(acr_quic__cspace(c, i)),
        loss_delay(acr_quic__qconn_cc(c)),
        -1
    )

# PTO deadline for space i (backoff 2^pto-count), or -1 when nothing is in flight.
# local
def acr_quic__pto_deadline(c: AcrQuic__QConn, i: int) -> int:
    sp = acr_quic__cspace(c, i)
    ls = sn_tmax(acr_quic__qspace_sent(sp))
    if ((ls < 0) or (not al_truthy(acr_quic__keys_ok(acr_quic__qspace_tx(sp))))):
        return -1
    else:
        return al_wrap((ls + al_wrap((pto_period(acr_quic__qconn_cc(c), i) * al_wrap((1 << (imin(10, qcong_pto_count(acr_quic__qconn_cc(c))) & 63)))))))

# Earliest PTO deadline across spaces.
# local
def acr_quic__pto_any(c: AcrQuic__QConn) -> int:
    return dl_min(
        acr_quic__pto_deadline(c, 0),
        dl_min(acr_quic__pto_deadline(c, 1), acr_quic__pto_deadline(c, 2))
    )

# Requeue the oldest in-flight packet of space i as a probe (counted as lost, without a cwnd cut).
# local
def acr_quic__probe_space(c: AcrQuic__QConn, i: int) -> AcrQuic__QConn:
    sp = acr_quic__cspace(c, i)
    p = sn_min(acr_quic__qspace_sent(sp))
    if ((p is None) or (not al_truthy(acr_quic__keys_ok(acr_quic__qspace_tx(sp))))):
        return c
    else:
        c1 = acr_quic__cset(c, i, acr_quic__qspace_with_sent(sp, sn_drop_min(acr_quic__qspace_sent(sp))))
        cc = acr_quic__qconn_cc(c1)
        return acr_quic__requeue(acr_quic__qconn_with_cc(c1, qcong_with_bif(cc, imax(0, al_wrap((qcong_bif(cc) - qsent_size(p)))))), i, p)

# PTO expiry: back off and send up to two probe packets that bypass the congestion window.
# local
def acr_quic__on_pto(c: AcrQuic__QConn) -> AcrQuic__QConn:
    c1 = acr_quic__probe_space(acr_quic__probe_space(acr_quic__probe_space(c, 0), 1), 2)
    cc = acr_quic__qconn_cc(c1)
    return acr_quic__qconn_with_cc(
        c1,
        qcong_with_probes(qcong_with_pto_count(cc, al_wrap((qcong_pto_count(cc) + 1))), 2)
    )

# True when sid was initiated by this endpoint.
# local
def acr_quic__local_sid(c: AcrQuic__QConn, sid: int) -> bool:
    return al_bool(al_num_eq((sid & 1), (0 if al_truthy(acr_quic__qconn_client(c)) else 1)))

# Replace stream sid.
# local
def acr_quic__put_stream(c: AcrQuic__QConn, st: Qstream) -> AcrQuic__QConn:
    return acr_quic__qconn_with_streams(c, map_put(acr_quic__qconn_streams(c), qstream_id(st), st))

# Append sid to the round-robin send queue unless already present.
# local
def acr_quic__enqueue_send(c: AcrQuic__QConn, sid: int) -> AcrQuic__QConn:
    if al_truthy(member(sid, acr_quic__qconn_sendq(c))):
        return c
    else:
        return acr_quic__qconn_with_sendq(c, append(acr_quic__qconn_sendq(c), [sid]))

# Re-enqueue every stream with pending data (after a MAX_DATA credit increase).
# local
def acr_quic__enqueue_all(c: AcrQuic__QConn, ks: list[int]) -> AcrQuic__QConn:
    if (ks is None):
        return c
    else:
        return acr_quic__enqueue_all((
            acr_quic__enqueue_send(c, head(ks))
            if al_truthy(stream_sendable(acr_quic__qconn_streams(c).get(head(ks))))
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
                qflow_with_peer_uni_count(fl, al_wrap((to + 1)))
                if al_truthy(uni)
                else qflow_with_peer_bidi_count(fl, al_wrap((to + 1)))
            )
        )
    else:
        fl = acr_quic__qconn_flow(c)
        sid = al_wrap((al_wrap((from_ * 4)) + al_wrap(((1 if al_truthy(acr_quic__qconn_client(c)) else 0) + (2 if al_truthy(uni) else 0)))))
        st = new_stream(
            sid,
            (0 if al_truthy(uni) else qflow_peer_sd_bl(fl)),
            acr_quic__quicconfig_max_stream_data(acr_quic__qconn_cfg(c))
        )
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
        uni = uni_sid(sid)
        rx_done = al_or(
            (local if al_truthy(uni) else None),
            lambda: al_or(qstream_fin_delivered(st), lambda: al_bool((qstream_rx_reset(st) >= 0)))
        )
        tx_done = al_or(
            (al_bool((not al_truthy(local))) if al_truthy(uni) else None),
            lambda: al_or(
                qstream_tx_reset(st),
                lambda: (
                    al_bool(al_num_eq(al_len(qstream_tx_buf(st)), 0))
                    if al_truthy(qstream_tx_fin_sent(st))
                    else None
                )
            )
        )
        if (not (al_truthy(rx_done) and al_truthy(tx_done))):
            return c
        else:
            c1 = acr_quic__qconn_with_new_streams(
                acr_quic__qconn_with_streams(c, map_del(acr_quic__qconn_streams(c), sid)),
                drop_sid(acr_quic__qconn_new_streams(c), sid, None)
            )
            if al_truthy(local):
                return c1
            else:
                return acr_quic__credit_streams(c1, uni)

# Count a closed peer stream and raise MAX_STREAMS when half the window has been used.
# local
def acr_quic__credit_streams(c: AcrQuic__QConn, uni: bool) -> AcrQuic__QConn:
    r = flow_credit_streams(
        acr_quic__qconn_flow(c),
        acr_quic__quicconfig_max_streams(acr_quic__qconn_cfg(c)),
        uni
    )
    c1 = acr_quic__qconn_with_flow(c, head(r))
    if (tail(r) > 0):
        return acr_quic__queue_frame(c1, 2, AcrQuic__FMaxStreams(al_bool((not al_truthy(uni))), tail(r)))
    else:
        return c1

# Accept STREAM data for an existing stream with flow control and final size checks.
# local
def acr_quic__stream_rx(c: AcrQuic__QConn, sid: int, off: int, d: str, fin: bool) -> AcrQuic__QConn:
    r = stream_rx_step(acr_quic__qconn_streams(c).get(sid), acr_quic__qconn_flow(c), off, d, fin)
    if (streamrxres_err(r) >= 0):
        return acr_quic__fail(c, streamrxres_err(r), streamrxres_msg(r))
    else:
        return acr_quic__qconn_with_flow(acr_quic__put_stream(c, streamrxres_st(r)), streamrxres_fl(r))

# Validate a receive-side stream frame (STREAM, RESET_STREAM, STREAM_DATA_BLOCKED), implicitly opening peer streams.
# local
def acr_quic__recv_part_frame(c: AcrQuic__QConn, sid: int, what: str) -> AcrQuic__QConn:
    local = acr_quic__local_sid(c, sid)
    uni = uni_sid(sid)
    fl = acr_quic__qconn_flow(c)
    idx = (sid >> 2)
    if (al_truthy(local) and al_truthy(uni)):
        return acr_quic__fail(c, 5, (what + " on send-only stream"))
    elif (sid in acr_quic__qconn_streams(c)):
        return c
    elif al_truthy(local):
        if (idx < qflow_next_bidi(fl)):
            return c
        else:
            return acr_quic__fail(c, 5, (what + " on unopened stream"))
    else:
        cnt = (qflow_peer_uni_count(fl) if al_truthy(uni) else qflow_peer_bidi_count(fl))
        lim = (qflow_our_max_uni(fl) if al_truthy(uni) else qflow_our_max_bidi(fl))
        if (idx < cnt):
            return c
        elif (idx >= lim):
            return acr_quic__fail(c, 4, "stream limit exceeded")
        else:
            return acr_quic__open_peer_streams(c, uni, cnt, idx)

# Route a STREAM frame, opening peer streams implicitly and enforcing direction and limits.
# local
def acr_quic__on_stream(c: AcrQuic__QConn, sid: int, off: int, d: str, fin: bool) -> AcrQuic__QConn:
    c1 = acr_quic__recv_part_frame(c, sid, "STREAM")
    if (al_truthy(acr_quic__conn_done(c1)) or (not (sid in acr_quic__qconn_streams(c1)))):
        return c1
    else:
        return acr_quic__stream_rx(c1, sid, off, d, fin)

# RESET_STREAM from the peer: validate final size and flow limits (RFC 9000 Sections 4.5, 19.4),
# drop buffered data, return credit and collect the stream once both directions are done.
# local
def acr_quic__on_reset(c: AcrQuic__QConn, sid: int, code: int, final: int) -> AcrQuic__QConn:
    c1 = acr_quic__recv_part_frame(c, sid, "RESET_STREAM")
    if (al_truthy(acr_quic__conn_done(c1)) or (not (sid in acr_quic__qconn_streams(c1)))):
        return c1
    else:
        r = stream_reset_step(acr_quic__qconn_streams(c1).get(sid), acr_quic__qconn_flow(c1), code, final)
        if (streamresetres_err(r) >= 0):
            return acr_quic__fail(c1, streamresetres_err(r), streamresetres_msg(r))
        elif (streamresetres_credit(r) < 0):
            return c1
        else:
            st2 = streamresetres_st(r)
            c2 = acr_quic__qconn_with_flow(acr_quic__put_stream(c1, st2), streamresetres_fl(r))
            return acr_quic__maybe_gc(acr_quic__consume_credit(c2, st2, streamresetres_credit(r)), sid)

# Abandon sending on a stream with RESET_STREAM carrying the bytes already sent as final size.
# local
def acr_quic__reset_local(c: AcrQuic__QConn, sid: int, code: int) -> AcrQuic__QConn:
    if (not (sid in acr_quic__qconn_streams(c))):
        return c
    else:
        st = acr_quic__qconn_streams(c).get(sid)
        if (al_truthy(qstream_tx_reset(st)) or
            (al_truthy(uni_sid(sid)) and (not al_truthy(acr_quic__local_sid(c, sid))))):
            return c
        else:
            return acr_quic__maybe_gc(acr_quic__queue_frame(acr_quic__put_stream(c, qstream_with_tx_buf(qstream_with_tx_reset(st, True), "")), 2, AcrQuic__FResetStream(sid, code, qstream_tx_off(st))), sid)

# Apply a MAX_STREAM_DATA credit and wake the stream's sender.
# local
def acr_quic__on_max_stream_data(c: AcrQuic__QConn, sid: int, n: int) -> AcrQuic__QConn:
    if (not (sid in acr_quic__qconn_streams(c))):
        return c
    else:
        st = acr_quic__qconn_streams(c).get(sid)
        if (n <= qstream_tx_max(st)):
            return c
        else:
            c1 = acr_quic__put_stream(c, qstream_with_tx_max(st, n))
            if al_truthy(stream_sendable(st)):
                return acr_quic__enqueue_send(c1, sid)
            else:
                return c1

# Validate a STOP_SENDING or MAX_STREAM_DATA frame, both about our sending part of sid: a receive-only
# (peer unidirectional) stream or an unopened local stream is STREAM_STATE_ERROR (RFC 9000 Sections
# 19.5 and 19.10), and an unopened peer bidirectional stream is opened implicitly (Section 3.2).
# local
def acr_quic__send_part_frame(c: AcrQuic__QConn, sid: int, what: str) -> AcrQuic__QConn:
    local = acr_quic__local_sid(c, sid)
    uni = uni_sid(sid)
    fl = acr_quic__qconn_flow(c)
    idx = (sid >> 2)
    if (al_truthy(uni) and (not al_truthy(local))):
        return acr_quic__fail(c, 5, (what + " on receive-only stream"))
    elif (sid in acr_quic__qconn_streams(c)):
        return c
    elif al_truthy(local):
        if (idx < (qflow_next_uni(fl) if al_truthy(uni) else qflow_next_bidi(fl))):
            return c
        else:
            return acr_quic__fail(c, 5, (what + " on unopened stream"))
    elif (idx < qflow_peer_bidi_count(fl)):
        return c
    elif (idx >= qflow_our_max_bidi(fl)):
        return acr_quic__fail(c, 4, "stream limit exceeded")
    else:
        return acr_quic__open_peer_streams(c, None, qflow_peer_bidi_count(fl), idx)

# Answer a PATH_CHALLENGE by prepending its PATH_RESPONSE (O(1), sent first) while fewer than
# max-path-resps responses are queued.
# local
def acr_quic__on_path_challenge(c: AcrQuic__QConn, d: str) -> AcrQuic__QConn:
    if (acr_quic__qconn_path_resps(c) >= max_path_resps()):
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

# Validate DATA_BLOCKED, STREAM_DATA_BLOCKED and STREAMS_BLOCKED (RFC 9000 Sections 19.12..19.14).
# local
def acr_quic__on_blocked(c: AcrQuic__QConn, kind: int, sid: int) -> AcrQuic__QConn:
    if al_num_eq(kind, 21):
        return acr_quic__recv_part_frame(c, sid, "STREAM_DATA_BLOCKED")
    else:
        return c

# Queue RETIRE_CONNECTION_ID frames for sequence numbers retired by retire_prior_to.
# local
def acr_quic__queue_retires(c: AcrQuic__QConn, seqs: list[int]) -> AcrQuic__QConn:
    if (seqs is None):
        return c
    else:
        return acr_quic__queue_retires(acr_quic__queue_frame(c, 2, AcrQuic__FRetireConnId(head(seqs))), tail(seqs))

# Validate and apply a peer NEW_CONNECTION_ID frame (RFC 9000 Section 19.15).
# local
def acr_quic__on_new_conn_id(c: AcrQuic__QConn, seq: int, ret: int, cid: str, tok: str) -> AcrQuic__QConn:
    if ((seq < 1) or
        (ret < 0) or
        (ret > seq) or
        (al_len(cid) < 1) or
        (al_len(cid) > 20) or
        (not al_num_eq(al_len(tok), 16))):
        return acr_quic__fail(c, 7, "invalid NEW_CONNECTION_ID")
    else:
        r = qcc.cids_on_peer_new(acr_quic__qconn_cids(c), acr_quic__qconn_dcid(c), seq, ret, cid, tok)
        c1 = acr_quic__qconn_with_dcid(acr_quic__qconn_with_cids(c, head(r)), head(tail(r)))
        return acr_quic__queue_retires(c1, tail(tail(r)))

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
            if (n <= qflow_peer_max_data(fl)):
                return c
            else:
                return acr_quic__enqueue_all(acr_quic__qconn_with_flow(c, qflow_with_peer_max_data(fl, n)), map_keys(acr_quic__qconn_streams(c)))
        case AcrQuic__FMaxStreamData(sid, n):
            c1 = acr_quic__send_part_frame(c, sid, "MAX_STREAM_DATA")
            if al_truthy(acr_quic__conn_done(c1)):
                return c1
            else:
                return acr_quic__on_max_stream_data(c1, sid, n)
        case AcrQuic__FMaxStreams(bidi, n):
            fl = acr_quic__qconn_flow(c)
            lim = imin(n, max_stream_count())
            return acr_quic__qconn_with_flow(
                c,
                (
                    qflow_with_peer_max_bidi(fl, imax(lim, qflow_peer_max_bidi(fl)))
                    if al_truthy(bidi)
                    else qflow_with_peer_max_uni(fl, imax(lim, qflow_peer_max_uni(fl)))
                )
            )
        case AcrQuic__FBlocked(kind, sid, _):
            return acr_quic__on_blocked(c, kind, sid)
        case AcrQuic__FNewConnId(seq, ret, cid, tok):
            return acr_quic__on_new_conn_id(c, seq, ret, cid, tok)
        case AcrQuic__FRetireConnId(seq):
            r = qcc.cids_retire_local(acr_quic__qconn_cids(c), seq)
            if (not al_num_eq(tail(r), 0)):
                return acr_quic__fail(c, 10, "invalid RETIRE_CONNECTION_ID")
            else:
                return acr_quic__qconn_with_cids(c, head(r))
        case AcrQuic__FPathChallenge(d):
            return acr_quic__on_path_challenge(c, d)
        case AcrQuic__FPathResponse(d):
            if ((al_len(qcc.qpath_challenge(acr_quic__qconn_path(c))) > 0) and
                al_equal(d, qcc.qpath_challenge(acr_quic__qconn_path(c)))):
                return acr_quic__qconn_with_path(c, qcc.path_clear(acr_quic__qconn_path(c)))
            else:
                return c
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
    if al_truthy(reserved_set(acr_quic__qhdr_long(h), acr_quic__qpacket_first(up))):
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
                imax(pn, acr_quic__qspace_largest_rx(sp))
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
            acr_quic__qconn_with_cnt(c2, qcnt_with_recv(cnt, al_wrap((qcnt_recv(cnt) + 1)))),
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
    dcid_ok = al_or(
        qcc.cids_has_local(acr_quic__qconn_cids(c), dcid),
        lambda: (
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

# Find a PATH_RESPONSE matching want in fs.
# local
def acr_quic__has_path_resp(fs: list[AcrQuic__QFrame], want: str) -> bool:
    if (fs is None):
        return None
    else:
        match head(fs):
            case AcrQuic__FPathResponse(d):
                if al_equal(d, want):
                    return True
                else:
                    return acr_quic__has_path_resp(tail(fs), want)
            case _:
                return acr_quic__has_path_resp(tail(fs), want)

# Extract the first PATH_CHALLENGE token in fs, or "".
# local
def acr_quic__first_path_chal(fs: list[AcrQuic__QFrame]) -> str:
    if (fs is None):
        return ""
    else:
        match head(fs):
            case AcrQuic__FPathChallenge(d):
                return d
            case _:
                return acr_quic__first_path_chal(tail(fs))

# Handle an authenticated 1-RTT datagram from a new peer address (RFC 9000 Section 9):
# drop unauthenticated or replayed (duplicate PN) packets before touching candidate state, promote on
# matching PATH_RESPONSE (resetting CC/RTT on IP change per Section 9.4), else probe padded to 1200 B
# when the 3x anti-amplification budget allows (RFC 9000 Section 8.2.1).
# local
def acr_quic__on_mig_dgram(c: AcrQuic__QConn, d: str, ip: str, port: int, now: int) -> AcrQuic__QConn:
    if (not al_num_eq(acr_quic__qconn_state(c), 1)):
        return c
    else:
        h = acr_quic__quic_parse_header(d, 8)
        if ((h is None) or
            al_truthy(acr_quic__qhdr_long(h)) or
            (not al_truthy(qcc.cids_has_local(acr_quic__qconn_cids(c), acr_quic__qhdr_dcid(h)))) or
            (not al_truthy(acr_quic__keys_ok(acr_quic__qspace_rx(acr_quic__qconn_sp2(c)))))):
            return c
        else:
            sp2 = acr_quic__qconn_sp2(c)
            up = acr_quic__quic_unprotect(d, h, acr_quic__qspace_rx(sp2), acr_quic__qspace_largest_rx(sp2))
            if ((up is None) or
                al_truthy(acr_quic__quic_pn_window_dup(acr_quic__qspace_rx_ranges(sp2), acr_quic__qspace_rx_floor(sp2), acr_quic__qpacket_pn(up)))):
                return c
            else:
                fs = acr_quic__quic_decode_frames(acr_quic__qpacket_payload(up))
                if (fs is None):
                    return c
                else:
                    p0 = acr_quic__qconn_path(c)
                    if (al_equal(ip, qcc.qpath_ip(p0)) and
                        al_num_eq(port, qcc.qpath_port(p0)) and
                        (al_len(qcc.qpath_challenge(p0)) > 0) and
                        al_truthy(acr_quic__has_path_resp(fs, qcc.qpath_challenge(p0)))):
                        c1 = acr_quic__qconn_with_cc(
                            c,
                            qcc.cubic_on_path_change(acr_quic__qconn_cc(c), acr_quic__qconn_ip(c), ip)
                        )
                        return acr_quic__accept_packet(acr_quic__qconn_with_path(
                            acr_quic__qconn_with_port(acr_quic__qconn_with_ip(c1, ip), port),
                            qcc.path_clear(p0)
                        ), 2, h, up, now)
                    else:
                        p1 = qcc.path_start_probe(p0, ip, port, al_len(d), now)
                        chal = qcc.qpath_challenge(p1)
                        rchal = acr_quic__first_path_chal(fs)
                        pfs = (
                            [AcrQuic__FPathResponse(rchal), AcrQuic__FPathChallenge(chal)]
                            if (al_len(rchal) > 0)
                            else [AcrQuic__FPathChallenge(chal)]
                        )
                        pn = acr_quic__qspace_next_pn(sp2)
                        la = acr_quic__qspace_largest_acked(sp2)
                        raw = acr_quic__quic_encode_frames(pfs)
                        pl = (
                            pad_short_1200(raw, al_len(acr_quic__qconn_dcid(c)), pn, la)
                            if al_truthy(qcc.path_amp_ok(p1, 1200))
                            else raw
                        )
                        ppkt = acr_quic__quic_protect_short(acr_quic__qconn_dcid(c), pn, la, pl, acr_quic__qspace_tx(sp2))
                        ok = qcc.path_amp_ok(p1, al_len(ppkt))
                        p2 = (qcc.qpath_with_probe(qcc.path_add_tx(p1, al_len(ppkt)), ppkt) if al_truthy(ok) else p1)
                        c1 = (
                            acr_quic__cset(c, 2, acr_quic__qspace_with_next_pn(sp2, al_wrap((pn + 1))))
                            if al_truthy(ok)
                            else c
                        )
                        return acr_quic__accept_packet(acr_quic__qconn_with_path(c1, p2), 2, h, up, now)

# Entry point for a datagram from the network; closing connections answer with CONNECTION_CLOSE.
# local
def acr_quic__on_dgram(c: AcrQuic__QConn, d: str, ip: str, port: int, now: int) -> AcrQuic__QConn:
    if (not (al_equal(ip, acr_quic__qconn_ip(c)) and al_num_eq(port, acr_quic__qconn_port(c)))):
        return acr_quic__on_mig_dgram(c, d, ip, port, now)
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

# Process a batch of datagrams returned by udp-recv-batch.
# local
def acr_quic__on_dgrams(c: AcrQuic__QConn, ds: list[tuple[str, tuple[str, list[int]]]], now: int) -> AcrQuic__QConn:
    if (ds is None):
        return c
    else:
        it = head(ds)
        return acr_quic__on_dgrams(acr_quic__on_dgram(c, head(it), head(tail(it)), head(tail(tail(it))), now), tail(ds), now)

# Test hook: process frames as the payload of one packet in space i of a fresh connection (space 2
# starts established) and report (err-code close-space streams rx-data buffered-bytes chunks
# contiguous-offset accept-queue app-pending rx-max-data).
def acr_quic__quic_debug_frames(cfg: AcrQuic__QuicConfig, client: bool, i: int, fs: list[AcrQuic__QFrame]) -> list[int]:
    c0 = acr_quic__new_conn(client, -1, "", 0, "peerscid", "ourscid1", "origdcid", cfg, sha256("acr_quic debug"), 0, None, 0, None, None)
    c = acr_quic__frames_loop((acr_quic__qconn_with_state(c0, 1) if al_num_eq(i, 2) else c0), i, fs, 0)
    sp = acr_quic__cspace(c, i)
    cr = acr_quic__qspace_crypto_rx(sp)
    tot = stream_totals_map(acr_quic__qconn_streams(c), map_keys(acr_quic__qconn_streams(c)), 0, 0, 0)
    return [
        acr_quic__qconn_err_code(c),
        acr_quic__close_space(c),
        al_len(acr_quic__qconn_streams(c)),
        qflow_rx_data(acr_quic__qconn_flow(c)),
        al_wrap((nth(0, tot) + ck_bytes(cr))),
        al_wrap((nth(1, tot) + ck_count(cr))),
        al_wrap((nth(2, tot) + acr_quic__qspace_crypto_rx_off(sp))),
        al_len(acr_quic__qconn_new_streams(c)),
        al_len(acr_quic__qspace_pending(acr_quic__qconn_sp2(c))),
        qflow_rx_max_data(acr_quic__qconn_flow(c))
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
                qcnt_recv(acr_quic__qconn_cnt(c1))
            ],
            acc
        ))

# Test hook: run raw datagrams through the receive path of a fresh connection (scid "ourscid1",
# original DCID "origdcid", Initial keys only) and report (err-code ack-pending recv-count) of space i
# after each datagram.
def acr_quic__quic_debug_dgrams(cfg: AcrQuic__QuicConfig, client: bool, i: int, ds: list[str]) -> list[list[int]]:
    return acr_quic__debug_dgrams_loop(acr_quic__new_conn(client, -1, "", 0, "peerscid", "ourscid1", "origdcid", cfg, sha256("acr_quic debug"), 0, None, 0, None, None), i, ds, None)

# Packets pn, pn+step, ... below hi added to st: packet pn has 1000 + 50 * (pn mod 5) bytes, was sent at
# time 10 + pn and carries MAX_DATA pn.
# local
def acr_quic__debug_sent(pn: int, hi: int, step: int, st: Senttree[AcrQuic__QFrame]) -> Senttree[AcrQuic__QFrame]:
    if (pn >= hi):
        return st
    else:
        return acr_quic__debug_sent(al_wrap((pn + step)), hi, step, sn_put(
            st,
            make_qsent(
                pn,
                al_wrap((10 + pn)),
                al_wrap((1000 + al_wrap((50 * (pn % 5))))),
                [AcrQuic__FMaxData(pn)]
            )
        ))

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
        acr_quic__new_conn(None, -1, "", 0, "peerscid", "ourscid1", "origdcid", cfg, sha256("acr_quic debug"), 0, None, 0, None, None),
        1
    ), 2, k, k)
    sp = acr_quic__cspace(c0, 2)
    sent = acr_quic__debug_sent(0, n, imax(step, 1), sntip())
    c1 = acr_quic__qconn_with_cc(
        acr_quic__cset(c0, 2, acr_quic__qspace_with_next_pn(acr_quic__qspace_with_sent(sp, sent), n)),
        qcong_with_bif(acr_quic__qconn_cc(c0), sent_bytes(sn_all(sent, None), 0))
    )
    c = acr_quic__debug_ptos(acr_quic__frames_loop(c1, 2, fs, now), ptos)
    sp2 = acr_quic__cspace(c, 2)
    left = sn_all(acr_quic__qspace_sent(sp2), None)
    return [
        acr_quic__qconn_err_code(c),
        al_len(left),
        qcong_bif(acr_quic__qconn_cc(c)),
        acr_quic__qspace_largest_acked(sp2),
        qcong_cwnd(acr_quic__qconn_cc(c)),
        qcnt_lost(acr_quic__qconn_cnt(c)),
        al_len(acr_quic__qspace_pending(sp2)),
        pn_sum(left, 0),
        acr_quic__loss_deadline(c, 2),
        acr_quic__pto_deadline(c, 2),
        acr_quic__pending_digest(acr_quic__qspace_pending(sp2), 0, 0)
    ]

# Feed (dgram . (ip . port)) migration test datagrams into c.
# local
def acr_quic__debug_mig_loop(c: AcrQuic__QConn, ds: list[tuple[str, tuple[str, int]]], now: int) -> AcrQuic__QConn:
    if (ds is None):
        return c
    else:
        x = head(ds)
        return acr_quic__debug_mig_loop(acr_quic__on_dgram(c, head(x), head(tail(x)), tail(tail(x)), now), tail(ds), al_wrap((now + 1000)))

# Test hook: run 1-RTT migration datagrams against an established connection seeded with seed
# (peer 10.0.0.1:4433, cwnd=60000, srtt=20ms) and return (ip port cwnd srtt challenge probe-len).
def acr_quic__quic_debug_mig(cfg: AcrQuic__QuicConfig, seed: str, ds: list[tuple[str, tuple[str, int]]]) -> list[str]:
    k = acr_quic__quic_derive_keys(sha256("acr_quic debug mig"))
    cc0 = qcong_with_srtt(qcong_with_cwnd(qcc.cubic_new_cong(), 60000), 20000000)
    c0 = acr_quic__qconn_with_cc(
        acr_quic__install_keys(acr_quic__qconn_with_state(
            acr_quic__new_conn(None, -1, "10.0.0.1", 4433, "peerscid", "ourscid1", "origdcid", cfg, seed, 0, None, 0, None, None),
            1
        ), 2, k, k),
        cc0
    )
    c = acr_quic__debug_mig_loop(c0, ds, 1000)
    return [
        acr_quic__qconn_ip(c),
        str(acr_quic__qconn_port(c)),
        str(qcong_cwnd(acr_quic__qconn_cc(c))),
        str(qcong_srtt(acr_quic__qconn_cc(c))),
        qcc.qpath_challenge(acr_quic__qconn_path(c)),
        str(al_len(qcc.qpath_probe(acr_quic__qconn_path(c))))
    ]

# ACK frame for the received ranges of a space.
# local
def acr_quic__make_ack(sp: AcrQuic__QSpace) -> AcrQuic__QFrame:
    return AcrQuic__FAck(0, take_ranges(acr_quic__qspace_rx_ranges(sp), 16, None))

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
            buf = qstream_tx_buf(st)
            blen = al_len(buf)
            off = qstream_tx_off(st)
            hdr = al_wrap((3 + al_wrap((acr_quic__quic_vlq_len(sid) + acr_quic__quic_vlq_len(off)))))
            credit = imin(al_wrap((qstream_tx_max(st) - off)), al_wrap((qflow_peer_max_data(fl) - qflow_tx_data(fl))))
            n = imax(0, imin(imin(blen, credit), imin(1000, al_wrap((room - hdr)))))
            fin_now = (
                (al_bool((not al_truthy(qstream_tx_fin_sent(st)))) and al_bool(al_num_eq(n, blen)))
                if al_truthy(qstream_tx_fin(st))
                else None
            )
            if (al_truthy(qstream_tx_reset(st)) or (al_num_eq(n, 0) and (not al_truthy(fin_now)))):
                return acr_quic__fill_streams(acr_quic__qconn_with_sendq(c, rest), room, acc, al_wrap((tries + 1)))
            else:
                st2 = qstream_with_tx_fin_sent(
                    qstream_with_tx_off(qstream_with_tx_buf(st, al_sub(buf, n, blen)), al_wrap((off + n))),
                    al_or(qstream_tx_fin_sent(st), lambda: fin_now)
                )
                more = stream_sendable(st2)
                c1 = acr_quic__qconn_with_flow(
                    acr_quic__qconn_with_sendq(
                        acr_quic__put_stream(c, st2),
                        (append(rest, [sid]) if al_truthy(more) else rest)
                    ),
                    qflow_with_tx_data(fl, al_wrap((qflow_tx_data(fl) + n)))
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
        al_bool((qcong_probes(cc) > 0)) or
        al_bool((al_wrap((qcong_bif(cc) + 1200)) <= qcong_cwnd(cc)))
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
            imax(0, al_wrap((acr_quic__qconn_path_resps(c0) - acr_quic__count_path_resps(taken, 0))))
        )
        if (al_num_eq(i, 2) and al_num_eq(acr_quic__qconn_state(c), 1)):
            fr = acr_quic__fill_streams(c1, al_wrap((room - used)), None, 0)
            return cons(head(fr), append(ack, reverse(taken), reverse(tail(fr))))
        else:
            return cons(c1, append(ack, reverse(taken)))

# True when fs contains PATH_CHALLENGE or PATH_RESPONSE (must be padded to 1200 B per RFC 9000 Section 8.2.1).
# local
def acr_quic__has_path_frame(fs: list[AcrQuic__QFrame]) -> bool:
    if (fs is None):
        return None
    else:
        match head(fs):
            case AcrQuic__FPathChallenge(_):
                return True
            case AcrQuic__FPathResponse(_):
                return True
            case _:
                return acr_quic__has_path_frame(tail(fs))

# Protect frames as the next packet of space i and return (updated-conn . wire-packet-or-empty-if-dropped).
# local
def acr_quic__build_packet(c: AcrQuic__QConn, i: int, fs: list[AcrQuic__QFrame], now: int) -> tuple[AcrQuic__QConn, str]:
    sp = acr_quic__cspace(c, i)
    pn = acr_quic__qspace_next_pn(sp)
    la = acr_quic__qspace_largest_acked(sp)
    elic = acr_quic__frames_eliciting(fs)
    raw = acr_quic__quic_encode_frames(fs)
    payload = (pad_min(raw, 1162) if al_num_eq(i, 0) else (pad_short_1200(raw, al_len(acr_quic__qconn_dcid(c)), pn, la) if (al_num_eq(i, 2) and
        al_truthy(acr_quic__has_path_frame(fs)) and
        al_truthy(acr_quic__amp_ok(c, 1200))) else raw))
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
            al_bool(al_num_eq((qcnt_app_elic(cnt) % every), al_wrap((every - 1))))
        )
        if al_truthy(app)
        else None
    )
    cc = acr_quic__qconn_cc(c)
    sp2 = acr_quic__qspace_with_next_pn(
        (
            acr_quic__qspace_with_sent(
                sp,
                sn_put(acr_quic__qspace_sent(sp), make_qsent(pn, now, al_len(pkt), fs))
            )
            if al_truthy(elic)
            else sp
        ),
        al_wrap((pn + 1))
    )
    cc2 = (
        qcong_with_probes(
            qcong_with_bif(cc, al_wrap((qcong_bif(cc) + al_len(pkt)))),
            imax(0, al_wrap((qcong_probes(cc) - 1)))
        )
        if al_truthy(elic)
        else cc
    )
    cnt2 = qcnt_with_dropped(
        qcnt_with_app_elic(
            qcnt_with_sent(cnt, al_wrap((qcnt_sent(cnt) + 1))),
            al_wrap((qcnt_app_elic(cnt) + (1 if al_truthy(app) else 0)))
        ),
        al_wrap((qcnt_dropped(cnt) + (1 if al_truthy(drop) else 0)))
    )
    return cons(
        acr_quic__add_tx(acr_quic__qconn_with_cnt(acr_quic__qconn_with_cc(acr_quic__cset(c, i, sp2), cc2), cnt2), al_len(pkt)),
        ("" if al_truthy(drop) else pkt)
    )

# Transmit a reversed packet list: direct sendto for 1 packet, sendmmsg(2) batch for 2+.
# local
# !caps: !io
def acr_quic__tx_batch(c: AcrQuic__QConn, acc: list[str]) -> int:
    if (acc is None):
        return 0
    elif (tail(acc) is None):
        acr_net.acr_udp_send_to_opt(
            acr_quic__qconn_fd(c),
            acr_quic__qconn_ip(c),
            acr_quic__qconn_port(c),
            head(acc),
            0
        )
        return 1
    else:
        return acr_net.udp_send_batch(
            acr_quic__qconn_fd(c),
            acr_quic__qconn_ip(c),
            acr_quic__qconn_port(c),
            reverse(acc),
            0
        )

# Collect packets for space i up to burst cap and transmit them via sendmmsg(2) batching.
# local
# !caps: !io
def acr_quic__flush_batch(c: AcrQuic__QConn, i: int, now: int, n: int, lim: int, acc: list[str]) -> AcrQuic__QConn:
    if ((n >= lim) or
        (not al_truthy(acr_quic__keys_ok(acr_quic__qspace_tx(acr_quic__cspace(c, i))))) or
        (not al_truthy(acr_quic__amp_ok(c, max_pkt())))):
        acr_quic__tx_batch(c, acc)
        return c
    else:
        r = acr_quic__next_packet(c, i)
        fs = tail(r)
        if (fs is None):
            acr_quic__tx_batch(head(r), acc)
            return head(r)
        else:
            bp = acr_quic__build_packet(head(r), i, fs, now)
            return acr_quic__flush_batch(head(bp), i, now, al_wrap((n + 1)), lim, (cons(tail(bp), acc) if (al_len(tail(bp)) > 0) else acc))

# Send packets in space i honouring CUBIC paced burst cap and anti-amplification budget.
# local
# !caps: !io
def acr_quic__flush_space(c: AcrQuic__QConn, i: int, now: int, n: int) -> AcrQuic__QConn:
    return acr_quic__flush_batch(c, i, now, n, (qcc.cubic_burst_cap(acr_quic__qconn_cc(c)) if al_num_eq(i, 2) else 16), None)

# Send any pending migration PATH_CHALLENGE/PATH_RESPONSE probe to the candidate peer address.
# local
# !caps: !io
def acr_quic__flush_mig_probe(c: AcrQuic__QConn) -> AcrQuic__QConn:
    p = acr_quic__qconn_path(c)
    pkt = qcc.qpath_probe(p)
    if al_num_eq(al_len(pkt), 0):
        return c
    else:
        acr_net.acr_udp_send_to_opt(acr_quic__qconn_fd(c), qcc.qpath_ip(p), qcc.qpath_port(p), pkt, 0)
        return acr_quic__qconn_with_path(c, qcc.qpath_with_probe(p, ""))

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
        return acr_quic__apply_discards(acr_quic__flush_space(acr_quic__flush_space(acr_quic__flush_space(acr_quic__flush_mig_probe(c), 0, now, 0), 1, now, 0), 2, now, 0))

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
        pad_min(acr_quic__quic_encode_frame(f), 1162)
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

# Raise the stream and connection receive windows after the application consumed n bytes.
# local
def acr_quic__consume_credit(c: AcrQuic__QConn, st: Qstream, n: int) -> AcrQuic__QConn:
    cfg = acr_quic__qconn_cfg(c)
    r = flow_consume_credit(
        st,
        acr_quic__qconn_flow(c),
        acr_quic__quicconfig_max_stream_data(cfg),
        acr_quic__quicconfig_max_data(cfg),
        n
    )
    c1 = acr_quic__qconn_with_flow(acr_quic__put_stream(c, creditres_st(r)), creditres_fl(r))
    c2 = (
        acr_quic__queue_frame(c1, 2, AcrQuic__FMaxStreamData(qstream_id(st), creditres_smax(r)))
        if (creditres_smax(r) > 0)
        else c1
    )
    if (creditres_cmax(r) > 0):
        return acr_quic__queue_frame(c2, 2, AcrQuic__FMaxData(creditres_cmax(r)))
    else:
        return c2

# Deliver everything readable on stream sid.
# local
def acr_quic__read_ready(c: AcrQuic__QConn, sid: int) -> AcrQuic__RdRes:
    if (not (sid in acr_quic__qconn_streams(c))):
        return acr_quic__make_rdres(c, 2, "", None)
    else:
        st = acr_quic__qconn_streams(c).get(sid)
        fin = (
            al_bool((qstream_rx_fin(st) >= 0)) and
            al_bool(al_num_eq(qstream_rx_off(st), qstream_rx_fin(st)))
        )
        if (qstream_rx_reset(st) >= 0):
            return acr_quic__make_rdres(c, 2, "", None)
        elif (qstream_rx_ready_len(st) > 0):
            n = qstream_rx_ready_len(st)
            data = bytes_concat(reverse(qstream_rx_ready(st)))
            st2 = qstream_with_fin_delivered(qstream_with_rx_ready_len(qstream_with_rx_ready(st, None), 0), fin)
            c1 = acr_quic__consume_credit(c, st2, n)
            return acr_quic__make_rdres((acr_quic__maybe_gc(c1, sid) if al_truthy(fin) else c1), 1, data, fin)
        elif al_truthy(fin):
            return acr_quic__make_rdres(
                acr_quic__maybe_gc(acr_quic__put_stream(c, qstream_with_fin_delivered(st, True)), sid),
                1,
                "",
                True
            )
        elif (acr_quic__qconn_state(c) >= 2):
            return acr_quic__make_rdres(c, 2, "", None)
        elif (al_truthy(acr_quic__local_sid(c, sid)) and al_truthy(uni_sid(sid))):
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
            al_bool(al_num_eq(sn_count(acr_quic__qspace_sent(acr_quic__qconn_sp2(c))), 0))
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
        qcong_cwnd(cc),
        imin(qcong_ssthresh(cc), 1000000000),
        qcong_bif(cc),
        qcnt_sent(cnt),
        qcnt_recv(cnt),
        qcnt_lost(cnt),
        qcnt_retx(cnt),
        qcnt_dropped(cnt),
        al_wrap((qcong_srtt(cc) // 1000)),
        acr_quic__qconn_peer_code(c),
        acr_quic__qconn_local_code(c),
        acr_quic__stream_count(c),
        acr_quic__qconn_dcid(c)
    )

# Open a local stream if the peer's stream limit allows; returns (conn . sid or -1).
# local
def acr_quic__api_open(c: AcrQuic__QConn, bidi: bool) -> tuple[AcrQuic__QConn, int]:
    if (not al_num_eq(acr_quic__qconn_state(c), 1)):
        return cons(c, -1)
    else:
        r = flow_open_stream(
            acr_quic__qconn_flow(c),
            acr_quic__qconn_client(c),
            bidi,
            acr_quic__quicconfig_max_stream_data(acr_quic__qconn_cfg(c))
        )
        if (r is None):
            return cons(c, -1)
        else:
            return cons(acr_quic__qconn_with_flow(acr_quic__put_stream(c, tail(r)), head(r)), qstream_id(tail(r)))

# Buffer application data (and FIN) on a stream we may send on.
# local
def acr_quic__api_send(c: AcrQuic__QConn, sid: int, data: str, fin: bool) -> tuple[AcrQuic__QConn, bool]:
    if ((not (sid in acr_quic__qconn_streams(c))) or (not al_num_eq(acr_quic__qconn_state(c), 1))):
        return cons(c, None)
    else:
        st = acr_quic__qconn_streams(c).get(sid)
        if (al_truthy(qstream_tx_fin(st)) or
            al_truthy(qstream_tx_reset(st)) or
            (al_truthy(uni_sid(sid)) and (not al_truthy(acr_quic__local_sid(c, sid))))):
            return cons(c, None)
        else:
            return cons(
                acr_quic__enqueue_send(acr_quic__put_stream(c, qstream_with_tx_fin(qstream_with_tx_buf(st, (qstream_tx_buf(st) + data)), fin)), sid),
                True
            )

# Earliest pending-call deadline.
# local
def acr_quic__pend_deadline(ps: list[AcrQuic__QPend], best: int) -> int:
    if (ps is None):
        return best
    else:
        return acr_quic__pend_deadline(tail(ps), dl_min(best, acr_quic__qpend_deadline(head(ps))))

# Next timer deadline: loss, PTO, call deadlines, idle and handshake timeouts, close drain and linger.
# local
def acr_quic__next_deadline(c: AcrQuic__QConn) -> int:
    calls = acr_quic__pend_deadline(acr_quic__qconn_reads(c), acr_quic__pend_deadline(acr_quic__qconn_accepts(c), acr_quic__pend_deadline(acr_quic__qconn_readys(c), -1)))
    cr = acr_quic__qconn_close_req(c)
    crd = (-1 if (cr is None) else acr_quic__qpend_deadline(cr))
    if (acr_quic__qconn_state(c) >= 2):
        return dl_min(calls, acr_quic__qconn_linger(c))
    else:
        return dl_min(
            dl_min(calls, crd),
            dl_min(
                (
                    -1
                    if (al_truthy(acr_quic__qconn_client(c)) or (not al_num_eq(acr_quic__qconn_state(c), 0)))
                    else al_wrap((acr_quic__qconn_born(c) + acr_quic__hs_timeout_ns(c)))
                ),
                dl_min(
                    al_wrap((acr_quic__qconn_last_rx(c) + al_wrap((acr_quic__quicconfig_idle_ms(acr_quic__qconn_cfg(c)) * 1000000)))),
                    dl_min(
                        acr_quic__pto_any(c),
                        dl_min(
                            acr_quic__loss_deadline(c, 0),
                            dl_min(acr_quic__loss_deadline(c, 1), acr_quic__loss_deadline(c, 2))
                        )
                    )
                )
            )
        )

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
                        else cons(acr_quic__qconn_odcid(c2), qcc.cids_local_list(acr_quic__qconn_cids(c2)))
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
                case AcrQuic__QDgrams(ds):
                    return acr_quic__drain_dgrams(acr_quic__on_dgrams(c, ds, sys_time_ns()), al_wrap((n + al_len(ds))))

# Rebind the client UDP socket to a fresh ephemeral port and initiate RFC 9000 Section 9 active
# migration: refuse if peer sent disable_active_migration (0x0c) or no unused spare peer CID exists
# (Section 9.5), rotate DCID, retire the old CID, and send a padded PATH_CHALLENGE awaiting response.
# local
# !caps: (!io !actors)
def acr_quic__api_migrate(c: AcrQuic__QConn) -> tuple[AcrQuic__QConn, bool]:
    if ((not al_truthy(acr_quic__qconn_client(c))) or
        (not al_num_eq(acr_quic__qconn_state(c), 1)) or
        al_truthy(qflow_peer_no_mig(acr_quic__qconn_flow(c)))):
        return cons(c, None)
    else:
        popped = qcc.cids_pop_peer(acr_quic__qconn_cids(c))
        if (popped is None):
            return cons(c, None)
        else:
            v6 = al_bool((bytes_find_byte(acr_quic__qconn_ip(c), 0, 58) >= 0))
            b = acr_net.acr_udp_bind_opt(("::" if al_truthy(v6) else "0.0.0.0"), 0)
            if (b is None):
                return cons(c, None)
            else:
                nfd = head(b)
                me = self()
                nrd = spawn((lambda : acr_quic__reader_start(nfd, me)), None)
                _m = monitor(nrd)
                old_rd = acr_quic__qconn_rd(c)
                _cl = (True if (old_rd is None) else acr_quic__close_after_reader(old_rd, acr_quic__qconn_fd(c)))
                nt = qcc.path_next_token(acr_quic__qconn_path(c), acr_quic__qconn_ip(c), acr_quic__qconn_port(c))
                p1 = qcc.path_record_client_chal(head(nt), tail(nt), sys_time_ns())
                c1 = acr_quic__qconn_with_dcid(
                    acr_quic__qconn_with_cids(
                        acr_quic__qconn_with_path(acr_quic__qconn_with_rd(acr_quic__qconn_with_fd(c, nfd), nrd), p1),
                        head(popped)
                    ),
                    tail(tail(popped))
                )
                c2 = acr_quic__queue_frame(acr_quic__queue_frame(c1, 2, AcrQuic__FPathChallenge(tail(nt))), 2, AcrQuic__FRetireConnId(head(tail(popped))))
                return cons(c2, True)

# Synchronize newly issued or retired local CIDs with the endpoint's routing table before flushing.
# local
# !caps: !actors
def acr_quic__sync_ep_cids(c: AcrQuic__QConn) -> AcrQuic__QConn:
    ep = acr_quic__qconn_endpoint(c)
    cs = acr_quic__qconn_cids(c)
    if ((ep is None) or ((qcc.qcids_ep_reg(cs) is None) and (qcc.qcids_ep_unreg(cs) is None))):
        return c
    else:
        if (qcc.qcids_ep_reg(cs) is None):
            None
        else:
            send(ep, AcrQuic__QRegCids(self(), qcc.qcids_ep_reg(cs)))
        if (qcc.qcids_ep_unreg(cs) is None):
            None
        else:
            send(ep, AcrQuic__QConnDown(qcc.qcids_ep_unreg(cs)))
        return acr_quic__qconn_with_cids(c, qcc.cids_clear_ep(cs))

# Answer every pending call before the connection actor exits and close client reader/socket if owned.
# local
# !caps: (!io !actors)
def acr_quic__conn_exit(c: AcrQuic__QConn) -> str:
    acr_quic__service(c, al_wrap((sys_time_ns() + 1000000000000000)))
    rd = acr_quic__qconn_rd(c)
    if (al_truthy(acr_quic__qconn_client(c)) and (not (rd is None))):
        acr_quic__close_after_reader(rd, acr_quic__qconn_fd(c))
    return sym("closed")

# After any event: close handling, endpoint CID sync, transmission, call servicing, then wait.
# local
# !caps: (!io !actors)
def acr_quic__conn_step(c: AcrQuic__QConn) -> str:
    now = sys_time_ns()
    c1 = acr_quic__sync_ep_cids(acr_quic__check_close(c, now))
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
        else imax(0, imin(60000, al_wrap((al_wrap((al_wrap((dl - now)) + 999999)) // 1000000))))
    )
    __xar_msg = recv_timeout(ms)  # recv-match
    if __xar_msg is None:
        return acr_quic__conn_step(acr_quic__on_timer(c, sys_time_ns()))
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrQuic__QDgram(d, ip, port):
                return acr_quic__conn_step(acr_quic__drain_dgrams(acr_quic__on_dgram(c, d, ip, port, sys_time_ns()), 0))
            case AcrQuic__QDgrams(ds):
                return acr_quic__conn_step(acr_quic__drain_dgrams(acr_quic__on_dgrams(c, ds, sys_time_ns()), 0))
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
                        [acr_quic__make_qpend(reply, tag, sid, deadline_after(sys_time_ns(), tmo))]
                    )
                ))
            case AcrQuic__QReset(reply, tag, sid, code):
                ok = (
                    al_bool(al_num_eq(acr_quic__qconn_state(c), 1)) and
                    (
                        al_bool((sid in acr_quic__qconn_streams(c))) and
                        al_bool((not (al_truthy(uni_sid(sid)) and (not al_truthy(acr_quic__local_sid(c, sid))))))
                    )
                )
                send(reply, AcrQuic__QRBool(tag, ok))
                return acr_quic__conn_step((acr_quic__reset_local(c, sid, code) if al_truthy(ok) else c))
            case AcrQuic__QAcceptStream(reply, tag, tmo):
                return acr_quic__conn_step(acr_quic__qconn_with_accepts(
                    c,
                    append(
                        acr_quic__qconn_accepts(c),
                        [acr_quic__make_qpend(reply, tag, -1, deadline_after(sys_time_ns(), tmo))]
                    )
                ))
            case AcrQuic__QWaitReady(reply, tag, tmo):
                return acr_quic__conn_step(acr_quic__qconn_with_readys(
                    c,
                    append(
                        acr_quic__qconn_readys(c),
                        [acr_quic__make_qpend(reply, tag, -1, deadline_after(sys_time_ns(), tmo))]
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
                                acr_quic__make_qpend(reply, tag, -1, deadline_after(sys_time_ns(), 2000))
                            ),
                            code
                        ),
                        reason
                    ))
            case AcrQuic__QMigrate(reply, tag):
                r = acr_quic__api_migrate(c)
                send(reply, AcrQuic__QRBool(tag, tail(r)))
                return acr_quic__conn_step(head(r))
            case AcrQuic__QInfo(reply, tag):
                send(reply, AcrQuic__QRInfo(tag, acr_quic__stats_of(c)))
                return acr_quic__conn_loop(c)
            case _:
                return acr_quic__conn_loop(c)

# Forward batched datagrams from the UDP socket via recvmmsg(2) until the owner exits or kills the reader.
# local
# !caps: (!io !actors)
def acr_quic__reader_loop(fd: int, target: Pid[AcrQuic__QMsg]) -> str:
    batch = acr_net.udp_recv_batch(fd, 4096, 16, 100)
    if (batch is None):
        None
    elif (tail(batch) is None):
        r = head(batch)
        send(target, AcrQuic__QDgram(head(r), head(tail(r)), head(tail(tail(r)))))
    else:
        send(target, AcrQuic__QDgrams(batch))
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

# Client connection actor: own the UDP socket and reader, run the connection (conn-exit closes socket/reader).
# local
# !caps: (!io !actors)
def acr_quic__client_actor(fd: int, ip: str, port: int, cfg: AcrQuic__QuicConfig, seed: str, cipher_pref: int) -> str:
    me = self()
    rd = spawn((lambda : acr_quic__reader_start(fd, me)), None)
    _m = monitor(rd)
    dcid = al_sub((seed_bytes(seed, "dcid")), 0, 8)
    scid = al_sub((seed_bytes(seed, "scid")), 0, 8)
    c = acr_quic__new_conn(True, fd, ip, port, dcid, scid, dcid, cfg, seed, sys_time_ns(), None, cipher_pref, None, rd)
    return acr_quic__conn_step(acr_quic__client_start(c))

# Server connection actor: created by the endpoint for a new client Initial.
# local
# !caps: (!io !actors)
def acr_quic__server_actor(fd: int, ip: str, port: int, peer_scid: str, odcid: str, scid: str, cfg: AcrQuic__QuicConfig, seed: str, ep: Pid[AcrQuic__QMsg], cipher_pref: int, no_mig: bool) -> str:
    return acr_quic__conn_loop(acr_quic__new_conn(None, fd, ip, port, peer_scid, scid, odcid, cfg, seed, sys_time_ns(), ep, cipher_pref, no_mig, None))

# Listener state: socket, routing table DCID -> connection, monitored live server connection actors,
# accept queue, waiters, optional TLS 1.3 cipher preference and disable_active_migration flag.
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
    cipher_pref: int
    no_mig: bool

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

# True when a new connection's first packet authenticates under RFC 9001 AES-128-GCM Initial keys
# of its DCID and carries CRYPTO data; checked before any actor or routing entry exists.
# local
def acr_quic__initial_ok(d: str, h: AcrQuic__QHdr) -> bool:
    k = acr_quic__quic_derive_aes128_keys(head(acr_quic__quic_initial_secrets(acr_quic__qhdr_dcid(h))))
    up = acr_quic__quic_unprotect(d, h, k, -1)
    fs = (None if (up is None) else acr_quic__quic_decode_frames(acr_quic__qpacket_payload(up)))
    return (acr_quic__has_crypto(fs) if (not (fs is None)) else None)

# Route a datagram to its connection, or create a server connection for a new Initial only after
# the packet authenticated (junk never allocates an actor or a routing entry).
# local
# !caps: (!io !actors !fs-ro)
def acr_quic__ep_route(ep: AcrQuic__QEp, d: str, ip: str, port: int) -> AcrQuic__QEp:
    dcid = dgram_dcid(d)
    conns = acr_quic__qep_conns(ep)
    if (dcid in conns):
        send(conns.get(dcid), AcrQuic__QDgram(d, ip, port))
        return ep
    elif ((not (acr_quic__qep_stopping(ep) is None)) or
        (al_len(d) < 1200) or
        (al_len(acr_quic__qep_live(ep)) >= max_server_conns())):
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
            seed = random_seed()
            scid = al_sub((seed_bytes(seed, "scid")), 0, 8)
            me = self()
            fd = acr_quic__qep_fd(ep)
            cfg = acr_quic__qep_cfg(ep)
            cp = acr_quic__qep_cipher_pref(ep)
            nm = acr_quic__qep_no_mig(ep)
            pscid = acr_quic__qhdr_scid(h)
            pid = spawn(
                (lambda : acr_quic__server_actor(fd, ip, port, pscid, dcid, scid, cfg, seed, me, cp, nm)),
                None
            )
            monitor(pid)
            send(pid, AcrQuic__QDgram(d, ip, port))
            return acr_quic__qep_with_live(
                acr_quic__qep_with_conns(ep, map_put(map_put(conns, dcid, pid), scid, pid)),
                map_put(acr_quic__qep_live(ep), pid, 1)
            )

# Route a batch of datagrams returned by udp-recv-batch.
# local
# !caps: (!io !actors !fs-ro)
def acr_quic__ep_route_batch(ep: AcrQuic__QEp, ds: list[tuple[str, tuple[str, list[int]]]]) -> AcrQuic__QEp:
    if (ds is None):
        return ep
    else:
        it = head(ds)
        return acr_quic__ep_route_batch(acr_quic__ep_route(ep, head(it), head(tail(it)), head(tail(tail(it)))), tail(ds))

# A server connection actor exited: forget it, remove it from the ready queue and drop its routing keys.
# local
def acr_quic__ep_down(ep: AcrQuic__QEp, p: Pid[AcrQuic__QMsg]) -> AcrQuic__QEp:
    conns = acr_quic__qep_conns(ep)
    live = acr_quic__qep_live(ep)
    return acr_quic__qep_with_ready(
        acr_quic__qep_with_live(
            acr_quic__qep_with_conns(ep, map_del_keys(conns, map_keys_for(conns, map_keys(conns), p, None))),
            (map_del(live, p) if (p in live) else live)
        ),
        list_drop_eq(acr_quic__qep_ready(ep), p, None)
    )

# Remove routing entries of a closed connection.
# local
def acr_quic__ep_forget(conns: dict[str, Pid[AcrQuic__QMsg]], cids: list[str]) -> dict[str, Pid[AcrQuic__QMsg]]:
    return map_del_keys(conns, cids)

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
    dl = dl_min(
        acr_quic__pend_deadline(acr_quic__qep_waiters(ep), -1),
        (-1 if (st is None) else acr_quic__qpend_deadline(st))
    )
    ms = (
        60000
        if (dl < 0)
        else imax(0, imin(60000, al_wrap((al_wrap((al_wrap((dl - now)) + 999999)) // 1000000))))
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
                    deadline_after(now, 2000)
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
                case AcrQuic__QDgrams(ds):
                    return acr_quic__ep_loop(acr_quic__ep_route_batch(ep, ds), rd)
                case AcrQuic__QConnUp(p):
                    return acr_quic__ep_loop(acr_quic__ep_service(acr_quic__qep_with_ready(ep, append(acr_quic__qep_ready(ep), [p])), acr_quic__qep_waiters(ep), None, sys_time_ns()), rd)
                case AcrQuic__QConnDown(cids):
                    return acr_quic__ep_loop(acr_quic__qep_with_conns(ep, acr_quic__ep_forget(acr_quic__qep_conns(ep), cids)), rd)
                case AcrQuic__QRegCids(p, cids):
                    return acr_quic__ep_loop((
                        acr_quic__qep_with_conns(ep, map_put_val(acr_quic__qep_conns(ep), cids, p))
                        if (p in acr_quic__qep_live(ep))
                        else ep
                    ), rd)
                case [_xa_m0, p, _] if _xa_m0 == sym("down"):
                    return acr_quic__ep_loop(acr_quic__ep_down(ep, p), rd)
                case AcrQuic__QInfo(reply, tag):
                    send(reply, AcrQuic__QRInt(tag, al_len(acr_quic__qep_live(ep))))
                    return acr_quic__ep_loop(ep, rd)
                case AcrQuic__QAccept(reply, tag, tmo):
                    t1 = sys_time_ns()
                    return acr_quic__ep_loop(acr_quic__ep_service(ep, append(acr_quic__qep_waiters(ep), [acr_quic__make_qpend(reply, tag, -1, deadline_after(t1, tmo))]), None, t1), rd)
                case AcrQuic__QStop(reply, tag):
                    if (not (acr_quic__qep_stopping(ep) is None)):
                        send(reply, AcrQuic__QRBool(tag, None))
                        return acr_quic__ep_loop(ep, rd)
                    else:
                        acr_quic__ep_close_all(map_keys(acr_quic__qep_live(ep)), None)
                        return acr_quic__ep_loop(acr_quic__qep_with_stopping(
                            ep,
                            acr_quic__make_qpend(reply, tag, -1, deadline_after(sys_time_ns(), 3000))
                        ), rd)
                case _:
                    return acr_quic__ep_loop(ep, rd)

# Endpoint actor entry: spawn the socket reader, then serve.
# local
# !caps: (!io !actors !fs-ro)
def acr_quic__ep_start(fd: int, port: int, cfg: AcrQuic__QuicConfig, cipher_pref: int, no_mig: bool) -> str:
    me = self()
    rd = spawn((lambda : acr_quic__reader_start(fd, me)), None)
    monitor(rd)
    return acr_quic__ep_loop(acr_quic__make_qep(fd, port, cfg, {}, {}, None, None, None, 0, cipher_pref, no_mig), rd)

# Bind a UDP socket on host:port and start a QUIC listener with optional cipher preference and disable_active_migration.
# local
# !caps: (!io !actors !fs-ro)
def acr_quic__listen_opts(host: str, port: int, cfg: AcrQuic__QuicConfig, cipher_pref: int, no_mig: bool) -> AcrQuic__QuicListener | None:
    b = acr_net.acr_udp_bind_opt(host, port)
    if (b is None):
        return None
    else:
        fd = head(b)
        p = tail(b)
        pid = spawn((lambda : acr_quic__ep_start(fd, p, cfg, cipher_pref, no_mig)), None)
        return acr_quic__make_quiclistener(pid, p, fd)

# Bind a UDP socket on host:port and start a QUIC listener with an optional TLS 1.3 cipher preference.
# !caps: (!io !actors !fs-ro)
def acr_quic__quic_listen_cipher(host: str, port: int, cfg: AcrQuic__QuicConfig, cipher_pref: int) -> AcrQuic__QuicListener | None:
    return acr_quic__listen_opts(host, port, cfg, cipher_pref, None)

# Bind a UDP socket on host:port and start a QUIC listener advertising disable_active_migration (0x0c).
# !caps: (!io !actors !fs-ro)
def acr_quic__quic_listen_no_mig(host: str, port: int, cfg: AcrQuic__QuicConfig) -> AcrQuic__QuicListener | None:
    return acr_quic__listen_opts(host, port, cfg, 0, True)

# Bind a UDP socket on host:port (port 0 picks an ephemeral port) and start a QUIC listener.
# !caps: (!io !actors !fs-ro)
def acr_quic__quic_listen(host: str, port: int, cfg: AcrQuic__QuicConfig) -> AcrQuic__QuicListener | None:
    return acr_quic__quic_listen_cipher(host, port, cfg, 0)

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
    tag = call_tag()
    acr_quic__quic_accept_async(l, tag, tmo)
    return acr_quic__quic_await(tag, al_wrap((tmo + 5000)), AcrQuic__QRConn(tg, p), (acr_quic__make_quicconn(p, None) if al_truthy(pidp(p)) else None), None)

# Number of live server connection actors of a listener (handshaking, established or lingering),
# or -1 when the listener does not answer.
# !caps: (!io !actors)
def acr_quic__quic_listener_conns(l: AcrQuic__QuicListener) -> int:
    tag = call_tag()
    send(acr_quic__quiclistener_pid(l), AcrQuic__QInfo(self(), tag))
    return acr_quic__quic_await(tag, 5000, AcrQuic__QRInt(tg, v), v, -1)

# Close every connection of the listener, stop it and release its socket; true only when every
# connection actor and the reader confirmed their exit before the socket was closed.
# !caps: (!io !actors)
def acr_quic__quic_listener_close(l: AcrQuic__QuicListener) -> bool:
    tag = call_tag()
    send(acr_quic__quiclistener_pid(l), AcrQuic__QStop(self(), tag))
    return acr_quic__quic_await(tag, 60000, AcrQuic__QRBool(tg, ok), ok, None)

# Connect to host:port with an optional TLS 1.3 cipher preference (0 default, 0x1301 AES-128-GCM, 0x1303 ChaCha20).
# !caps: (!io !actors !fs-ro)
def acr_quic__quic_connect_cipher(host: str, port: int, cfg: AcrQuic__QuicConfig, tmo: int, cipher_pref: int) -> AcrQuic__QuicConn | None:
    ip = ("127.0.0.1" if al_equal(host, "localhost") else host)
    v6 = al_bool((bytes_find_byte(ip, 0, 58) >= 0))
    b = acr_net.acr_udp_bind_opt(("::" if al_truthy(v6) else "0.0.0.0"), 0)
    if (b is None):
        return None
    else:
        fd = head(b)
        seed = random_seed()
        pid = spawn((lambda : acr_quic__client_actor(fd, ip, port, cfg, seed, cipher_pref)), None)
        tag = call_tag()
        send(pid, AcrQuic__QWaitReady(self(), tag, tmo))
        ok = acr_quic__quic_await(tag, al_wrap((tmo + 5000)), AcrQuic__QRBool(tg, ok), ok, None)
        if al_truthy(ok):
            return acr_quic__make_quicconn(pid, True)
        else:
            ctag = call_tag()
            acr_quic__call_bool(acr_quic__make_quicconn(pid, True), AcrQuic__QClose(self(), ctag, 0, "connect failed"), ctag, 3000)
            return None

# Connect to host:port (IP literal or "localhost") and complete the authenticated handshake.
# !caps: (!io !actors !fs-ro)
def acr_quic__quic_connect(host: str, port: int, cfg: AcrQuic__QuicConfig, tmo: int) -> AcrQuic__QuicConn | None:
    return acr_quic__quic_connect_cipher(host, port, cfg, tmo, 0)

# Trigger RFC 9000 Section 9 active connection migration on a client connection (rebind UDP socket + PATH_CHALLENGE).
# !caps: (!io !actors)
def acr_quic__quic_migrate(c: AcrQuic__QuicConn) -> bool:
    tag = call_tag()
    return acr_quic__call_bool(c, AcrQuic__QMigrate(self(), tag), tag, 10000)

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
    tag = call_tag()
    return acr_quic__call_int(c, AcrQuic__QOpen(self(), tag, bidi), tag, 10000)

# Queue data (and optionally FIN) on a stream; returns nil if the stream cannot send.
# !caps: (!io !actors)
def acr_quic__quic_stream_send(c: AcrQuic__QuicConn, sid: int, data: str, fin: bool) -> bool:
    tag = call_tag()
    return acr_quic__call_bool(c, AcrQuic__QSend(self(), tag, sid, data, fin), tag, 10000)

# Receive available stream data: (data . fin), ("" . nil) on timeout, nil on reset/close/error.
# !caps: (!io !actors)
def acr_quic__quic_stream_recv(c: AcrQuic__QuicConn, sid: int, tmo: int) -> tuple[str, bool] | None:
    tag = call_tag()
    send(acr_quic__quicconn_pid(c), AcrQuic__QRecv(self(), tag, sid, tmo))
    return acr_quic__quic_await(tag, al_wrap((tmo + 5000)), AcrQuic__QRData(tg, d, fin, ok), (cons(d, fin) if al_truthy(ok) else None), None)

# Abort sending on a stream with RESET_STREAM and an application error code.
# !caps: (!io !actors)
def acr_quic__quic_stream_reset(c: AcrQuic__QuicConn, sid: int, code: int) -> bool:
    tag = call_tag()
    return acr_quic__call_bool(c, AcrQuic__QReset(self(), tag, sid, code), tag, 10000)

# Ask for the next peer-initiated stream; the reply is (QRInt tag sid-or--1).
# !caps: !actors
def acr_quic__quic_accept_stream_async(c: AcrQuic__QuicConn, tag: int, tmo: int) -> bool:
    return send(acr_quic__quicconn_pid(c), AcrQuic__QAcceptStream(self(), tag, tmo))

# Wait up to tmo ms for the next peer-initiated stream id, or -1.
# !caps: (!io !actors)
def acr_quic__quic_accept_stream(c: AcrQuic__QuicConn, tmo: int) -> int:
    tag = call_tag()
    return acr_quic__call_int(c, AcrQuic__QAcceptStream(self(), tag, tmo), tag, al_wrap((tmo + 5000)))

# Gracefully close: wait (up to 2 s) for queued stream data to be acknowledged, then send an
# application CONNECTION_CLOSE with code and reason.
# !caps: (!io !actors)
def acr_quic__quic_close(c: AcrQuic__QuicConn, code: int, reason: str) -> bool:
    tag = call_tag()
    return acr_quic__call_bool(c, AcrQuic__QClose(self(), tag, code, reason), tag, 10000)

# Snapshot of congestion, loss and close statistics, or nil if the connection actor is gone.
# !caps: (!io !actors)
def acr_quic__quic_stats(c: AcrQuic__QuicConn) -> AcrQuic__QuicStats | None:
    tag = call_tag()
    send(acr_quic__quicconn_pid(c), AcrQuic__QInfo(self(), tag))
    return acr_quic__quic_await(tag, 5000, AcrQuic__QRInfo(tg, info), info, None)

