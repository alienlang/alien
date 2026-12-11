# [Alien pure view (python) | 34 fns, 3 structs | 21 effectful]
# effects: spawn=2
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
def al_equal(a, b):  # equal: structural (bool != int, int != float, NaN != NaN, type-exact dict keys); returns True or None
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if type(a) is float: return True if a == b else None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if (a is b or a == b) else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_grpc_tls

# export: grpc-send, grpctlsdir, make-grpctlsdir, grpctlsdir-secret, grpctlsdir-key, grpctlsdir-iv, grpctlsdir-seq-hi, grpctlsdir-seq-lo, grpctlspost, make-grpctlspost, grpctlspost-parts, grpctlspost-have, grpctlspost-need, tls-until, tls-left, tls-dir-live, tls-dir-next, tls-dir-rotate, tls-record-write, tls-write-update, tls-record-read, tls-ticket-ok, tr-watch, tr-read, tr-write-all, tr-close, grpctlsctl, grpctlskeyupdate, grpctlspeerupdated, tls-split

import acr_net as net

import acr_h2 as h2

import acr_tls as tls

import acr_tls_pqc as tpq

import acr_grpc_codec as gc

import acr_supervisor as sup

# Catch mailbox-full errors on control paths that must still release ownership.
# !caps: (!actors !try)
def acr_grpc_tls__grpc_send[M](to: Pid[M], msg: M) -> bool:
    r = xa_try((lambda : (send(to, msg), True)[-1]))
    return (vecp(r) and al_eq(al_at(r, 0), sym("ok")))

# A single TLS application direction; each actor owns its non-moving SecretSlots (zero GC key copies) and sequence.
@dataclass(frozen=True)
class AcrGrpcTls__GrpcTlsDir:
    secret: str
    key: str
    iv: str
    seq_hi: int
    seq_lo: int
    cipher: int
    key_slot: int
    sec_slot: int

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

# Compare sequence limbs directly so an out-of-budget count cannot wrap a fixnum.
# local
def acr_grpc_tls__tls_dir_count_ge(d: AcrGrpcTls__GrpcTlsDir, n: int) -> bool:
    hi = (n >> 32)
    return (
        al_bool((acr_grpc_tls__grpctlsdir_seq_hi(d) > hi)) or
        (
            al_bool(al_num_eq(acr_grpc_tls__grpctlsdir_seq_hi(d), hi)) and
            al_bool((acr_grpc_tls__grpctlsdir_seq_lo(d) >= (n & 4294967295)))
        )
    )

# Effective key-length tag of a direction for RFC 8446 5.5 record budgets.
# local
def acr_grpc_tls__tls_dir_klen(d: AcrGrpcTls__GrpcTlsDir) -> int:
    if (acr_grpc_tls__grpctlsdir_key_slot(d) > 0):
        return tpq.tls_slot_klen_tag(acr_grpc_tls__grpctlsdir_cipher(d))
    else:
        return al_len(acr_grpc_tls__grpctlsdir_key(d))

# Wipe a direction's SecretSlots deterministically on actor exit/teardown.
# local
def acr_grpc_tls__tls_dir_wipe_bang(d: AcrGrpcTls__GrpcTlsDir) -> bool:
    return tpq.tls_slot_wipe_all_bang(
        acr_grpc_tls__grpctlsdir_key_slot(d),
        acr_grpc_tls__grpctlsdir_sec_slot(d),
        0,
        0
    )

# The next record of a sending direction must be a KeyUpdate (RFC 8446 5.5 budget of tls/acr-tls-record-limit).
# local
def acr_grpc_tls__tls_dir_tx_full(d: AcrGrpcTls__GrpcTlsDir) -> bool:
    return acr_grpc_tls__tls_dir_count_ge(d, al_wrap((tls.acr_tls_record_limit(acr_grpc_tls__tls_dir_klen(d), None) - 1)))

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

# KeyUpdate installs the next traffic secret directly SecretSlot -> SecretSlot (wiping old slots) and restarts at seq 0.
def acr_grpc_tls__tls_dir_rotate(d: AcrGrpcTls__GrpcTlsDir) -> AcrGrpcTls__GrpcTlsDir:
    if (acr_grpc_tls__grpctlsdir_sec_slot(d) > 0):
        nx = tpq.tls_slot_next_traffic(
            acr_grpc_tls__grpctlsdir_cipher(d),
            acr_grpc_tls__grpctlsdir_sec_slot(d),
            acr_grpc_tls__grpctlsdir_key_slot(d)
        )
        return acr_grpc_tls__make_grpctlsdir(
            "",
            "",
            al_at(nx, 2),
            0,
            0,
            acr_grpc_tls__grpctlsdir_cipher(d),
            al_at(nx, 1),
            al_at(nx, 0)
        )
    else:
        nx = tpq.tls_next_traffic(acr_grpc_tls__grpctlsdir_secret(d), acr_grpc_tls__grpctlsdir_key(d))
        return acr_grpc_tls__make_grpctlsdir(
            al_at(nx, 0),
            al_at(nx, 1),
            al_at(nx, 2),
            0,
            0,
            acr_grpc_tls__grpctlsdir_cipher(d),
            0,
            0
        )

# XOR the TLS static IV and padded sequence number into sb without secret-indexed table lookups.
# local
# !unique: sb: !strbuf
def acr_grpc_tls__tls_nonce_xor(iv: str, seq: str, i: int, sb: Strbuf) -> str:
    if (i >= 12):
        return strbuf_to_str(sb)
    else:
        return acr_grpc_tls__tls_nonce_xor(iv, seq, al_wrap((i + 1)), strbuf_push_byte_bang(sb, (al_at(iv, i) ^ al_at(seq, i))))

# Derive the nonce from the current direction's record sequence.
# local
def acr_grpc_tls__tls_dir_nonce(d: AcrGrpcTls__GrpcTlsDir) -> str:
    return acr_grpc_tls__tls_nonce_xor(acr_grpc_tls__grpctlsdir_iv(d), (gc.u32_be(0) + gc.u32_be(acr_grpc_tls__grpctlsdir_seq_hi(d)) + gc.u32_be(acr_grpc_tls__grpctlsdir_seq_lo(d))), 0, strbuf_new(12))

# Encrypt one TLSInnerPlaintext using the negotiated cipher's SecretSlot (or legacy key) and outer header as AAD.
# !caps: !io
def acr_grpc_tls__tls_record_write(fd: int, d: AcrGrpcTls__GrpcTlsDir, typ: int, body: str, until: int) -> bool:
    if ((not al_truthy(acr_grpc_tls__tls_dir_live(d))) or
        al_truthy(acr_grpc_tls__tls_dir_count_ge(d, tls.acr_tls_record_limit(acr_grpc_tls__tls_dir_klen(d), None)))):
        return None
    else:
        nonce = acr_grpc_tls__tls_dir_nonce(d)
        header = (bytes_byte(23) + gc.u16_be(771) + gc.u16_be(al_wrap((al_len(body) + 17))))
        inner = (body + bytes_byte(typ))
        ct = (
            tpq.tls_slot_seal(
                acr_grpc_tls__grpctlsdir_cipher(d),
                acr_grpc_tls__grpctlsdir_key_slot(d),
                nonce,
                header,
                inner
            )
            if (acr_grpc_tls__grpctlsdir_key_slot(d) > 0)
            else tpq.tls_record_seal(acr_grpc_tls__grpctlsdir_key(d), nonce, header, inner)
        )
        wire = (header + ct)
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

# Read-ahead chunk: the largest read acr-tcp-read serves from its stack buffer (larger reads map and unmap a
# temporary buffer every call).
# local
def acr_grpc_tls__tls_read_chunk() -> int:
    return 4096

# Read chunks under one absolute deadline until have + the chunks (newest first) reach n bytes, then join them
# once; nil on EOF, error or deadline.
# local
# !caps: !io
def acr_grpc_tls__tls_fill_loop(fd: int, have: int, n: int, until: int, acc: list[str]) -> str | None:
    if (have >= n):
        return bytes_concat(reverse(acc))
    else:
        left = acr_grpc_tls__tls_left(until)
        c = (None if al_num_eq(left, 0) else net.acr_tcp_read_opt(fd, acr_grpc_tls__tls_read_chunk(), left))
        if ((c is None) or al_num_eq(al_len(c), 0)):
            return None
        else:
            return acr_grpc_tls__tls_fill_loop(fd, al_wrap((have + al_len(c))), n, until, cons(c, acc))

# Buffered input raw extended to at least n bytes. Each socket read asks for a whole chunk, so a small record
# (or several queued ones) costs one read instead of two.
# local
# !caps: !io
def acr_grpc_tls__tls_fill(fd: int, raw: str, n: int, until: int) -> str | None:
    if (al_len(raw) >= n):
        return raw
    else:
        return acr_grpc_tls__tls_fill_loop(fd, al_len(raw), n, until, [raw])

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

# Authenticate exactly one encrypted application-epoch record from buffered input raw (read ahead as
# needed), returning its (type . content) and the unconsumed input, or nil.
# !caps: !io
def acr_grpc_tls__tls_record_read(fd: int, d: AcrGrpcTls__GrpcTlsDir, raw: str, until: int) -> tuple[tuple[int, str], str] | None:
    buf = (
        acr_grpc_tls__tls_fill(fd, raw, 5, until)
        if (al_truthy(acr_grpc_tls__tls_dir_live(d)) and
            (not al_truthy(acr_grpc_tls__tls_dir_count_ge(d, tls.acr_tls_record_limit(acr_grpc_tls__tls_dir_klen(d), True)))))
        else None
    )
    if ((buf is None) or (not al_num_eq(al_at(buf, 0), 23)) or (not al_num_eq(gc.rd_u16(buf, 1), 771))):
        return None
    else:
        n = gc.rd_u16(buf, 3)
        all = (
            acr_grpc_tls__tls_fill(fd, buf, al_wrap((5 + n)), until)
            if ((n >= 17) and (n <= 16640))
            else None
        )
        if (all is None):
            return None
        else:
            header = al_sub(all, 0, 5)
            wire = al_sub(all, 5, al_wrap((5 + n)))
            nonce = acr_grpc_tls__tls_dir_nonce(d)
            inner = (
                tpq.tls_slot_open(
                    acr_grpc_tls__grpctlsdir_cipher(d),
                    acr_grpc_tls__grpctlsdir_key_slot(d),
                    nonce,
                    header,
                    wire
                )
                if (acr_grpc_tls__grpctlsdir_key_slot(d) > 0)
                else tpq.tls_record_open(acr_grpc_tls__grpctlsdir_key(d), nonce, header, wire)
            )
            rec = (None if (inner is None) else acr_grpc_tls__tls_inner(inner, al_wrap((al_len(inner) - 1))))
            if (rec is None):
                return None
            else:
                return cons(rec, al_sub(all, al_wrap((5 + n)), al_len(all)))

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

# Control messages accepted by a TLS transport writer actor besides the H2TransportCmd protocol: an explicit
# KeyUpdate, or the reader's report that the peer requested one.
@dataclass(frozen=True)
class AcrGrpcTls__GrpcTlsKeyUpdate:
    request_peer: bool

@dataclass(frozen=True)
class AcrGrpcTls__GrpcTlsPeerUpdated:
    pass

AcrGrpcTls__GrpcTlsCtl = AcrGrpcTls__GrpcTlsKeyUpdate | AcrGrpcTls__GrpcTlsPeerUpdated

# Give each authenticated requested KeyUpdate priority over the next application record.
# local
# !caps: (!io !actors)
def acr_grpc_tls__tls_write_owed(fd: int, d: AcrGrpcTls__GrpcTlsDir, until: int) -> AcrGrpcTls__GrpcTlsDir | None:
    __xar_msg = recv_timeout(0)  # recv-match
    if __xar_msg is None:
        return d
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrGrpcTls__GrpcTlsPeerUpdated():
                next = acr_grpc_tls__tls_write_update(fd, d, None, until)
                res = (None if (next is None) else acr_grpc_tls__tls_write_owed(fd, next, until))
                if ((not (next is None)) and (res is None)):
                    acr_grpc_tls__tls_dir_wipe_bang(next)
                return res

# Chunk a transport write into TLS records, sharing the same deadline throughout, and rotate with an unrequested
# KeyUpdate before a key reaches its record budget; wipe any rotated slots before returning nil on failure.
# local
# !caps: (!io !actors)
def acr_grpc_tls__tls_write_data(fd: int, d: AcrGrpcTls__GrpcTlsDir, data: str, off: int, until: int) -> AcrGrpcTls__GrpcTlsDir | None:
    if al_num_eq(off, al_len(data)):
        return d
    else:
        end = gc.imin(al_len(data), al_wrap((off + 16384)))
        owed = acr_grpc_tls__tls_write_owed(fd, d, until)
        ready = (
            owed
            if ((owed is None) or (not al_truthy(acr_grpc_tls__tls_dir_tx_full(owed))))
            else (
                lambda r:
                    ((acr_grpc_tls__tls_dir_wipe_bang(owed), None)[-1] if (r is None) else r)
            )(acr_grpc_tls__tls_write_update(fd, owed, None, until))
        )
        if (ready is None):
            return None
        elif (not al_truthy(acr_grpc_tls__tls_record_write(fd, ready, 23, al_sub(data, off, end), until))):
            acr_grpc_tls__tls_dir_wipe_bang(ready)
            return None
        else:
            res = acr_grpc_tls__tls_write_data(fd, acr_grpc_tls__tls_dir_next(ready), data, end, until)
            if (res is None):
                acr_grpc_tls__tls_dir_wipe_bang(ready)
                return None
            else:
                return res

# Serialize all writes and close_notify. A failed or partial record write closes the socket
# without attempting another encrypted record at that record number.
# local
# !caps: (!io !actors !try)
def acr_grpc_tls__tls_writer_loop(fd: int, d: AcrGrpcTls__GrpcTlsDir | None, closed: bool) -> str:
    me = self()
    __xar_msg = recv()  # recv-match
    if False:
        next = (
            None
            if (d is None)
            else acr_grpc_tls__tls_write_data(fd, d, data, 0, acr_grpc_tls__tls_until(ms))
        )
        _w = (acr_grpc_tls__tls_dir_wipe_bang(d) if ((not (d is None)) and (next is None)) else None)
        done = (closed if ((d is None) or (not (next is None))) else net.acr_tcp_close(fd))
        if al_truthy(acr_grpc_tls__grpc_send(reply, h2.h2trwriteres(me, (None if (next is None) else al_len(data))))):
            return acr_grpc_tls__tls_writer_loop(fd, next, done)
        else:
            if (next is None):
                None
            else:
                acr_grpc_tls__tls_dir_wipe_bang(next)
                net.acr_tcp_close(fd)
            return sym("reply-failed")
    elif isinstance(__xar_msg, AcrGrpcTls__GrpcTlsKeyUpdate):
        request = __xar_msg.request_peer
        return acr_grpc_tls__tls_writer_update(fd, d, closed, request)
    elif isinstance(__xar_msg, AcrGrpcTls__GrpcTlsPeerUpdated):
        return acr_grpc_tls__tls_writer_update(fd, d, closed, None)
    elif False:
        acr_grpc_tls__grpc_send(reply, h2.h2trreadres(me, None))
        return acr_grpc_tls__tls_writer_loop(fd, d, closed)
    elif False:
        done = (
            closed
            if (d is None)
            else (acr_grpc_tls__tls_record_write(fd, d, 21, gc.u16_be(256), acr_grpc_tls__tls_until(500)), acr_grpc_tls__tls_dir_wipe_bang(d), net.acr_tcp_close(fd))[-1]
        )
        acr_grpc_tls__grpc_send(reply, h2.h2trcloseres(me, done))
        if al_truthy(done):
            return sym("closed")
        else:
            raise RuntimeError("TLS socket close unconfirmed")
    else:
        return acr_grpc_tls__tls_writer_loop(fd, d, closed)

# An explicit or peer-requested update follows the same failure-to-close rule as application writes.
# local
# !caps: (!io !actors !try)
def acr_grpc_tls__tls_writer_update(fd: int, d: AcrGrpcTls__GrpcTlsDir | None, closed: bool, request: bool) -> str:
    if (d is None):
        return acr_grpc_tls__tls_writer_loop(fd, None, closed)
    else:
        next = acr_grpc_tls__tls_write_update(fd, d, request, acr_grpc_tls__tls_until(1500))
        if (next is None):
            acr_grpc_tls__tls_dir_wipe_bang(d)
        return acr_grpc_tls__tls_writer_loop(fd, next, (net.acr_tcp_close(fd) if (next is None) else None))

# Consume post-handshake messages in order. KeyUpdate changes read epochs immediately and
# queues exactly one write notification for each update_requested, never for an unrequested update.
# local
# !caps: (!actors !try)
def acr_grpc_tls__tls_post_read(d: AcrGrpcTls__GrpcTlsDir, body: str, off: int, p: AcrGrpcTls__GrpcTlsPost, client: bool, writer: Pid[AcrGrpcTls__GrpcTlsCtl]) -> tuple[AcrGrpcTls__GrpcTlsDir, AcrGrpcTls__GrpcTlsPost] | None:
    if al_num_eq(off, al_len(body)):
        return cons(d, p)
    else:
        have = acr_grpc_tls__grpctlspost_have(p)
        need = acr_grpc_tls__grpctlspost_need(p)
        n = gc.imin(al_wrap((need - have)), al_wrap((al_len(body) - off)))
        end = al_wrap((off + n))
        parts = cons(al_sub(body, off, end), acr_grpc_tls__grpctlspost_parts(p))
        total = al_wrap((have + n))
        if (total < need):
            return cons(d, acr_grpc_tls__make_grpctlspost(parts, total, need))
        elif al_num_eq(need, 4):
            hdr = bytes_concat(reverse(parts))
            typ = al_at(hdr, 0)
            size = al_wrap((4 + (gc.rd_u32(hdr, 0) & 16777215)))
            if ((al_truthy(client) and al_num_eq(typ, 4) and (size >= 17) and (size <= 131850)) or
                (al_num_eq(typ, 24) and al_num_eq(size, 5))):
                return acr_grpc_tls__tls_post_read(d, body, end, acr_grpc_tls__make_grpctlspost([hdr], 4, size), client, writer)
            else:
                return None
        else:
            msg = bytes_concat(reverse(parts))
            empty = acr_grpc_tls__make_grpctlspost(None, 0, 4)
            if al_num_eq(al_at(msg, 0), 4):
                if al_truthy(acr_grpc_tls__tls_ticket_ok(msg)):
                    return acr_grpc_tls__tls_post_read(d, body, end, empty, client, writer)
                else:
                    return None
            else:
                request = al_at(msg, 4)
                if (al_num_eq(end, al_len(body)) and
                    (request <= 1) and
                    (al_num_eq(request, 0) or
                        al_truthy(acr_grpc_tls__grpc_send(writer, AcrGrpcTls__GrpcTlsPeerUpdated())))):
                    return cons(acr_grpc_tls__tls_dir_rotate(d), empty)
                else:
                    return None

# Read through post-handshake records while reporting updates immediately, even without HTTP/2 data.
# Returns the next read epoch, the application data and the input read ahead past it.
# local
# !caps: (!io !actors !try)
def acr_grpc_tls__tls_read_data(fd: int, d: AcrGrpcTls__GrpcTlsDir, raw: str, client: bool, writer: Pid[AcrGrpcTls__GrpcTlsCtl], until: int, p: AcrGrpcTls__GrpcTlsPost, budget: int) -> tuple[AcrGrpcTls__GrpcTlsDir, str, str] | None:
    rr = (acr_grpc_tls__tls_record_read(fd, d, raw, until) if (budget > 0) else None)
    if (rr is None):
        return None
    else:
        next = acr_grpc_tls__tls_dir_next(d)
        typ = head(head(rr))
        body = tail(head(rr))
        rest = tail(rr)
        if al_num_eq(typ, 22):
            up = acr_grpc_tls__tls_post_read(next, body, 0, p, client, writer)
            if (up is None):
                return None
            else:
                r2 = acr_grpc_tls__tls_read_data(fd, head(up), rest, client, writer, until, tail(up), al_wrap((budget - 1)))
                if (r2 is None):
                    acr_grpc_tls__tls_dir_wipe_bang(head(up))
                    return None
                else:
                    return r2
        elif (not al_num_eq(acr_grpc_tls__grpctlspost_have(p), 0)):
            return None
        elif (al_num_eq(typ, 23) and (al_len(body) > 0)):
            return [next, body, rest]
        elif al_num_eq(typ, 23):
            return acr_grpc_tls__tls_read_data(fd, next, rest, client, writer, until, p, al_wrap((budget - 1)))
        elif al_equal(body, gc.u16_be(256)):
            return [next, "", rest]
        else:
            return None

# Read for the H2 consumer; terminal reads end the actor, which the consumer can monitor. buf holds
# decrypted bytes not yet delivered, raw the ciphertext read ahead.
# local
# !caps: (!io !actors !try)
def acr_grpc_tls__tls_reader_loop(fd: int, d: AcrGrpcTls__GrpcTlsDir, buf: str, raw: str, client: bool, writer: Pid[AcrGrpcTls__GrpcTlsCtl]) -> str:
    me = self()
    __xar_msg = recv()  # recv-match
    if False:
        r = (
            [d, buf, raw]
            if (al_len(buf) > 0)
            else acr_grpc_tls__tls_read_data(fd, d, raw, client, writer, acr_grpc_tls__tls_until(ms), acr_grpc_tls__make_grpctlspost(None, 0, 4), 32)
        )
        if ((r is None) or al_num_eq(al_len(al_at(r, 1)), 0)):
            acr_grpc_tls__tls_dir_wipe_bang(d)
            if (r is None):
                net.acr_tcp_close(fd)
            acr_grpc_tls__grpc_send(reply, h2.h2trreadres(me, (None if (r is None) else "")))
            return sym("input-ended")
        else:
            data = al_at(r, 1)
            n = al_len(data)
            take = (gc.imin(n, max_bytes) if (max_bytes > 0) else n)
            if al_truthy(acr_grpc_tls__grpc_send(reply, h2.h2trreadres(me, al_sub(data, 0, take)))):
                return acr_grpc_tls__tls_reader_loop(fd, al_at(r, 0), al_sub(data, take, n), al_at(r, 2), client, writer)
            else:
                acr_grpc_tls__tls_dir_wipe_bang(al_at(r, 0))
                return sym("reply-failed")
    elif False:
        acr_grpc_tls__tls_dir_wipe_bang(d)
        acr_grpc_tls__grpc_send(reply, h2.h2trcloseres(me, True))
        return sym("closed")
    elif False:
        acr_grpc_tls__grpc_send(reply, h2.h2trwriteres(me, None))
        return acr_grpc_tls__tls_reader_loop(fd, d, buf, raw, client, writer)
    else:
        return acr_grpc_tls__tls_reader_loop(fd, d, buf, raw, client, writer)

# Publish a transport only after both actors have started. Partial startup closes the owned socket and
# terminates the unpublished writer, which cannot have received a write request yet.
# local
# !caps: (!io !actors !try)
def acr_grpc_tls__tls_start_split(fd: int, out: AcrGrpcTls__GrpcTlsDir, in_: AcrGrpcTls__GrpcTlsDir, raw: str, client: bool) -> P:
    w = xa_try((lambda : spawn((lambda : acr_grpc_tls__tls_writer_loop(fd, out, None)), None)))
    if (not (vecp(w) and al_eq(al_at(w, 0), sym("ok")))):
        acr_grpc_tls__tls_dir_wipe_bang(out)
        acr_grpc_tls__tls_dir_wipe_bang(in_)
        net.acr_tcp_close(fd)
        result = None
    else:
        w_ctl: Pid[AcrGrpcTls__GrpcTlsCtl] = al_at(w, 1)
        w_cmd: Pid[h2.H2transportcmd] = al_at(w, 1)
        r = xa_try((lambda : spawn((lambda : acr_grpc_tls__tls_reader_loop(fd, in_, "", raw, client, w_ctl)), None)))
        if (not (vecp(r) and al_eq(al_at(r, 0), sym("ok")))):
            acr_grpc_tls__tls_dir_wipe_bang(out)
            acr_grpc_tls__tls_dir_wipe_bang(in_)
            net.acr_tcp_close(fd)
            sup.exit_actor(w_cmd, sym("kill"))
            result = None
        else:
            result = cons(h2.h2actortransport(al_at(r, 1), w_cmd), w_ctl)
    assert al_truthy(pair(h2.h2transport, pid(acr_grpc_tls__grpctlsctl))), "ensures"
    return result

# Split a handshaken connection into disjoint read/write state, consuming it through the one-shot
# acr-tls-handoff: afterwards neither conn nor any copy of it can read or write, and a second split of the same
# connection returns nil. The reader starts with the ciphertext conn had already read ahead. TLSConnection carries
# two Word64 structs with the high and low lanes at slots 1 and 2; preserve both if the caller has used TLS I/O.
# !caps: (!io !actors !try)
def acr_grpc_tls__tls_split(conn: tls.Tlsconnection) -> P:
    owned = tls.acr_tls_handoff(conn)
    if (owned is None):
        result = None
    else:
        __xar_m = owned
        if False:
            sl = tls.acr_tls_dir_slots(owned)
            c = acr_grpc_tls__make_grpctlsdir(
                cs,
                ck,
                ci,
                al_at(cq, 1),
                al_at(cq, 2),
                al_at(sl, 0),
                al_at(sl, 1),
                al_at(sl, 3)
            )
            s = acr_grpc_tls__make_grpctlsdir(
                ss,
                sk,
                si,
                al_at(sq, 1),
                al_at(sq, 2),
                al_at(sl, 0),
                al_at(sl, 2),
                al_at(sl, 4)
            )
            raw = tls.acr_tls_read_ahead(owned)
            out = (c if al_truthy(client) else s)
            in_ = (s if al_truthy(client) else c)
            ready = (
                acr_grpc_tls__tls_write_update(fd, out, None, acr_grpc_tls__tls_until(1500))
                if al_truthy(tls.acr_tls_update_owed(owned))
                else out
            )
            if (ready is None):
                acr_grpc_tls__tls_dir_wipe_bang(out)
                acr_grpc_tls__tls_dir_wipe_bang(in_)
                net.acr_tcp_close(fd)
                result = None
            else:
                result = acr_grpc_tls__tls_start_split(fd, ready, in_, raw, client)
        else:
            result = None
    assert al_truthy(pair(h2.h2transport, pid(acr_grpc_tls__grpctlsctl))), "ensures"
    return result

