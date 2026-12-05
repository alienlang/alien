# [Alien pure view (python) | 19 fns, 2 structs | 11 effectful]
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
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_grpc_tls

# export: grpc-send, grpctlsdir, make-grpctlsdir, grpctlsdir-secret, grpctlsdir-key, grpctlsdir-iv, grpctlsdir-seq-hi, grpctlsdir-seq-lo, grpctlspost, make-grpctlspost, grpctlspost-parts, grpctlspost-have, grpctlspost-need, tls-until, tls-left, tls-dir-live, tls-dir-next, tls-dir-rotate, tls-record-write, tls-write-update, tls-record-read, tls-ticket-ok, tr-watch, tr-read, tr-write-all, tr-close

import acr_net as net

import acr_h2 as h2

import acr_tls as tls

import acr_grpc_codec as gc

# Catch mailbox-full errors on control paths that must still release ownership.
# !caps: (!actors !try)
def acr_grpc_tls__grpc_send[M](to: Pid[M], msg: M) -> bool:
    r = xa_try((lambda : (send(to, msg), True)[-1]))
    return (vecp(r) and al_eq(al_at(r, 0), sym("ok")))

# A single TLS application direction; each actor owns only its own record keys and sequence.
@dataclass(frozen=True)
class AcrGrpcTls__GrpcTlsDir:
    secret: str
    key: str
    iv: str
    seq_hi: int
    seq_lo: int

# Create an I/O deadline once, not once per record or TCP wait.
# !caps: !io
def acr_grpc_tls__tls_until(ms: int) -> int:
    if (ms < 0):
        return -1
    else:
        return al_wrap((net.acr_monotonic_ns() + al_wrap((gc.imin(ms, 86400000) * 1000000))))

# Get the remaining budget for a record-layer socket operation.
# !caps: !io
def acr_grpc_tls__tls_left(until: int) -> int:
    if (until < 0):
        return -1
    else:
        return gc.ms_until(until, net.acr_monotonic_ns())

# Reserve the final record number to detect exhaustion before nonce reuse.
def acr_grpc_tls__tls_dir_live(d: AcrGrpcTls__GrpcTlsDir) -> bool:
    return al_bool((not (al_num_eq(acr_grpc_tls__grpctlsdir_seq_hi(d), 4294967295) and
        al_num_eq(acr_grpc_tls__grpctlsdir_seq_lo(d), 4294967295))))

# Advance after exactly one successfully authenticated or transmitted record.
def acr_grpc_tls__tls_dir_next(d: AcrGrpcTls__GrpcTlsDir) -> AcrGrpcTls__GrpcTlsDir:
    lo = al_wrap((acr_grpc_tls__grpctlsdir_seq_lo(d) + 1))
    if (lo > 4294967295):
        return acr_grpc_tls__grpctlsdir_with_seq_hi(
            acr_grpc_tls__grpctlsdir_with_seq_lo(d, 0),
            al_wrap((acr_grpc_tls__grpctlsdir_seq_hi(d) + 1))
        )
    else:
        return acr_grpc_tls__grpctlsdir_with_seq_lo(d, lo)

# KeyUpdate installs the next traffic secret and restarts this direction at sequence zero.
def acr_grpc_tls__tls_dir_rotate(d: AcrGrpcTls__GrpcTlsDir) -> AcrGrpcTls__GrpcTlsDir:
    sec = tls.hkdf_expand_label(acr_grpc_tls__grpctlsdir_secret(d), "traffic upd", "", 32)
    return acr_grpc_tls__make_grpctlsdir(
        sec,
        tls.hkdf_expand_label(sec, "key", "", al_len(acr_grpc_tls__grpctlsdir_key(d))),
        tls.hkdf_expand_label(sec, "iv", "", 12),
        0,
        0
    )

# XOR the TLS static IV and padded sequence number, both exactly twelve bytes.
# local
def acr_grpc_tls__tls_nonce_xor(iv: str, seq: str, i: int, acc: list[str]) -> str:
    if (i < 0):
        return bytes_concat(acc)
    else:
        return acr_grpc_tls__tls_nonce_xor(iv, seq, al_wrap((i - 1)), cons(bytes_byte((al_at(iv, i) ^ al_at(seq, i))), acc))

# Derive the nonce from the current direction's record sequence.
# local
def acr_grpc_tls__tls_dir_nonce(d: AcrGrpcTls__GrpcTlsDir) -> str:
    return acr_grpc_tls__tls_nonce_xor(acr_grpc_tls__grpctlsdir_iv(d), (gc.u32_be(0) + gc.u32_be(acr_grpc_tls__grpctlsdir_seq_hi(d)) + gc.u32_be(acr_grpc_tls__grpctlsdir_seq_lo(d))), 11, None)

# Encrypt one TLSInnerPlaintext using the negotiated cipher's key and the exact outer header as AAD.
# !caps: !io
def acr_grpc_tls__tls_record_write(fd: int, d: AcrGrpcTls__GrpcTlsDir, typ: int, body: str, until: int) -> bool:
    if (not al_truthy(acr_grpc_tls__tls_dir_live(d))):
        return None
    else:
        key = acr_grpc_tls__grpctlsdir_key(d)
        nonce = acr_grpc_tls__tls_dir_nonce(d)
        header = (bytes_byte(23) + gc.u16_be(771) + gc.u16_be(al_wrap((al_len(body) + 17))))
        inner = (body + bytes_byte(typ))
        wire = (header + (
            tls.aes128_gcm_encrypt(key, nonce, header, inner)
            if al_num_eq(al_len(key), 16)
            else tls.aead_encrypt(key, nonce, header, inner)
        ))
        left = acr_grpc_tls__tls_left(until)
        return (
            al_bool((not al_num_eq(left, 0))) and
            al_equal(net.acr_tcp_write_opt(fd, wire, left), al_len(wire))
        )

# Emit one KeyUpdate under the old key; return the next write epoch only on success.
# !caps: !io
def acr_grpc_tls__tls_write_update(fd: int, d: AcrGrpcTls__GrpcTlsDir, request: bool, until: int) -> AcrGrpcTls__GrpcTlsDir | None:
    if al_truthy(acr_grpc_tls__tls_record_write(fd, d, 22, (bytes_byte(24) + gc.u32_be((257 if al_truthy(request) else 256))), until)):
        return acr_grpc_tls__tls_dir_rotate(d)
    else:
        return None

# Read exact record bytes under one absolute deadline, even if bytes arrive a little at a time.
# local
# !caps: !io
def acr_grpc_tls__tls_read_exact(fd: int, n: int, until: int, acc: list[str]) -> str | None:
    if al_num_eq(n, 0):
        return bytes_concat(reverse(acc))
    else:
        left = acr_grpc_tls__tls_left(until)
        c = (None if al_num_eq(left, 0) else net.acr_tcp_read_opt(fd, n, left))
        if ((c is None) or al_num_eq(al_len(c), 0)):
            return None
        else:
            return acr_grpc_tls__tls_read_exact(fd, al_wrap((n - al_len(c))), until, cons(c, acc))

# Remove authenticated padding and reject invalid inner types or oversized content.
# local
def acr_grpc_tls__tls_inner(s: str, i: int) -> tuple[int, str] | None:
    if (i < 0):
        return None
    else:
        typ = al_at(s, i)
        if al_num_eq(typ, 0):
            return acr_grpc_tls__tls_inner(s, al_wrap((i - 1)))
        elif ((i <= 16384) and
            (al_num_eq(typ, 23) or ((i > 0) and (al_num_eq(typ, 21) or al_num_eq(typ, 22))))):
            return cons(typ, al_sub(s, 0, i))
        else:
            return None

# Authenticate exactly one encrypted application-epoch record, keeping its type visible.
# !caps: !io
def acr_grpc_tls__tls_record_read(fd: int, d: AcrGrpcTls__GrpcTlsDir, until: int) -> tuple[int, str] | None:
    header = (
        acr_grpc_tls__tls_read_exact(fd, 5, until, None)
        if al_truthy(acr_grpc_tls__tls_dir_live(d))
        else None
    )
    if ((header is None) or
        (not al_num_eq(al_at(header, 0), 23)) or
        (not al_num_eq(gc.rd_u16(header, 1), 771))):
        return None
    else:
        n = gc.rd_u16(header, 3)
        wire = (acr_grpc_tls__tls_read_exact(fd, n, until, None) if ((n >= 17) and (n <= 16640)) else None)
        key = acr_grpc_tls__grpctlsdir_key(d)
        nonce = acr_grpc_tls__tls_dir_nonce(d)
        inner = (None if (wire is None) else (tls.aes128_gcm_decrypt(key, nonce, header, wire) if al_num_eq(al_len(key), 16) else tls.aead_decrypt(key, nonce, header, wire)))
        if (inner is None):
            return None
        else:
            return acr_grpc_tls__tls_inner(inner, al_wrap((al_len(inner) - 1)))

# Skip length-prefixed NewSessionTicket extensions, rejecting any truncated extension.
# local
def acr_grpc_tls__tls_ticket_extensions(msg: str, off: int, end: int) -> bool:
    if al_num_eq(off, end):
        return True
    elif (al_wrap((off + 4)) > end):
        return None
    else:
        return acr_grpc_tls__tls_ticket_extensions(msg, al_wrap((al_wrap((off + 4)) + gc.rd_u16(msg, al_wrap((off + 2))))), end)

# Tickets are deliberately not cached, but must still have well-formed vectors.
def acr_grpc_tls__tls_ticket_ok(msg: str) -> bool:
    end = al_len(msg)
    return (
        (
            lambda ticket:
                (
                    (
                        lambda n:
                            (
                                lambda ext:
                                    (
                                        (
                                            (
                                                acr_grpc_tls__tls_ticket_extensions(msg, al_wrap((ext + 2)), end)
                                                if al_num_eq(al_wrap((al_wrap((ext + 2)) + gc.rd_u16(msg, ext))), end)
                                                else None
                                            )
                                            if (al_wrap((ext + 2)) <= end)
                                            else None
                                        )
                                        if (n > 0)
                                        else None
                                    )
                            )(al_wrap((al_wrap((ticket + 2)) + n)))
                    )(gc.rd_u16(msg, ticket))
                    if (al_wrap((ticket + 2)) <= end)
                    else None
                )
        )(al_wrap((13 + al_at(msg, 12))))
        if (end >= 17)
        else None
    )

# A bounded in-progress post-handshake message, with fragments held newest first.
@dataclass(frozen=True)
class AcrGrpcTls__GrpcTlsPost:
    parts: list[str]
    have: int
    need: int

# Monitor an actor-backed transport's reader so a blocked read wakes if it exits.
# !caps: !actors
def acr_grpc_tls__tr_watch(tr: h2.H2transport) -> bool:
    __xar_m = tr
    if False:
        monitor(reader)
        return True
    else:
        return None

# Read up to max-bytes from tr waiting indefinitely; "" on EOF and nil on error.
# !caps: (!io !actors)
def acr_grpc_tls__tr_read(tr: h2.H2transport, max_bytes: int) -> str | None:
    __xar_m = tr
    if False:
        return net.acr_tcp_read_opt(fd, max_bytes, -1)
    elif False:
        me: Pid[h2.H2transportreply] = self()
        send(reader, h2.h2trread(me, max_bytes, -1))
        __xar_msg = recv()  # recv-match
        if (False and al_equal(from_, reader)):
            return data
        elif ((is_pair(__xar_msg) and al_equal(head(__xar_msg), sym("down")) and (is_pair(tail(__xar_msg)) and True and (is_pair(tail(tail(__xar_msg))) and True and (tail(tail(tail(__xar_msg))) is None)))) and
            (lambda p: al_equal(p, reader))(head(tail(__xar_msg)))):
            p = head(tail(__xar_msg))
            return None
        else:
            return None
    else:
        return None

# Write all bytes under one budget, treating a full writer mailbox as a transport failure.
# !caps: (!io !actors !try)
def acr_grpc_tls__tr_write_all(tr: h2.H2transport, data: str, tmo: int) -> bool:
    __xar_m = tr
    if False:
        w = net.acr_tcp_write_opt(fd, data, tmo)
        return (al_bool((not (w is None))) and al_bool((w >= al_len(data))))
    elif False:
        me: Pid[h2.H2transportreply] = self()
        return (
            (
                lambda w:
                    (al_bool((not (w is None))) and al_bool((w >= al_len(data))))
            )((
                    lambda __xar_msg:
                        (
                            None
                            if (__xar_msg is None)
                            else (lambda __xar_m_2: (wrote if (False and al_equal(from_, writer)) else None))(__xar_msg[1])
                        )
                )(recv_timeout(tmo)))
            if al_truthy(acr_grpc_tls__grpc_send(writer, h2.h2trwrite(me, data, tmo)))
            else None
        )
    else:
        return None

# Close the transport and report success only when its socket closure is confirmed.
# !caps: (!io !actors !try)
def acr_grpc_tls__tr_close(tr: h2.H2transport) -> bool:
    __xar_m = tr
    if False:
        return net.acr_tcp_close(fd)
    elif False:
        me: Pid[h2.H2transportreply] = self()
        ok = (
            (
                lambda __xar_msg:
                    (
                        None
                        if (__xar_msg is None)
                        else (lambda __xar_m_2: (res if (False and al_equal(from_, writer)) else None))(__xar_msg[1])
                    )
            )(recv_timeout(5000))
            if al_truthy(acr_grpc_tls__grpc_send(writer, h2.h2trclose(me)))
            else None
        )
        acr_grpc_tls__grpc_send(reader, h2.h2trclose(me))
        return ok
    else:
        return None

